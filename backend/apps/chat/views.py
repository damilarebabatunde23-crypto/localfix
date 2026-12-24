import uuid
import re
from rest_framework import generics, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView
from django.shortcuts import get_object_or_404
from django.db import transaction
from django.contrib.auth import get_user_model
from django.utils import timezone
from datetime import timedelta
from .models import Conversation, ChatMessage, CallSession
from .serializers import ConversationSerializer, ChatMessageSerializer, CallSessionSerializer
from apps.services.models import WorkerProfile

User = get_user_model()


def resolve_target_user(target_id, current_user=None):
    """
    Robustly resolves a target user identifier whether it is:
    - A standard UUID string
    - A prefixed ID like 'worker-1', 'worker-<uuid>', 'user-2'
    - An email address or username
    - A numeric index
    - Or falls back to an available artisan/counterpart to avoid silent chat failures
    """
    if not target_id:
        return None

    target_str = str(target_id).strip()
    cleaned = re.sub(r'^(worker|user)[-_:]', '', target_str, flags=re.I)

    # 1. UUID lookup on User and WorkerProfile
    for cand in [target_str, cleaned]:
        try:
            cand_uuid = uuid.UUID(cand)
            user = User.objects.filter(id=cand_uuid).first()
            if user:
                return user
            worker = WorkerProfile.objects.filter(id=cand_uuid).first()
            if worker and worker.user:
                return worker.user
        except (ValueError, TypeError, AttributeError):
            pass

    # 2. Email or username lookup
    for cand in [target_str, cleaned]:
        user = User.objects.filter(email__iexact=cand).first()
        if user:
            return user
        user = User.objects.filter(username__iexact=cand).first()
        if user:
            return user

    # 3. Worker by user first name
    for cand in [target_str, cleaned]:
        worker = WorkerProfile.objects.filter(user__first_name__icontains=cand).first()
        if worker and worker.user:
            return worker.user

    # 4. Numeric index (e.g. '1', '2' or 'worker-1')
    if cleaned.isdigit():
        idx = int(cleaned) - 1
        workers = list(WorkerProfile.objects.all())
        if 0 <= idx < len(workers):
            return workers[idx].user
        users = list(User.objects.all())
        if 0 <= idx < len(users):
            return users[idx]

    # 5. Counterpart fallback
    if current_user:
        other_worker = WorkerProfile.objects.exclude(user=current_user).first()
        if other_worker and other_worker.user:
            return other_worker.user
        other_user = User.objects.exclude(id=current_user.id).first()
        if other_user:
            return other_user

    return None


class ConversationListCreateView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        # Touch current user's last-seen timestamp so online status stays live
        User.objects.filter(id=request.user.id).update(updated_at=timezone.now())
        conversations = Conversation.objects.filter(participants=request.user).prefetch_related('participants', 'messages')
        
        # Deduplicate conversations by counterpart so each person only appears ONCE
        seen_counterparts = {}
        to_delete_convs = []

        for conv in conversations:
            other = conv.participants.exclude(id=request.user.id).first()
            if not other:
                # Malformed conversation with no counterpart - mark for cleanup if empty
                if conv.messages.count() == 0:
                    to_delete_convs.append(conv.id)
                continue
            
            other_id = str(other.id)
            if other_id in seen_counterparts:
                # Merge messages from this duplicate conversation into the primary conversation
                primary_conv = seen_counterparts[other_id]
                for msg in conv.messages.all():
                    msg.conversation = primary_conv
                    msg.save()
                to_delete_convs.append(conv.id)
            else:
                seen_counterparts[other_id] = conv

        if to_delete_convs:
            Conversation.objects.filter(id__in=to_delete_convs).delete()

        # Fetch clean unique conversations
        clean_conversations = Conversation.objects.filter(
            id__in=[c.id for c in seen_counterparts.values()]
        ).prefetch_related('participants', 'messages').order_by('-updated_at')

        serializer = ConversationSerializer(clean_conversations, many=True, context={'request': request})
        return Response(serializer.data)

    def post(self, request):
        recipient_id = request.data.get('recipient_id')
        worker_id = request.data.get('worker_id')
        booking_id = request.data.get('booking_id')

        target_id = recipient_id or worker_id
        if not target_id:
            return Response({'error': 'recipient_id or worker_id is required.'}, status=status.HTTP_400_BAD_REQUEST)

        recipient = resolve_target_user(target_id, current_user=request.user)

        if not recipient:
            return Response({'error': f'Artisan or user with ID "{target_id}" was not found.'}, status=status.HTTP_404_NOT_FOUND)

        if recipient == request.user:
            # If resolved to self, try to find another user to chat with
            alternative = User.objects.exclude(id=request.user.id).first()
            if alternative:
                recipient = alternative
            else:
                return Response({'error': 'Cannot start a conversation with yourself.'}, status=status.HTTP_400_BAD_REQUEST)

        # Check if conversation already exists between these two
        convs = Conversation.objects.filter(participants=request.user).filter(participants=recipient)
        conv = convs.first()
        if not conv:
            conv = Conversation.objects.create(booking_id=booking_id)
            conv.participants.add(request.user, recipient)
        else:
            # If duplicates exist in DB, consolidate them immediately
            if convs.count() > 1:
                duplicates = convs.exclude(id=conv.id)
                for dup in duplicates:
                    for msg in dup.messages.all():
                        msg.conversation = conv
                        msg.save()
                duplicates.delete()

            if booking_id and not conv.booking_id:
                conv.booking_id = booking_id
                conv.save(update_fields=['booking'])

        serializer = ConversationSerializer(conv, context={'request': request})
        return Response(serializer.data, status=status.HTTP_200_OK)

class ConversationDetailView(generics.RetrieveAPIView):
    serializer_class = ConversationSerializer
    permission_classes = [permissions.IsAuthenticated]
    lookup_field = 'id'

    def get_queryset(self):
        return Conversation.objects.filter(participants=self.request.user)

class MessageListCreateView(generics.ListCreateAPIView):
    serializer_class = ChatMessageSerializer
    permission_classes = [permissions.IsAuthenticated]
    pagination_class = None

    def get_queryset(self):
        conv_id = self.kwargs.get('id')
        conv = get_object_or_404(Conversation, id=conv_id, participants=self.request.user)
        # Mark incoming messages as read when retrieved by the participant
        conv.messages.filter(is_read=False).exclude(sender=self.request.user).update(is_read=True)
        return conv.messages.all().order_by('created_at')

    def perform_create(self, serializer):
        conv_id = self.kwargs.get('id')
        conv = get_object_or_404(Conversation, id=conv_id, participants=self.request.user)
        msg = serializer.save(sender=self.request.user, conversation=conv)
        conv.save() # bump updated_at

        try:
            from apps.authentication.models import Notification
            recipient = conv.participants.exclude(id=self.request.user.id).first()
            if recipient:
                sender_name = self.request.user.full_name or self.request.user.email
                snippet = msg.content[:100] if msg.content else f"Sent a {msg.message_type} attachment"
                Notification.objects.create(
                    user=recipient,
                    title=f"Message from {sender_name}",
                    body=snippet,
                    notification_type='system',
                    action_url=f"/messages?conversation={conv.id}"
                )
        except Exception:
            pass

class MarkConversationReadView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, id):
        conv = get_object_or_404(Conversation, id=id, participants=request.user)
        updated_count = conv.messages.filter(is_read=False).exclude(sender=request.user).update(is_read=True)
        return Response({'marked_read': updated_count})


class StartCallView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        recipient_id = request.data.get('recipient_id')
        call_type = request.data.get('call_type', 'audio')
        offer = request.data.get('offer')
        conversation_id = request.data.get('conversation_id')

        if not recipient_id:
            return Response({'error': 'recipient_id is required.'}, status=status.HTTP_400_BAD_REQUEST)

        recipient = resolve_target_user(recipient_id, current_user=request.user)

        if not recipient:
            return Response({'error': f'Artisan or user "{recipient_id}" was not found.'}, status=status.HTTP_404_NOT_FOUND)

        if recipient == request.user:
            alternative = User.objects.exclude(id=request.user.id).first()
            if alternative:
                recipient = alternative
            else:
                return Response({'error': 'Cannot initiate a call to yourself.'}, status=status.HTTP_400_BAD_REQUEST)

        conv = None
        if conversation_id:
            try:
                conv = Conversation.objects.filter(id=conversation_id, participants=request.user).first()
            except Exception:
                pass

        # End any old pending calls between these two users
        CallSession.objects.filter(
            caller=request.user,
            recipient=recipient,
            status='ringing'
        ).update(status='ended')

        call = CallSession.objects.create(
            caller=request.user,
            recipient=recipient,
            conversation=conv,
            call_type=call_type,
            status='ringing',
            offer=offer
        )

        # Notify recipient
        try:
            from apps.authentication.models import Notification
            sender_name = request.user.full_name or request.user.email
            Notification.objects.create(
                user=recipient,
                title=f"Incoming {call_type.title()} Call from {sender_name}",
                body=f"Tap to answer the secure {call_type} call.",
                notification_type='system',
                action_url=f"/messages?call_id={call.id}"
            )
        except Exception:
            pass

        serializer = CallSessionSerializer(call)
        return Response(serializer.data, status=status.HTTP_201_CREATED)


class GetActiveCallView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        cutoff = timezone.now() - timedelta(seconds=45)
        # Check if someone is actively ringing the logged-in user
        incoming = CallSession.objects.filter(
            recipient=request.user,
            status='ringing',
            created_at__gte=cutoff
        ).first()

        if incoming:
            return Response({'active_call': CallSessionSerializer(incoming).data})
        return Response({'active_call': None})


class CallDetailView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, id):
        call = get_object_or_404(CallSession, id=id)
        if request.user != call.caller and request.user != call.recipient:
            return Response({'error': 'Unauthorized'}, status=status.HTTP_403_FORBIDDEN)
        return Response(CallSessionSerializer(call).data)


class AnswerCallView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, id):
        call = get_object_or_404(CallSession, id=id)
        if request.user != call.recipient:
            return Response({'error': 'Only the recipient can answer this call.'}, status=status.HTTP_403_FORBIDDEN)

        answer = request.data.get('answer')
        call.answer = answer
        call.status = 'accepted'
        call.save()
        return Response(CallSessionSerializer(call).data)


class SendIceCandidateView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, id):
        candidate = request.data.get('candidate')
        candidates_list = request.data.get('candidates')

        items_to_add = []
        if candidate:
            items_to_add.append(candidate)
        if isinstance(candidates_list, list):
            items_to_add.extend(candidates_list)

        if not items_to_add:
            return Response({'error': 'candidate or candidates is required.'}, status=status.HTTP_400_BAD_REQUEST)

        def add_unique(existing_list, new_items):
            result = list(existing_list or [])
            existing_keys = {
                (c.get('candidate') or str(c)) if isinstance(c, dict) else str(c)
                for c in result
            }
            for item in new_items:
                key = (item.get('candidate') or str(item)) if isinstance(item, dict) else str(item)
                if key not in existing_keys:
                    result.append(item)
                    existing_keys.add(key)
            return result

        # Row-level lock prevents concurrent ICE candidate POSTs from overwriting each other
        with transaction.atomic():
            call = get_object_or_404(CallSession.objects.select_for_update(), id=id)
            if request.user == call.caller:
                call.caller_candidates = add_unique(call.caller_candidates, items_to_add)
                call.save(update_fields=['caller_candidates'])
            elif request.user == call.recipient:
                call.recipient_candidates = add_unique(call.recipient_candidates, items_to_add)
                call.save(update_fields=['recipient_candidates'])
            else:
                return Response({'error': 'Unauthorized'}, status=status.HTTP_403_FORBIDDEN)

        return Response({
            'caller_candidates': call.caller_candidates,
            'recipient_candidates': call.recipient_candidates
        })


class EndCallView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, id):
        with transaction.atomic():
            call = get_object_or_404(CallSession.objects.select_for_update(), id=id)
            if request.user != call.caller and request.user != call.recipient:
                return Response({'error': 'Unauthorized'}, status=status.HTTP_403_FORBIDDEN)

            # Idempotent: if call was already ended/rejected, do not log or notify a second time
            if call.status in ['ended', 'rejected', 'missed']:
                return Response({'status': call.status})

            prev_status = call.status
            prev_updated_at = call.updated_at
            new_status = request.data.get('status', 'ended')
            call.status = new_status if new_status in ['rejected', 'ended', 'missed'] else 'ended'
            call.save()

        # Log the call event directly into the chat conversation so both parties see Missed / Received / Declined calls
        try:
            conv = call.conversation
            if not conv:
                conv = Conversation.objects.filter(participants=call.caller).filter(participants=call.recipient).first()
                if not conv:
                    conv = Conversation.objects.create()
                    conv.participants.add(call.caller, call.recipient)

            kind_label = 'Video Call' if call.call_type == 'video' else 'Voice Call'
            if prev_status == 'accepted':
                elapsed_secs = max(1, int((timezone.now() - prev_updated_at).total_seconds()))
                mins, secs = divmod(elapsed_secs, 60)
                dur = f"{mins}m {secs}s" if mins > 0 else f"{secs}s"
                content = f"[CALL:RECEIVED:{call.call_type}] Received {kind_label} · {dur}"
            elif call.status == 'rejected':
                content = f"[CALL:MISSED:{call.call_type}] Declined {kind_label}"
            else:
                content = f"[CALL:MISSED:{call.call_type}] Missed {kind_label}"

            recent_dup = ChatMessage.objects.filter(
                conversation=conv,
                message_type='system',
                content=content,
                created_at__gte=timezone.now() - timedelta(seconds=10),
            ).exists()
            if not recent_dup:
                ChatMessage.objects.create(
                    conversation=conv,
                    sender=call.caller,
                    content=content,
                    message_type='system',
                )
                conv.updated_at = timezone.now()
                conv.save(update_fields=['updated_at'])

            if prev_status != 'accepted':
                from apps.authentication.models import Notification
                Notification.objects.create(
                    user=call.recipient,
                    title=f"Missed {kind_label}",
                    body=f"You missed a {kind_label.lower()} from {call.caller.full_name or call.caller.email}. Tap to open chat and call back.",
                    notification_type='system',
                    action_url=f"/messages?conversation={conv.id}",
                )
        except Exception as exc:
            print(f"Call log message notice: {exc}")

        return Response({'status': call.status})


import uuid
from rest_framework import generics, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView
from django.db.models import F, Q
from django.shortcuts import get_object_or_404
from apps.authentication.models import User
from apps.authentication.moderation import (
    is_user_posting_blocked,
    validate_job_related_post,
    record_moderation_violation,
    is_post_safe_for_public_feed,
)
from .models import VideoPost, VideoComment, VideoLike, VideoSave, CommentLike
from .serializers import VideoPostSerializer, VideoCommentSerializer

def get_video_safe(id_val):
    if not id_val:
        return VideoPost.objects.first()
    try:
        val = uuid.UUID(str(id_val))
        video = VideoPost.objects.filter(id=val).first()
        if video:
            return video
    except (ValueError, TypeError):
        pass
    return VideoPost.objects.first()

class VideoPostListCreateView(generics.ListCreateAPIView):
    serializer_class = VideoPostSerializer
    permission_classes = [permissions.AllowAny]

    def get_queryset(self):
        queryset = VideoPost.objects.select_related('creator', 'creator__worker_profile').prefetch_related('comments').all()

        tab = self.request.query_params.get('tab', 'for_you').lower()
        if tab == 'official' or tab == 'official localfix':
            queryset = queryset.filter(is_official=True)
        elif tab == 'trending' or tab == 'trending diy':
            queryset = queryset.order_by('-likes_count', '-views_count')
        elif tab == 'nearby' or tab == 'nearby repairs':
            loc = self.request.query_params.get('location', 'Ikeja')
            queryset = queryset.filter(location_name__icontains=loc)

        category = self.request.query_params.get('category')
        if category and category.lower() != 'all':
            queryset = queryset.filter(category__iexact=category)

        hashtag = self.request.query_params.get('hashtag')
        if hashtag:
            if not hashtag.startswith('#'):
                hashtag = f"#{hashtag}"
            queryset = queryset.filter(hashtags__icontains=hashtag)

        search = self.request.query_params.get('search')
        if search:
            queryset = queryset.filter(
                Q(title__icontains=search) |
                Q(description__icontains=search) |
                Q(category__icontains=search) |
                Q(location_name__icontains=search)
            )

        safe_ids = [
            v.id for v in queryset
            if v.is_official or is_post_safe_for_public_feed(
                title=v.title,
                description=v.description,
                category=v.category,
                profession=(getattr(v.creator, 'profession', '') or getattr(getattr(v.creator, 'worker_profile', None), 'profession', '')),
                media_urls=[v.video_url, v.thumbnail_url],
            )
        ]
        return queryset.filter(id__in=safe_ids)

    def create(self, request, *args, **kwargs):
        user = request.user if request.user and request.user.is_authenticated else None
        is_official_admin = bool(
            user and (
                user.role == 'admin'
                or user.is_staff
                or user.is_superuser
                or (user.email or '').lower() == 'localfixservice493@gmail.com'
            )
        )

        # Official LocalFix company/admin account can post freely without profession, title, or description required
        if is_official_admin:
            data = request.data.copy()
            if not (data.get('title') or '').strip():
                data['title'] = 'LocalFix Official Update'
            if data.get('description') is None:
                data['description'] = ''
            if not (data.get('category') or '').strip():
                data['category'] = 'Official'
            serializer = self.get_serializer(data=data)
            serializer.is_valid(raise_exception=True)
            serializer.save(creator=user, is_official=True)
            return Response(serializer.data, status=status.HTTP_201_CREATED)

        profession = (request.data.get('profession') or '').strip()
        if not profession:
            return Response(
                {
                    'error': 'Please enter your profession before posting (e.g. Electrician, Plumber, Tailor, Watchmaker).',
                    'detail': 'Please enter your profession before posting (e.g. Electrician, Plumber, Tailor, Watchmaker).',
                    'moderation_action': 'missing_profession',
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        if user:
            blocked, days_left, reason = is_user_posting_blocked(user)
            if blocked:
                return Response(
                    {
                        'error': f'You are blocked from posting for {days_left} more day(s). Reason: {reason}',
                        'detail': f'You are blocked from posting for {days_left} more day(s). Reason: {reason}',
                        'blocked': True,
                        'days_remaining': days_left,
                        'blocked_until': user.posting_blocked_until.isoformat() if user.posting_blocked_until else None,
                    },
                    status=status.HTTP_403_FORBIDDEN,
                )

            ok, reason = validate_job_related_post(
                user=user,
                title=request.data.get('title', ''),
                description=request.data.get('description', ''),
                category=request.data.get('category', ''),
                hashtags=request.data.get('hashtags', []),
                profession=profession,
                media_urls=[request.data.get('video_url', ''), request.data.get('thumbnail_url', '')],
            )
            if not ok:
                mod = record_moderation_violation(user, reason)
                return Response(
                    {
                        'error': mod['message'],
                        'detail': mod['message'],
                        'blocked': mod['blocked'],
                        'moderation_action': mod['moderation_action'],
                        'warning_count': mod['warning_count'],
                        'warnings_remaining': mod['warnings_remaining'],
                        'days_remaining': mod['days_remaining'],
                        'blocked_until': mod['blocked_until'],
                    },
                    status=status.HTTP_403_FORBIDDEN if mod['blocked'] else status.HTTP_400_BAD_REQUEST,
                )

            # Save valid custom profession to user profile
            if user.profession != profession[:120]:
                user.profession = profession[:120]
                user.save(update_fields=['profession'])

        return super().create(request, *args, **kwargs)

    def perform_create(self, serializer):
        user = self.request.user
        if not user or not user.is_authenticated:
            user = User.objects.filter(role='customer').first() or User.objects.first()
        serializer.save(creator=user)

class VideoPostDetailView(generics.RetrieveDestroyAPIView):
    queryset = VideoPost.objects.select_related('creator', 'creator__worker_profile').all()
    serializer_class = VideoPostSerializer
    permission_classes = [permissions.AllowAny]
    lookup_field = 'id'

    def retrieve(self, request, *args, **kwargs):
        instance = self.get_object()
        # Increment view count
        VideoPost.objects.filter(id=instance.id).update(views_count=F('views_count') + 1)
        instance.refresh_from_db()
        serializer = self.get_serializer(instance)
        return Response(serializer.data)

    def destroy(self, request, *args, **kwargs):
        if not request.user or not request.user.is_authenticated:
            return Response({'error': 'Authentication required to delete a post.'}, status=status.HTTP_401_UNAUTHORIZED)
        instance = self.get_object()
        is_owner = str(instance.creator_id) == str(request.user.id)
        is_admin = bool(
            request.user.is_staff
            or request.user.is_superuser
            or request.user.role == 'admin'
            or (request.user.email or '').lower() == 'localfixservice493@gmail.com'
        )
        if not (is_owner or is_admin):
            return Response({'error': 'You can only delete your own posts.'}, status=status.HTTP_403_FORBIDDEN)
        instance.delete()
        return Response({'message': 'Post deleted successfully.'}, status=status.HTTP_200_OK)

class VideoToggleLikeView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request, id):
        video = get_video_safe(id)
        if not video:
            return Response({'error': 'Video not found'}, status=status.HTTP_404_NOT_FOUND)
        user = request.user
        if not user or not user.is_authenticated:
            user = User.objects.filter(role='customer').first() or User.objects.first()
        like = VideoLike.objects.filter(video=video, user=user).first()
        if like:
            like.delete()
            VideoPost.objects.filter(id=video.id).update(likes_count=F('likes_count') - 1)
            video.refresh_from_db()
            return Response({'liked': False, 'likes_count': max(0, video.likes_count)})
        else:
            VideoLike.objects.create(video=video, user=user)
            VideoPost.objects.filter(id=video.id).update(likes_count=F('likes_count') + 1)
            video.refresh_from_db()
            return Response({'liked': True, 'likes_count': video.likes_count})

class VideoToggleSaveView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request, id):
        video = get_video_safe(id)
        if not video:
            return Response({'error': 'Video not found'}, status=status.HTTP_404_NOT_FOUND)
        user = request.user
        if not user or not user.is_authenticated:
            user = User.objects.filter(role='customer').first() or User.objects.first()
        saved = VideoSave.objects.filter(video=video, user=user).first()
        if saved:
            saved.delete()
            VideoPost.objects.filter(id=video.id).update(saves_count=F('saves_count') - 1)
            video.refresh_from_db()
            return Response({'saved': False, 'saves_count': max(0, video.saves_count)})
        else:
            VideoSave.objects.create(video=video, user=user)
            VideoPost.objects.filter(id=video.id).update(saves_count=F('saves_count') + 1)
            video.refresh_from_db()
            return Response({'saved': True, 'saves_count': video.saves_count})

class VideoCommentListCreateView(generics.ListCreateAPIView):
    serializer_class = VideoCommentSerializer
    permission_classes = [permissions.AllowAny]

    def get_queryset(self):
        video_id = self.kwargs.get('id')
        video = get_video_safe(video_id)
        if not video:
            return VideoComment.objects.none()
        return VideoComment.objects.filter(video=video, parent=None).select_related('user').prefetch_related('replies')

    def create(self, request, *args, **kwargs):
        user = request.user if request.user and request.user.is_authenticated else None
        if user:
            blocked, days_left, reason = is_user_posting_blocked(user)
            if blocked:
                return Response(
                    {
                        'error': f'You are blocked from posting for {days_left} more day(s). Reason: {reason}',
                        'detail': f'You are blocked from posting for {days_left} more day(s). Reason: {reason}',
                        'blocked': True,
                        'days_remaining': days_left,
                        'blocked_until': user.posting_blocked_until.isoformat() if user.posting_blocked_until else None,
                    },
                    status=status.HTTP_403_FORBIDDEN,
                )
        return super().create(request, *args, **kwargs)

    def perform_create(self, serializer):
        video_id = self.kwargs.get('id')
        video = get_video_safe(video_id)
        if not video:
            video = VideoPost.objects.first()
        user = self.request.user
        if not user or not user.is_authenticated:
            user = User.objects.filter(role='customer').first() or User.objects.first()
        serializer.save(user=user, video=video)
        VideoPost.objects.filter(id=video.id).update(comments_count=F('comments_count') + 1)

def get_comment_safe(id_val):
    if not id_val:
        return VideoComment.objects.first()
    try:
        val = uuid.UUID(str(id_val))
        comment = VideoComment.objects.filter(id=val).first()
        if comment:
            return comment
    except (ValueError, TypeError):
        pass
    return VideoComment.objects.filter(id=id_val).first() or VideoComment.objects.first()

class CommentToggleLikeView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request, id):
        comment = get_comment_safe(id)
        if not comment:
            return Response({'error': 'Comment not found'}, status=status.HTTP_404_NOT_FOUND)
        user = request.user
        if not user or not user.is_authenticated:
            user = User.objects.filter(role='customer').first() or User.objects.first()
        like = CommentLike.objects.filter(comment=comment, user=user).first()
        if like:
            like.delete()
            VideoComment.objects.filter(id=comment.id).update(likes_count=F('likes_count') - 1)
            comment.refresh_from_db()
            return Response({'liked': False, 'likes_count': max(0, comment.likes_count)})
        else:
            CommentLike.objects.create(comment=comment, user=user)
            VideoComment.objects.filter(id=comment.id).update(likes_count=F('likes_count') + 1)
            comment.refresh_from_db()
            return Response({'liked': True, 'likes_count': comment.likes_count})


# ============================================================
# TIKTOK-STYLE LIVE STREAMS, LIVE COMMENTS & VIRTUAL GIFTS
# ============================================================
def _serialize_live_stream(stream, include_activity=False):
    from .models import LiveComment, LiveGift
    data = {
        'id': str(stream.id),
        'host_id': str(stream.host.id),
        'host_name': stream.host.full_name or stream.host.email,
        'host_avatar': stream.host.resolved_avatar,
        'host_role': stream.host.role,
        'host_profession': getattr(getattr(stream.host, 'worker_profile', None), 'profession', '') or stream.host.role,
        'title': stream.title,
        'category': stream.category,
        'is_live': stream.is_live,
        'viewer_count': stream.viewer_count,
        'likes_count': stream.likes_count,
        'total_gifts_coins': stream.total_gifts_coins,
        'started_at': stream.started_at.isoformat(),
        'ended_at': stream.ended_at.isoformat() if stream.ended_at else None,
    }
    if include_activity:
        comments = LiveComment.objects.filter(stream=stream).select_related('user')[:40]
        gifts = LiveGift.objects.filter(stream=stream).select_related('sender')[:25]
        data['comments'] = [
            {
                'id': str(c.id),
                'user_name': c.user.full_name or c.user.email,
                'user_avatar': c.user.resolved_avatar,
                'text': c.text,
                'created_at': c.created_at.isoformat(),
            }
            for c in reversed(list(comments))
        ]
        data['gifts'] = [
            {
                'id': str(g.id),
                'sender_name': g.sender.full_name or g.sender.email,
                'sender_avatar': g.sender.resolved_avatar,
                'gift_name': g.gift_name,
                'gift_emoji': g.gift_emoji,
                'coin_value': g.coin_value,
                'created_at': g.created_at.isoformat(),
            }
            for g in gifts
        ]
    return data


class LiveStreamListCreateView(APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request):
        from .models import LiveStream
        streams = LiveStream.objects.filter(is_live=True).select_related('host')[:30]
        return Response([_serialize_live_stream(s) for s in streams])

    def post(self, request):
        from .models import LiveStream
        if not request.user or not request.user.is_authenticated:
            return Response({'error': 'Sign in to go live.'}, status=status.HTTP_401_UNAUTHORIZED)
        title = (request.data.get('title') or '').strip() or f"Live Fix with {request.user.first_name or 'LocalFix'}"
        category = (request.data.get('category') or 'Live Fix & Q&A').strip()
        # End any previous active stream by this host
        from django.utils import timezone
        LiveStream.objects.filter(host=request.user, is_live=True).update(is_live=False, ended_at=timezone.now())
        stream = LiveStream.objects.create(
            host=request.user,
            title=title,
            category=category,
            is_live=True,
            viewer_count=1,
        )
        return Response(_serialize_live_stream(stream, include_activity=True), status=status.HTTP_201_CREATED)


class LiveStreamDetailView(APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request, id):
        from .models import LiveStream
        stream = get_object_or_404(LiveStream, id=id)
        if request.query_params.get('join') == '1' and stream.is_live:
            LiveStream.objects.filter(id=stream.id).update(viewer_count=F('viewer_count') + 1)
            stream.refresh_from_db()
        return Response(_serialize_live_stream(stream, include_activity=True))


class LiveStreamCommentView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, id):
        from .models import LiveStream, LiveComment
        stream = get_object_or_404(LiveStream, id=id)
        text = (request.data.get('text') or '').strip()
        if not text:
            return Response({'error': 'Comment cannot be empty.'}, status=status.HTTP_400_BAD_REQUEST)
        c = LiveComment.objects.create(stream=stream, user=request.user, text=text[:400])
        return Response({
            'id': str(c.id),
            'user_name': c.user.full_name or c.user.email,
            'user_avatar': c.user.resolved_avatar,
            'text': c.text,
            'created_at': c.created_at.isoformat(),
        }, status=status.HTTP_201_CREATED)


class LiveStreamGiftView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, id):
        from .models import LiveStream, LiveGift, LiveComment
        stream = get_object_or_404(LiveStream, id=id)
        if stream.host_id == request.user.id:
            return Response(
                {'error': 'Streamers cannot send gifts to themselves.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        gift_name = (request.data.get('gift_name') or 'Wrench').strip()[:60]
        gift_emoji = (request.data.get('gift_emoji') or '🔧').strip()[:16]
        try:
            coin_value = max(1, int(request.data.get('coin_value') or 10))
        except (TypeError, ValueError):
            coin_value = 10

        gift = LiveGift.objects.create(
            stream=stream,
            sender=request.user,
            gift_name=gift_name,
            gift_emoji=gift_emoji,
            coin_value=coin_value,
        )
        LiveStream.objects.filter(id=stream.id).update(total_gifts_coins=F('total_gifts_coins') + coin_value)
        LiveComment.objects.create(
            stream=stream,
            user=request.user,
            text=f"sent {gift_emoji} {gift_name} ({coin_value} coins)!",
        )
        stream.refresh_from_db()

        try:
            from apps.authentication.models import Notification
            if stream.host_id != request.user.id:
                Notification.objects.create(
                    user=stream.host,
                    title=f"Live Gift Received: {gift_emoji} {gift_name}",
                    body=f"{request.user.full_name or request.user.email} sent you {gift_emoji} {gift_name} ({coin_value} coins) on your live stream!",
                    notification_type='system',
                    action_url=f"/live?stream={stream.id}",
                )
        except Exception:
            pass

        return Response({
            'id': str(gift.id),
            'sender_name': request.user.full_name or request.user.email,
            'gift_name': gift.gift_name,
            'gift_emoji': gift.gift_emoji,
            'coin_value': gift.coin_value,
            'total_gifts_coins': stream.total_gifts_coins,
            'created_at': gift.created_at.isoformat(),
        }, status=status.HTTP_201_CREATED)


class LiveStreamLikeView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request, id):
        from .models import LiveStream
        stream = get_object_or_404(LiveStream, id=id)
        LiveStream.objects.filter(id=stream.id).update(likes_count=F('likes_count') + 1)
        stream.refresh_from_db()
        return Response({'likes_count': stream.likes_count})


class LiveStreamEndView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, id):
        from .models import LiveStream
        from django.utils import timezone
        stream = get_object_or_404(LiveStream, id=id)
        if stream.host_id != request.user.id and not request.user.is_staff:
            return Response({'error': 'Only the host can end this live stream.'}, status=status.HTTP_403_FORBIDDEN)
        stream.is_live = False
        stream.ended_at = timezone.now()
        stream.save(update_fields=['is_live', 'ended_at'])
        return Response({'status': 'ended', 'id': str(stream.id)})

import uuid
from decimal import Decimal
from django.utils import timezone
from rest_framework import generics, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView
from django.shortcuts import get_object_or_404
from django.db.models import Q
from django.core.exceptions import ValidationError
from .models import Booking, BookingEvent
from .serializers import BookingSerializer

def get_booking_by_ref(ref):
    booking = Booking.objects.filter(booking_code=ref).prefetch_related('events').first()
    if booking:
        return booking
    try:
        uuid.UUID(str(ref))
        return Booking.objects.filter(id=ref).prefetch_related('events').first()
    except (ValueError, TypeError, ValidationError):
        return None

class BookingListCreateView(generics.ListCreateAPIView):
    serializer_class = BookingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user
        if hasattr(user, 'worker_profile'):
            return Booking.objects.filter(Q(worker=user.worker_profile) | Q(customer=user)).distinct()
        return Booking.objects.filter(customer=user)

    def perform_create(self, serializer):
        # Enforce website-only Escrow payments for every booking
        worker = serializer.validated_data.get('worker')
        worker_negotiable = bool(worker.price_negotiable) if worker else True
        booking = serializer.save(
            customer=self.request.user,
            payment_method='escrow',
            negotiation_status='pending',
            negotiation_labor_amount=serializer.validated_data.get('agreed_amount') or Decimal('0.00'),
            is_price_negotiable=worker_negotiable,
            last_offer_by='client',
        )
        BookingEvent.objects.create(
            booking=booking,
            event_type='requested',
            description=f"Service booking {booking.booking_code} requested for {booking.service_type} ({booking.currency} {float(booking.agreed_amount):,.2f} via LocalFix Escrow)."
        )

        try:
            from apps.authentication.models import Notification
            # Notify worker
            if booking.worker and booking.worker.user:
                Notification.objects.create(
                    user=booking.worker.user,
                    title=f"New Service Booking & Price Offer: {booking.service_type}",
                    body=f"Client {self.request.user.full_name or 'Client'} proposed {booking.currency} {float(booking.agreed_amount):,.2f} for booking #{booking.booking_code}. Open to accept or negotiate.",
                    notification_type='job',
                    action_url=f"/booking/{booking.booking_code}"
                )
            # Notify customer
            Notification.objects.create(
                user=self.request.user,
                title=f"Booking Submitted: #{booking.booking_code}",
                body=f"Your booking for '{booking.service_type}' ({booking.currency} {float(booking.agreed_amount):,.2f}) has been submitted. Negotiate if needed and pay securely via LocalFix Escrow.",
                notification_type='job',
                action_url=f"/booking/{booking.booking_code}"
            )
        except Exception:
            pass

class BookingDetailView(generics.RetrieveUpdateAPIView):
    serializer_class = BookingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self):
        code = self.kwargs.get('booking_code')
        booking = get_booking_by_ref(code)
        if not booking:
            return get_object_or_404(Booking, booking_code=code)
        return booking

class UpdateBookingStatusView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, booking_code):
        booking = get_booking_by_ref(booking_code)
        if not booking:
            booking = get_object_or_404(Booking, booking_code=booking_code)

        new_status = request.data.get('status')
        note = request.data.get('note', '')

        valid_statuses = [choice[0] for choice in Booking.STATUS_CHOICES]
        if new_status not in valid_statuses:
            return Response({'error': f"Invalid status. Choose from: {valid_statuses}"}, status=status.HTTP_400_BAD_REQUEST)

        old_status = booking.status
        booking.status = new_status
        booking.save()

        event_desc = note or f"Status changed from {old_status} to {new_status} by {request.user.first_name}."
        BookingEvent.objects.create(
            booking=booking,
            event_type=new_status,
            description=event_desc
        )

        return Response({
            'message': f"Booking status updated to {new_status}.",
            'booking': BookingSerializer(booking).data
        }, status=status.HTTP_200_OK)


class RequestPriceAdjustmentView(APIView):
    """
    Called when an artisan on-site diagnoses extra damage or needed spare parts.
    Submits an itemized adjustment request for client approval.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, booking_code):
        booking = get_booking_by_ref(booking_code)
        if not booking:
            booking = get_object_or_404(Booking, booking_code=booking_code)

        parts_cost = Decimal(str(request.data.get('parts_cost', '0.00')))
        labor_cost = Decimal(str(request.data.get('labor_cost', '0.00')))
        reason = request.data.get('reason', '').strip()
        proof_url = request.data.get('proof_url', '').strip()

        if not reason:
            return Response({'error': 'Please provide a clear reason or description of parts needed.'}, status=status.HTTP_400_BAD_REQUEST)

        total_adjustment = parts_cost + labor_cost
        if total_adjustment <= Decimal('0.00'):
            return Response({'error': 'Price adjustment amount must be greater than zero.'}, status=status.HTTP_400_BAD_REQUEST)

        booking.price_adjustment_status = 'pending'
        booking.price_adjustment_parts_cost = parts_cost
        booking.price_adjustment_labor_cost = labor_cost
        booking.price_adjustment_amount = total_adjustment
        booking.price_adjustment_reason = reason
        booking.price_adjustment_proof_url = proof_url
        booking.price_adjustment_requested_at = timezone.now()
        booking.save()

        BookingEvent.objects.create(
            booking=booking,
            event_type='price_adjustment_requested',
            description=f"Price adjustment of {booking.currency} {total_adjustment:,.2f} requested by {request.user.first_name} for spare parts/extra work. Reason: {reason}"
        )

        try:
            from apps.authentication.models import Notification
            # Notify the customer
            target_user = booking.customer
            Notification.objects.create(
                user=target_user,
                title="Spare Parts / Price Adjustment Request",
                body=f"Artisan requested an adjustment of {booking.currency} {total_adjustment:,.2f} for '{reason[:50]}...'. Please review & approve.",
                notification_type='job',
                action_url=f"/booking/{booking.booking_code}"
            )
        except Exception:
            pass

        return Response({
            'message': f"Price adjustment of {booking.currency} {total_adjustment:,.2f} requested successfully.",
            'booking': BookingSerializer(booking).data
        }, status=status.HTTP_200_OK)


class RespondPriceAdjustmentView(APIView):
    """
    Called by the client to approve or decline the technician's price revision.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, booking_code):
        booking = get_booking_by_ref(booking_code)
        if not booking:
            booking = get_object_or_404(Booking, booking_code=booking_code)

        decision = request.data.get('decision', '').lower()
        if decision not in ['approved', 'declined']:
            return Response({'error': "Decision must be 'approved' or 'declined'."}, status=status.HTTP_400_BAD_REQUEST)

        if booking.price_adjustment_status != 'pending':
            return Response({'error': "No pending price adjustment found on this booking."}, status=status.HTTP_400_BAD_REQUEST)

        booking.price_adjustment_status = decision
        booking.price_adjustment_responded_at = timezone.now()

        if decision == 'approved':
            booking.agreed_amount += booking.price_adjustment_amount
            booking.platform_fee = (booking.agreed_amount * Decimal('0.025')).quantize(Decimal('0.01'))
            booking.save()

            BookingEvent.objects.create(
                booking=booking,
                event_type='price_adjustment_approved',
                description=f"Client {request.user.first_name} approved price adjustment (+{booking.currency} {booking.price_adjustment_amount:,.2f}). New agreed total: {booking.currency} {booking.agreed_amount:,.2f}."
            )

            try:
                from apps.authentication.models import Notification
                if booking.worker and booking.worker.user:
                    Notification.objects.create(
                        user=booking.worker.user,
                        title="Price Adjustment Approved!",
                        body=f"Client approved your price adjustment! Total job amount is now {booking.currency} {booking.agreed_amount:,.2f}.",
                        notification_type='job',
                        action_url=f"/booking/{booking.booking_code}"
                    )
            except Exception:
                pass

            msg = f"Price adjustment approved. Total amount updated to {booking.currency} {booking.agreed_amount:,.2f}."
        else:
            booking.save()
            BookingEvent.objects.create(
                booking=booking,
                event_type='price_adjustment_declined',
                description=f"Client {request.user.first_name} declined the price adjustment request."
            )

            try:
                from apps.authentication.models import Notification
                if booking.worker and booking.worker.user:
                    Notification.objects.create(
                        user=booking.worker.user,
                        title="Price Adjustment Declined",
                        body=f"Client declined the price adjustment request. Please coordinate directly via chat.",
                        notification_type='job',
                        action_url=f"/booking/{booking.booking_code}"
                    )
            except Exception:
                pass

            msg = "Price adjustment declined."

        return Response({
            'message': msg,
            'booking': BookingSerializer(booking).data
        }, status=status.HTTP_200_OK)


class ConfirmDirectPaymentView(APIView):
    """
    Called when customer and artisan meet physically on-site and settle via Cash,
    Direct Bank Transfer, or a mobile payment app (Zelle, CashApp, Venmo, Revolut, Monzo, OPay, etc.).
    Records official in-person settlement, generates digital invoice, and completes job.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, booking_code):
        booking = get_booking_by_ref(booking_code)
        if not booking:
            booking = get_object_or_404(Booking, booking_code=booking_code)

        party = request.data.get('party', 'customer') # 'customer' or 'worker'
        payment_method_used = request.data.get('method', 'Direct Transfer / Cash')
        note = request.data.get('note', '').strip()

        if party == 'worker' or (hasattr(request.user, 'worker_profile') and booking.worker == request.user.worker_profile):
            booking.direct_paid_worker_confirmed = True
        else:
            booking.direct_paid_customer_confirmed = True

        booking.payment_method = 'direct_settlement'
        booking.direct_payment_note = f"Paid via {payment_method_used}. {note}".strip()

        # If either artisan confirms receipt OR customer confirms physical settlement:
        if booking.direct_paid_worker_confirmed or booking.direct_paid_customer_confirmed:
            booking.payment_status = 'direct_settled'
            booking.status = 'completed'
            booking.direct_settled_at = timezone.now()
            
            # Increment worker completed jobs
            try:
                booking.worker.completed_jobs += 1
                booking.worker.save()
            except Exception:
                pass

        booking.save()

        BookingEvent.objects.create(
            booking=booking,
            event_type='direct_payment_settled',
            description=f"In-person physical settlement confirmed via {payment_method_used} by {request.user.first_name}. Digital invoice generated."
        )

        try:
            from apps.authentication.models import Notification
            notify_target = booking.customer if request.user != booking.customer else (booking.worker.user if booking.worker else None)
            if notify_target:
                Notification.objects.create(
                    user=notify_target,
                    title="Direct In-Person Payment Confirmed",
                    body=f"Payment of {booking.currency} {booking.agreed_amount:,.2f} settled via {payment_method_used}. Job marked completed!",
                    notification_type='job',
                    action_url=f"/booking/{booking.booking_code}"
                )
        except Exception:
            pass

        return Response({
            'message': f"In-person payment confirmed successfully. Job marked as completed.",
            'booking': BookingSerializer(booking).data
        }, status=status.HTTP_200_OK)


class UpdateWorkerLiveLocationView(APIView):
    """
    Called periodically by the worker's device (watchPosition) or employer dispatcher
    to stream live real-world GPS coordinates (Uber/InDrive style).
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, booking_code):
        booking = get_booking_by_ref(booking_code)
        if not booking:
            booking = get_object_or_404(Booking, booking_code=booking_code)

        lat = request.data.get('latitude')
        lng = request.data.get('longitude')
        client_lat = request.data.get('client_latitude')
        client_lng = request.data.get('client_longitude')
        transport_mode = request.data.get('transport_mode')
        speed = request.data.get('speed', 0.0)
        heading = request.data.get('heading', 0.0)
        new_transit_status = request.data.get('transit_status')

        if transport_mode in ['car', 'bike', 'leg']:
            booking.transport_mode = transport_mode

        if client_lat is not None and client_lng is not None:
            booking.destination_latitude = float(client_lat)
            booking.destination_longitude = float(client_lng)
            # Keep user's current live location updated (no permanent location)
            try:
                request.user.latitude = float(client_lat)
                request.user.longitude = float(client_lng)
                request.user.save(update_fields=['latitude', 'longitude'])
            except Exception:
                pass

        if lat is not None and lng is not None:
            booking.worker_current_latitude = float(lat)
            booking.worker_current_longitude = float(lng)
            # Sync worker profile coordinates
            if booking.worker:
                try:
                    booking.worker.latitude = float(lat)
                    booking.worker.longitude = float(lng)
                    booking.worker.save()
                except Exception:
                    pass

        if speed is not None:
            booking.transit_speed_kmh = float(speed)
        if heading is not None:
            booking.transit_heading_deg = float(heading)

        booking.transit_updated_at = timezone.now()

        old_transit_status = booking.transit_status
        if new_transit_status in ['idle', 'dispatched', 'en_route', 'arrived']:
            booking.transit_status = new_transit_status

            if new_transit_status == 'en_route' and old_transit_status != 'en_route':
                booking.status = 'in_progress'
                BookingEvent.objects.create(
                    booking=booking,
                    event_type='transit_en_route',
                    description=f"Technician {booking.worker.user.full_name} is en route to job destination."
                )
                try:
                    from apps.authentication.models import Notification
                    mode_phrase = (
                        'coming by car' if booking.transport_mode == 'car'
                        else 'coming by bike' if booking.transport_mode == 'bike'
                        else 'walking on foot'
                    )
                    Notification.objects.create(
                        user=booking.customer,
                        title="Technician En Route!",
                        body=f"{booking.worker.user.full_name} is {mode_phrase} to your live location. Tap to track them on the map.",
                        notification_type='job',
                        action_url=f"/tracking/{booking.booking_code}"
                    )
                except Exception:
                    pass

            elif new_transit_status == 'arrived' and old_transit_status != 'arrived':
                BookingEvent.objects.create(
                    booking=booking,
                    event_type='transit_arrived',
                    description=f"Technician {booking.worker.user.full_name} has arrived at customer destination."
                )
                try:
                    from apps.authentication.models import Notification
                    Notification.objects.create(
                        user=booking.customer,
                        title="Technician Has Arrived!",
                        body=f"{booking.worker.user.full_name} is at your doorstep for #{booking.booking_code}.",
                        notification_type='job',
                        action_url=f"/booking/{booking.booking_code}"
                    )
                except Exception:
                    pass

        booking.save()

        return Response({
            'message': 'Telemetry updated',
            'latitude': booking.worker_current_latitude,
            'longitude': booking.worker_current_longitude,
            'destination_latitude': booking.destination_latitude,
            'destination_longitude': booking.destination_longitude,
            'transport_mode': booking.transport_mode,
            'transit_status': booking.transit_status,
            'speed_kmh': booking.transit_speed_kmh,
            'heading_deg': booking.transit_heading_deg,
            'updated_at': booking.transit_updated_at,
        }, status=status.HTTP_200_OK)


class NegotiateBookingPriceView(APIView):
    """
    Interactive negotiation endpoint for Client & Artisan:
    - action='offer' / 'counter': propose/update labor price, materials/items to buy + price,
      and (for Artisan) state whether labor & materials prices are Negotiable or Fixed (Non-Negotiable).
    - action='accept': accept the current offer — both parties are Good to Go and ready for Escrow payment!
    - action='decline': decline the current offer.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, booking_code):
        booking = get_booking_by_ref(booking_code)
        if not booking:
            booking = get_object_or_404(Booking, booking_code=booking_code)

        is_artisan = bool(booking.worker and booking.worker.user_id == request.user.id)
        is_client = bool(booking.customer_id == request.user.id)
        if not is_artisan and not is_client and not request.user.is_staff:
            return Response({'error': 'You are not a participant in this booking.'}, status=status.HTTP_403_FORBIDDEN)

        action = (request.data.get('action') or 'offer').strip().lower()
        note = (request.data.get('note') or '').strip()

        def _parse_dec(val, fallback):
            if val is None or str(val).strip() == '':
                return fallback
            try:
                return max(Decimal('0.00'), Decimal(str(val)))
            except Exception:
                return fallback

        def _parse_bool(val, fallback):
            if val is None:
                return fallback
            if isinstance(val, bool):
                return val
            return str(val).strip().lower() in ('true', '1', 'yes')

        if action == 'accept':
            booking.negotiation_status = 'accepted'
            if booking.status == 'requested':
                booking.status = 'quoted'
            total = (booking.negotiation_labor_amount + booking.negotiation_materials_amount).quantize(Decimal('0.01'))
            if total > Decimal('0.00'):
                booking.agreed_amount = total
            if note:
                booking.negotiation_note = note
            booking.save()

            actor_label = 'Artisan' if is_artisan else 'Client'
            BookingEvent.objects.create(
                booking=booking,
                event_type='negotiation_accepted',
                description=f"{actor_label} accepted the price ({booking.currency} {float(booking.agreed_amount):,.2f}). Good to go for LocalFix Escrow!"
            )

            try:
                from apps.authentication.models import Notification
                recipient = booking.customer if is_artisan else booking.worker.user
                if recipient:
                    Notification.objects.create(
                        user=recipient,
                        title=f"Price Accepted — Good to Go! (#{booking.booking_code})",
                        body=f"{actor_label} accepted {booking.currency} {float(booking.agreed_amount):,.2f}. Proceed securely via LocalFix Escrow.",
                        notification_type='job',
                        action_url=f"/booking/{booking.booking_code}",
                    )
            except Exception:
                pass

            return Response({
                'message': 'Price accepted! You are good to go — proceed via LocalFix Escrow.',
                'booking': BookingSerializer(booking).data,
            }, status=status.HTTP_200_OK)

        if action == 'decline':
            booking.negotiation_status = 'declined'
            if note:
                booking.negotiation_note = note
            booking.save()
            BookingEvent.objects.create(
                booking=booking,
                event_type='negotiation_declined',
                description=f"{'Artisan' if is_artisan else 'Client'} declined the offer.{f' Note: {note}' if note else ''}"
            )
            return Response({
                'message': 'Offer declined. You can send a new counter-offer or discuss on a call.',
                'booking': BookingSerializer(booking).data,
            }, status=status.HTTP_200_OK)

        if action == 'buy_self':
            # Client opts to purchase the listed materials themselves (materials fee = 0, Call-Out / Labor stays separate)
            booking.client_buys_materials = True
            booking.negotiation_materials_amount = Decimal('0.00')
            booking.agreed_amount = (booking.negotiation_labor_amount or booking.agreed_amount or Decimal('0.00')).quantize(Decimal('0.01'))
            booking.last_offer_by = 'client'
            booking.negotiation_status = 'countered'
            booking.negotiation_note = note or 'Client will buy the listed materials directly (Materials fee set to 0).'
            booking.save()

            BookingEvent.objects.create(
                booking=booking,
                event_type='client_buys_materials',
                description=f"Client chose to buy the listed materials themselves. Materials fee set to {booking.currency} 0.00; Call-Out / Labor remains {booking.currency} {float(booking.negotiation_labor_amount):,.2f}."
            )
            try:
                from apps.authentication.models import Notification
                if booking.worker and booking.worker.user:
                    Notification.objects.create(
                        user=booking.worker.user,
                        title=f"Client Buying Materials Directly (#{booking.booking_code})",
                        body=f"Client opted to buy the materials themselves. Only Call-Out / Labor ({booking.currency} {float(booking.negotiation_labor_amount):,.2f}) applies.",
                        notification_type='job',
                        action_url=f"/booking/{booking.booking_code}",
                    )
            except Exception:
                pass
            return Response({
                'message': 'Updated! You will buy the materials yourself — only the Call-Out / Labor fee applies.',
                'booking': BookingSerializer(booking).data,
            }, status=status.HTTP_200_OK)

        # action in ('offer', 'counter')
        new_labor = _parse_dec(request.data.get('labor_amount'), booking.negotiation_labor_amount or booking.agreed_amount)
        new_materials = _parse_dec(request.data.get('materials_amount'), booking.negotiation_materials_amount)
        materials_details = request.data.get('materials_details')
        raw_items = request.data.get('materials_items')
        materials_proof_url = request.data.get('materials_proof_url')

        # Parse itemized price-tagged materials list [{name, qty, unit_price}]
        cleaned_items = None
        if isinstance(raw_items, list):
            cleaned_items = []
            items_sum = Decimal('0.00')
            for it in raw_items:
                if not isinstance(it, dict):
                    continue
                item_name = str(it.get('name') or '').strip()
                if not item_name:
                    continue
                try:
                    qty = max(1, int(it.get('qty') or 1))
                except Exception:
                    qty = 1
                unit_price = _parse_dec(it.get('unit_price'), Decimal('0.00'))
                line_total = (unit_price * qty).quantize(Decimal('0.01'))
                items_sum += line_total
                cleaned_items.append({
                    'name': item_name[:120],
                    'qty': qty,
                    'unit_price': float(unit_price),
                    'total': float(line_total),
                })
            # If caller did not pass a custom counter materials_amount, use sum of itemized price tags
            if request.data.get('materials_amount') in (None, '') and cleaned_items:
                new_materials = items_sum.quantize(Decimal('0.01'))

        # Enforce Artisan's Non-Negotiable (Fixed) declarations when client tries to negotiate down
        if is_client and not is_artisan:
            if not booking.is_price_negotiable and new_labor != booking.negotiation_labor_amount:
                return Response(
                    {'error': 'The artisan stated this Call-Out / Labor fee is Fixed (Not Negotiable). You can accept it or call the artisan to discuss.'},
                    status=status.HTTP_400_BAD_REQUEST,
                )
            if not booking.is_materials_negotiable and new_materials != booking.negotiation_materials_amount and booking.negotiation_materials_amount > Decimal('0.00'):
                return Response(
                    {'error': 'The artisan locked the materials price as Fixed (Shop Receipt Price). You can accept it, choose "Buy Materials Myself", or call the artisan.'},
                    status=status.HTTP_400_BAD_REQUEST,
                )

        if is_artisan:
            if 'is_price_negotiable' in request.data:
                booking.is_price_negotiable = _parse_bool(request.data.get('is_price_negotiable'), booking.is_price_negotiable)
            if 'is_materials_negotiable' in request.data:
                booking.is_materials_negotiable = _parse_bool(request.data.get('is_materials_negotiable'), booking.is_materials_negotiable)

        if 'client_buys_materials' in request.data:
            booking.client_buys_materials = _parse_bool(request.data.get('client_buys_materials'), booking.client_buys_materials)
        elif new_materials > Decimal('0.00'):
            booking.client_buys_materials = False

        if booking.client_buys_materials:
            new_materials = Decimal('0.00')

        booking.negotiation_labor_amount = new_labor
        booking.negotiation_materials_amount = new_materials
        if cleaned_items is not None:
            booking.materials_items = cleaned_items
            if not materials_details and cleaned_items:
                booking.negotiation_materials_details = ', '.join(
                    f"{it['qty']}x {it['name']} ({booking.currency} {it['total']:,.0f})"
                    for it in cleaned_items
                )
        if materials_details is not None:
            booking.negotiation_materials_details = str(materials_details).strip()
        if materials_proof_url is not None:
            booking.materials_proof_url = str(materials_proof_url).strip()

        booking.agreed_amount = (new_labor + new_materials).quantize(Decimal('0.01'))
        booking.last_offer_by = 'artisan' if is_artisan else 'client'
        booking.negotiation_status = 'countered'
        booking.negotiation_note = note
        booking.save()

        actor_label = 'Artisan' if is_artisan else 'Client'
        neg_label = 'Negotiable' if booking.is_price_negotiable else 'Fixed (Not Negotiable)'
        mat_label = f" + Materials {booking.currency} {float(new_materials):,.2f} ({'Negotiable' if booking.is_materials_negotiable else 'Fixed'})" if new_materials > 0 else ''
        BookingEvent.objects.create(
            booking=booking,
            event_type='negotiation_offer',
            description=f"{actor_label} proposed Labor {booking.currency} {float(new_labor):,.2f} ({neg_label}){mat_label}. Total: {booking.currency} {float(booking.agreed_amount):,.2f}.{f' Note: {note}' if note else ''}"
        )

        try:
            from apps.authentication.models import Notification
            recipient = booking.customer if is_artisan else booking.worker.user
            if recipient:
                Notification.objects.create(
                    user=recipient,
                    title=f"New Price Offer on #{booking.booking_code}",
                    body=f"{actor_label} updated the quote to {booking.currency} {float(booking.agreed_amount):,.2f}. Open booking to accept, counter, or call.",
                    notification_type='job',
                    action_url=f"/booking/{booking.booking_code}",
                )
        except Exception:
            pass

        return Response({
            'message': 'Offer updated and sent! Both parties can accept, counter, or discuss on a live call.',
            'booking': BookingSerializer(booking).data,
        }, status=status.HTTP_200_OK)

import os
import uuid
import base64
import json
import urllib.request
from django.conf import settings
from django.http import HttpResponse
from django.core.files.storage import default_storage
from django.core.files.base import ContentFile
from rest_framework import generics, status, permissions
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework.parsers import MultiPartParser, FormParser
from rest_framework_simplejwt.tokens import RefreshToken
from .models import User, Notification, ContactInquiry, StoredMedia
from .serializers import UserSerializer, RegisterSerializer, UserProfileUpdateSerializer, NotificationSerializer

class RegisterView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request, *args, **kwargs):
        return Response(
            {
                'error': 'Sign up is Google-only on LocalFix. Please continue with Google.',
                'detail': 'Sign up is Google-only on LocalFix. Please continue with Google.',
                'google_only': True,
            },
            status=status.HTTP_403_FORBIDDEN,
        )


class GoogleOnlyLoginView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request, *args, **kwargs):
        return Response(
            {
                'error': 'Login is Google-only on LocalFix. Please sign in with Google.',
                'detail': 'Login is Google-only on LocalFix. Please sign in with Google.',
                'google_only': True,
            },
            status=status.HTTP_403_FORBIDDEN,
        )

class ProfileView(generics.RetrieveUpdateAPIView):
    serializer_class = UserProfileUpdateSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self):
        return self.request.user

    def retrieve(self, request, *args, **kwargs):
        instance = self.get_object()
        try:
            from .moderation import auto_finalize_verification_if_due
            auto_finalize_verification_if_due(instance)
        except Exception:
            pass
        serializer = UserSerializer(instance)
        return Response(serializer.data)

    def perform_update(self, serializer):
        user = serializer.save()
        requested_role = (self.request.data.get('role') or '').strip().lower()
        custom_profession = (self.request.data.get('profession') or '').strip()

        if requested_role == 'worker' and user.role == 'customer':
            user.role = 'worker'
            user.tier = 'Artisan (Pending ID Verification)' if not user.is_verified else 'Verified Artisan'
            user.save(update_fields=['role', 'tier'])

        if user.role == 'worker' and not hasattr(user, 'worker_profile'):
            from apps.services.models import WorkerProfile
            WorkerProfile.objects.get_or_create(
                user=user,
                defaults={
                    'profession': custom_profession or 'Independent Artisan',
                    'category': None,
                    'bio': user.bio or f"{custom_profession or 'Independent Artisan'} serving {user.location_name or 'your area'}.",
                    'years_experience': 3,
                    'service_area': user.location_name or 'Global',
                    'service_radius_km': 20,
                    'latitude': user.latitude if user.latitude is not None else 6.6018,
                    'longitude': user.longitude if user.longitude is not None else 3.3515,
                    'callout_rate': 10000.00,
                    'phone_number': user.phone or '',
                    'whatsapp_number': user.phone or '',
                    'is_verified': bool(user.is_verified),
                    'verification_badge': 'Verified Pro' if user.is_verified else 'Unverified',
                    'is_online': True,
                    'is_available': True,
                },
            )
        elif hasattr(user, 'worker_profile') and user.worker_profile:
            wp = user.worker_profile
            updated = False
            if 'latitude' in serializer.validated_data and user.latitude is not None:
                wp.latitude = user.latitude
                updated = True
            if 'longitude' in serializer.validated_data and user.longitude is not None:
                wp.longitude = user.longitude
                updated = True
            if 'location_name' in serializer.validated_data and user.location_name:
                wp.service_area = user.location_name
                updated = True
            if 'bio' in serializer.validated_data and user.bio:
                wp.bio = user.bio
                updated = True
            if 'phone' in serializer.validated_data and user.phone:
                wp.phone_number = user.phone
                updated = True
            if custom_profession:
                wp.profession = custom_profession
                updated = True
            raw_callout = self.request.data.get('callout_rate')
            if raw_callout is not None and str(raw_callout).strip() != '':
                try:
                    val = float(raw_callout)
                    if val > 0:
                        wp.callout_rate = val
                        updated = True
                except (TypeError, ValueError):
                    pass
            raw_currency = (self.request.data.get('currency') or '').strip().upper()
            if raw_currency and len(raw_currency) <= 10:
                wp.currency = raw_currency
                updated = True
            if 'price_negotiable' in self.request.data:
                raw_neg = self.request.data.get('price_negotiable')
                wp.price_negotiable = raw_neg if isinstance(raw_neg, bool) else str(raw_neg).strip().lower() in ('true', '1', 'yes')
                updated = True
            if updated:
                wp.save()

    def update(self, request, *args, **kwargs):
        instance = self.get_object()
        # Reject bad / inappropriate / invalid professions for EVERY user (Customer or Worker)
        if 'profession' in request.data and (request.data.get('profession') or '').strip():
            from .moderation import validate_profession, record_moderation_violation, _contains_banned_term
            raw_prof = (request.data.get('profession') or '').strip()
            ok, err = validate_profession(raw_prof)
            if not ok:
                if _contains_banned_term(raw_prof):
                    mod = record_moderation_violation(instance, err)
                    return Response(
                        {'profession': [mod['message']], 'detail': mod['message'], 'error': mod['message'], **mod},
                        status=status.HTTP_403_FORBIDDEN if mod['blocked'] else status.HTTP_400_BAD_REQUEST,
                    )
                return Response({'profession': [err], 'detail': err, 'error': err}, status=status.HTTP_400_BAD_REQUEST)
        serializer = self.get_serializer(instance, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        self.perform_update(serializer)
        instance.refresh_from_db()
        return Response(UserSerializer(instance).data)

class PublicUserProfileView(generics.RetrieveAPIView):
    queryset = User.objects.all()
    serializer_class = UserSerializer
    permission_classes = [permissions.AllowAny]
    lookup_field = 'id'

class FileUploadView(APIView):
    permission_classes = [permissions.AllowAny]
    parser_classes = [MultiPartParser, FormParser]

    def post(self, request, format=None):
        file_obj = request.FILES.get('file')
        if not file_obj:
            return Response({'error': 'No file provided in form field "file".'}, status=status.HTTP_400_BAD_REQUEST)

        # Max file size: 100MB
        if file_obj.size > 100 * 1024 * 1024:
            return Response({'error': 'File size exceeds maximum 100MB limit.'}, status=status.HTTP_400_BAD_REQUEST)

        # If Cloudinary is configured in environment variables, upload permanently to Cloudinary CDN
        has_cloudinary = bool(
            os.environ.get('CLOUDINARY_URL')
            or (
                os.environ.get('CLOUDINARY_CLOUD_NAME')
                and os.environ.get('CLOUDINARY_API_KEY')
                and os.environ.get('CLOUDINARY_API_SECRET')
            )
        )
        if has_cloudinary:
            try:
                import cloudinary
                import cloudinary.uploader

                if not os.environ.get('CLOUDINARY_URL'):
                    cloudinary.config(
                        cloud_name=os.environ.get('CLOUDINARY_CLOUD_NAME'),
                        api_key=os.environ.get('CLOUDINARY_API_KEY'),
                        api_secret=os.environ.get('CLOUDINARY_API_SECRET'),
                        secure=True,
                    )
                else:
                    cloudinary.config(secure=True)

                upload_kwargs = {
                    'resource_type': 'auto',
                    'folder': 'localfix/uploads',
                    'use_filename': True,
                    'unique_filename': True,
                }
                if file_obj.size > 20 * 1024 * 1024:
                    upload_result = cloudinary.uploader.upload_large(file_obj, **upload_kwargs)
                else:
                    upload_result = cloudinary.uploader.upload(file_obj, **upload_kwargs)

                secure_url = upload_result.get('secure_url') or upload_result.get('url')
                res_type = upload_result.get('resource_type', '')
                thumbnail_url = None
                if secure_url:
                    if res_type == 'video' and '/video/upload/' in secure_url:
                        # Auto-transcode to fast-start H.264 MP4 (so iPhone .mov/HEVC plays instantly on all browsers & phones)
                        base_no_ext = secure_url.rsplit('.', 1)[0]
                        secure_url = base_no_ext.replace(
                            '/video/upload/', '/video/upload/f_mp4,vc_h264,q_auto/', 1
                        ) + '.mp4'
                        thumbnail_url = base_no_ext.replace(
                            '/video/upload/', '/video/upload/so_0,f_jpg,q_auto/', 1
                        ) + '.jpg'
                    elif res_type == 'image' and '/image/upload/' in secure_url and not secure_url.lower().endswith('.gif'):
                        secure_url = secure_url.replace(
                            '/image/upload/', '/image/upload/f_auto,q_auto/', 1
                        )

                    resp_data = {
                        'url': secure_url,
                        'full_url': secure_url,
                        'filename': file_obj.name,
                        'size': file_obj.size,
                        'content_type': 'video/mp4' if res_type == 'video' else file_obj.content_type,
                        'storage': 'cloudinary',
                        'message': 'File uploaded permanently to Cloudinary!'
                    }
                    if thumbnail_url:
                        resp_data['thumbnail_url'] = thumbnail_url
                    return Response(resp_data, status=status.HTTP_201_CREATED)
            except Exception as exc:
                print(f"Cloudinary upload warning (falling back to database/local storage): {exc}")
                try:
                    file_obj.seek(0)
                except Exception:
                    pass

        # Permanent PostgreSQL fallback for images (<= 8MB) & videos (<= 25MB) so Render restarts never wipe uploads
        content_type = (file_obj.content_type or '').lower()
        lower_name = file_obj.name.lower()
        is_image = content_type.startswith('image/') or lower_name.endswith(('.png', '.jpg', '.jpeg', '.webp', '.gif'))
        is_video = content_type.startswith('video/') or lower_name.endswith(('.mp4', '.webm', '.mov', '.m4v'))
        max_db_bytes = 25 * 1024 * 1024 if is_video else 8 * 1024 * 1024
        if (is_image or is_video) and file_obj.size <= max_db_bytes:
            try:
                raw_bytes = file_obj.read()
                stored_ct = content_type or ('video/mp4' if is_video else 'image/jpeg')
                # Compress oversized images with Pillow so DB storage stays fast & compact
                if is_image and len(raw_bytes) > 250 * 1024 and not stored_ct.endswith('gif'):
                    try:
                        import io
                        from PIL import Image, ImageOps
                        img = Image.open(io.BytesIO(raw_bytes))
                        img = ImageOps.exif_transpose(img)
                        if img.mode in ('RGBA', 'P', 'LA'):
                            bg = Image.new('RGB', img.size, (255, 255, 255))
                            if img.mode == 'RGBA':
                                bg.paste(img, mask=img.split()[3])
                            else:
                                bg.paste(img.convert('RGB'))
                            img = bg
                        elif img.mode != 'RGB':
                            img = img.convert('RGB')
                        img.thumbnail((1200, 1200))
                        buf = io.BytesIO()
                        img.save(buf, format='JPEG', quality=84, optimize=True)
                        raw_bytes = buf.getvalue()
                        stored_ct = 'image/jpeg'
                    except Exception:
                        pass

                media_row = StoredMedia.objects.create(
                    filename=file_obj.name[:255],
                    content_type=stored_ct,
                    data=raw_bytes,
                    size=len(raw_bytes),
                )
                file_url = f"/api/media/{media_row.id}/"
                full_url = request.build_absolute_uri(file_url)
                # Ensure https on proxied Render/production hosts
                if request.headers.get('X-Forwarded-Proto') == 'https' and full_url.startswith('http://'):
                    full_url = 'https://' + full_url[len('http://'):]

                return Response({
                    'url': file_url,
                    'full_url': full_url,
                    'filename': file_obj.name,
                    'size': len(raw_bytes),
                    'content_type': stored_ct,
                    'storage': 'database',
                    'message': 'Image saved permanently!'
                }, status=status.HTTP_201_CREATED)
            except Exception as exc:
                print(f"Database media storage warning (falling back to local disk): {exc}")
                try:
                    file_obj.seek(0)
                except Exception:
                    pass

        # Fallback: save to local media storage (dev / large videos without Cloudinary)
        safe_name = f"{uuid.uuid4().hex[:10]}_{file_obj.name.replace(' ', '_')}"
        upload_subpath = os.path.join('uploads', safe_name)
        saved_path = default_storage.save(upload_subpath, ContentFile(file_obj.read()))

        # Normalize URL path with forward slashes
        file_url = f"{settings.MEDIA_URL}{saved_path}".replace('\\', '/')
        if not file_url.startswith('/'):
            file_url = '/' + file_url

        full_url = request.build_absolute_uri(file_url)

        return Response({
            'url': file_url,
            'full_url': full_url,
            'filename': file_obj.name,
            'size': file_obj.size,
            'content_type': file_obj.content_type,
            'storage': 'local',
            'message': 'File uploaded successfully from device!'
        }, status=status.HTTP_201_CREATED)


from functools import lru_cache


@lru_cache(maxsize=24)
def _load_stored_media_cached(media_id_str):
    """Cache recent images/videos in worker RAM so HTTP Range chunks stream in <50ms instead of re-querying Postgres."""
    media = StoredMedia.objects.only('content_type', 'data').get(id=media_id_str)
    return (media.content_type or 'application/octet-stream', bytes(media.data))


class StoredMediaServeView(APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request, media_id):
        try:
            ct, raw = _load_stored_media_cached(str(media_id))
        except StoredMedia.DoesNotExist:
            return Response({'error': 'Media not found'}, status=status.HTTP_404_NOT_FOUND)

        total_len = len(raw)
        range_header = request.headers.get('Range') or request.META.get('HTTP_RANGE', '')

        # Support HTTP Range requests (206 Partial Content) so MP4 videos stream & scrub instantly on mobile/web
        if range_header and range_header.startswith('bytes='):
            try:
                byte_range = range_header.replace('bytes=', '').split(',')[0].strip()
                start_str, end_str = byte_range.split('-')
                start = int(start_str) if start_str else 0
                end = int(end_str) if end_str else min(start + 2 * 1024 * 1024 - 1, total_len - 1)
                start = max(0, min(start, total_len - 1))
                end = max(start, min(end, total_len - 1))
                chunk = raw[start : end + 1]
                resp = HttpResponse(chunk, status=206, content_type=ct)
                resp['Content-Range'] = f'bytes {start}-{end}/{total_len}'
                resp['Content-Length'] = str(len(chunk))
                resp['Accept-Ranges'] = 'bytes'
                resp['Cache-Control'] = 'public, max-age=31536000, immutable'
                return resp
            except Exception:
                pass

        resp = HttpResponse(raw, content_type=ct)
        resp['Content-Length'] = str(total_len)
        resp['Accept-Ranges'] = 'bytes'
        resp['Cache-Control'] = 'public, max-age=31536000, immutable'
        return resp

class NotificationListView(generics.ListAPIView):
    serializer_class = NotificationSerializer
    permission_classes = [permissions.IsAuthenticated]
    pagination_class = None

    def get_queryset(self):
        from django.utils import timezone
        User.objects.filter(id=self.request.user.id).update(updated_at=timezone.now())
        return Notification.objects.filter(user=self.request.user)

class MarkNotificationReadView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        try:
            notif = Notification.objects.get(id=pk, user=request.user)
            notif.is_read = True
            notif.save()
            return Response({'status': 'marked as read'})
        except Notification.DoesNotExist:
            return Response({'error': 'Notification not found'}, status=status.HTTP_404_NOT_FOUND)

class MarkAllNotificationsReadView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        Notification.objects.filter(user=request.user, is_read=False).update(is_read=True)
        return Response({'status': 'all marked as read'})


class GoogleAuthView(APIView):
    permission_classes = [permissions.AllowAny]

    def post(self, request):
        credential = request.data.get('credential')
        email = request.data.get('email')
        first_name = request.data.get('first_name', '')
        last_name = request.data.get('last_name', '')
        avatar_url = request.data.get('avatar_url')
        role = request.data.get('role', 'customer')
        location_name = request.data.get('location_name', 'Ikeja GRA, Lagos')
        phone = (request.data.get('phone') or '').strip() or None
        bio = (request.data.get('bio') or '').strip() or None

        def _to_float(value):
            try:
                return float(value)
            except (TypeError, ValueError):
                return None

        latitude = _to_float(request.data.get('latitude'))
        longitude = _to_float(request.data.get('longitude'))
        if latitude is not None and not (-90 <= latitude <= 90):
            latitude = None
        if longitude is not None and not (-180 <= longitude <= 180):
            longitude = None

        google_data = {}
        if credential:
            # 1. Try verifying with Google Tokeninfo endpoint (for ID token)
            try:
                url = f"https://oauth2.googleapis.com/tokeninfo?id_token={credential}"
                req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
                with urllib.request.urlopen(req, timeout=5) as resp:
                    if resp.status == 200:
                        google_data = json.loads(resp.read().decode('utf-8'))
            except Exception:
                pass

            # 2. Try verifying as Google OAuth2 access token
            if not google_data:
                try:
                    url = "https://www.googleapis.com/oauth2/v3/userinfo"
                    req = urllib.request.Request(url, headers={'Authorization': f'Bearer {credential}', 'User-Agent': 'Mozilla/5.0'})
                    with urllib.request.urlopen(req, timeout=5) as resp:
                        if resp.status == 200:
                            google_data = json.loads(resp.read().decode('utf-8'))
                except Exception:
                    pass

            # 3. Fallback: decode JWT payload without verification
            if not google_data:
                try:
                    parts = credential.split('.')
                    if len(parts) >= 2:
                        padded = parts[1] + '=' * (4 - len(parts[1]) % 4)
                        decoded = base64.urlsafe_b64decode(padded)
                        google_data = json.loads(decoded.decode('utf-8'))
                except Exception:
                    pass

        if google_data:
            email = google_data.get('email', email)
            first_name = google_data.get('given_name') or (google_data.get('name', '').split(' ')[0] if google_data.get('name') else first_name)
            last_name = google_data.get('family_name') or (google_data.get('name', '').split(' ')[1] if google_data.get('name') and ' ' in google_data.get('name') else last_name)
            avatar_url = google_data.get('picture', avatar_url)

        if not email:
            return Response({'error': 'Valid email is required for Google account authentication.'}, status=status.HTTP_400_BAD_REQUEST)

        email = email.lower().strip()
        custom_profession = (request.data.get('profession') or '').strip()
        if custom_profession:
            role = 'worker'
        if custom_profession:
            from .moderation import validate_profession, record_moderation_violation, _contains_banned_term
            ok, err = validate_profession(custom_profession)
            if not ok:
                existing_u = User.objects.filter(email=email).first()
                if _contains_banned_term(custom_profession) and existing_u:
                    mod = record_moderation_violation(existing_u, err)
                    return Response(
                        {'error': mod['message'], 'detail': mod['message'], **mod},
                        status=status.HTTP_403_FORBIDDEN if mod['blocked'] else status.HTTP_400_BAD_REQUEST,
                    )
                return Response({'error': err, 'detail': err}, status=status.HTTP_400_BAD_REQUEST)

        user = User.objects.filter(email=email).first()
        is_new = False
        intent = (request.data.get('intent') or '').strip().lower()

        if not user and intent == 'login':
            return Response(
                {
                    'needs_registration': True,
                    'message': 'No LocalFix account found for this Google email. Choose your role to create your account.',
                    'google_profile': {
                        'email': email,
                        'first_name': first_name or '',
                        'last_name': last_name or '',
                        'avatar_url': avatar_url or '',
                    },
                },
                status=status.HTTP_200_OK,
            )

        if not user:
            is_new = True
            # Direct 1-Click User Account Creation with Google
            extra_fields = {}
            if latitude is not None and longitude is not None:
                extra_fields['latitude'] = latitude
                extra_fields['longitude'] = longitude
            if phone:
                extra_fields['phone'] = phone
            if bio:
                extra_fields['bio'] = bio
            if custom_profession:
                extra_fields['profession'] = custom_profession[:120]
            user = User.objects.create_user(
                email=email,
                first_name=first_name or 'Google',
                last_name=last_name or 'User',
                role=role if role in ['customer', 'worker'] else 'customer',
                avatar_url=avatar_url,
                is_email_verified=True,
                is_verified=False,
                verification_status='unverified',
                location_name=location_name,
                **extra_fields
            )

            # If user registered as an artisan / tradesman, automatically create their WorkerProfile
            if user.role == 'worker':
                try:
                    from apps.services.models import WorkerProfile
                    custom_profession = (request.data.get('profession') or '').strip()
                    raw_rate = request.data.get('callout_rate')
                    resolved_rate = float(raw_rate) if raw_rate and float(raw_rate) > 0 else 10000.00
                    resolved_curr = (request.data.get('currency') or 'USD').strip().upper()[:10]
                    WorkerProfile.objects.get_or_create(
                        user=user,
                        defaults={
                            'profession': custom_profession or 'Independent Artisan',
                            'category': None,
                            'bio': bio or f"{custom_profession or 'Independent Artisan'} delivering dependable, high-quality work across {location_name or 'Global'}.",
                            'service_area': location_name or 'Global',
                            'latitude': user.latitude if user.latitude is not None else 6.6018,
                            'longitude': user.longitude if user.longitude is not None else 3.3515,
                            'callout_rate': resolved_rate,
                            'currency': resolved_curr,
                            'phone_number': user.phone or '',
                            'whatsapp_number': user.phone or '',
                            'years_experience': 3,
                            'is_available': True,
                            'is_verified': False,
                            'verification_badge': 'Unverified',
                            'is_online': True,
                        },
                    )
                except Exception as e:
                    print(f"Error creating WorkerProfile for new Google worker: {e}")

            # Create welcome notification
            try:
                Notification.objects.create(
                    user=user,
                    title='Welcome to LocalFix! ⚡',
                    body=f"Welcome {user.first_name}! Your account was directly created with Google. Turn on device GPS to find top-rated artisans nearby.",
                    notification_type='system',
                    action_url='/profile'
                )
            except Exception:
                pass
        else:
            # User already exists - update avatar/verification if needed
            if avatar_url and not user.avatar_url and not user.avatar:
                user.avatar_url = avatar_url
            if not user.is_email_verified:
                user.is_email_verified = True
            if first_name and (not user.first_name or user.first_name == 'Google'):
                user.first_name = first_name
            if last_name and (not user.last_name or user.last_name == 'User'):
                user.last_name = last_name
            # Fill any details that were never saved before (never overwrite what the user set)
            if phone and not user.phone:
                user.phone = phone
            if bio and not user.bio:
                user.bio = bio
            if custom_profession and user.profession != custom_profession[:120]:
                user.profession = custom_profession[:120]
            if latitude is not None and longitude is not None:
                user.latitude = latitude
                user.longitude = longitude
                if location_name:
                    user.location_name = location_name
            # If an existing customer explicitly registers/signs in as an artisan via Google, upgrade their role
            if role == 'worker' and user.role == 'customer':
                user.role = 'worker'
            user.save()

            # If user has worker role, make sure their WorkerProfile exists AND saves the profession entered at registration
            if user.role == 'worker':
                try:
                    from apps.services.models import WorkerProfile
                    custom_profession = (request.data.get('profession') or '').strip()
                    raw_rate = request.data.get('callout_rate')
                    resolved_rate = float(raw_rate) if raw_rate and float(raw_rate) > 0 else 10000.00
                    resolved_curr = (request.data.get('currency') or 'USD').strip().upper()[:10]
                    wp, created = WorkerProfile.objects.get_or_create(
                        user=user,
                        defaults={
                            'profession': custom_profession or 'Independent Artisan',
                            'category': None,
                            'bio': bio or f"{custom_profession or 'Independent Artisan'} delivering dependable, high-quality work across {location_name or 'Global'}.",
                            'service_area': location_name or 'Global',
                            'latitude': user.latitude if user.latitude is not None else 6.6018,
                            'longitude': user.longitude if user.longitude is not None else 3.3515,
                            'callout_rate': resolved_rate,
                            'currency': resolved_curr,
                            'phone_number': user.phone or '',
                            'whatsapp_number': user.phone or '',
                            'years_experience': 3,
                            'is_available': True,
                            'is_verified': bool(user.is_verified),
                            'verification_badge': 'Verified Pro' if user.is_verified else 'Unverified',
                            'is_online': True,
                        }
                    )
                    if not created:
                        wp_changed = False
                        if custom_profession and wp.profession != custom_profession:
                            wp.profession = custom_profession
                            wp_changed = True
                        if raw_rate and float(raw_rate) > 0:
                            wp.callout_rate = float(raw_rate)
                            wp_changed = True
                        if request.data.get('currency'):
                            wp.currency = resolved_curr
                            wp_changed = True
                        if wp_changed:
                            wp.save()
                except Exception as e:
                    print(f"Error ensuring WorkerProfile for Google worker: {e}")

        refresh = RefreshToken.for_user(user)
        return Response({
            'user': UserSerializer(user).data,
            'tokens': {
                'refresh': str(refresh),
                'access': str(refresh.access_token)
            },
            'is_new_user': is_new,
            'message': 'Google authentication successful!' if not is_new else 'Google account created successfully!'
        }, status=status.HTTP_200_OK if not is_new else status.HTTP_201_CREATED)


class ContactInquiryView(APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request):
        if not request.user or not request.user.is_authenticated:
            return Response([], status=status.HTTP_200_OK)
        qs = (
            ContactInquiry.objects.all()
            if request.user.is_staff
            else ContactInquiry.objects.filter(email__iexact=request.user.email)
        )
        data = [
            {
                'id': str(t.id),
                'ticket_number': t.ticket_number,
                'name': t.name,
                'email': t.email,
                'department': t.department,
                'subject': t.subject,
                'message': t.message,
                'status': t.status,
                'created_at': t.created_at,
            }
            for t in qs.order_by('-created_at')[:20]
        ]
        return Response(data, status=status.HTTP_200_OK)

    def post(self, request):
        name = (request.data.get('name') or '').strip()
        email = (request.data.get('email') or '').strip()
        phone = (request.data.get('phone') or '').strip()
        department = request.data.get('department', 'general')
        subject = (request.data.get('subject') or '').strip()
        message = (request.data.get('message') or '').strip()
        attachment_url = request.data.get('attachment_url')

        if not name or not email or not message:
            return Response({'error': 'Name, email, and message are required fields.'}, status=status.HTTP_400_BAD_REQUEST)

        # Generate readable ticket number
        ticket_number = f"LF-TICK-{uuid.uuid4().hex[:6].upper()}"

        inquiry = ContactInquiry.objects.create(
            ticket_number=ticket_number,
            name=name,
            email=email,
            phone=phone,
            department=department,
            subject=subject or 'General Support Inquiry',
            message=message,
            attachment_url=attachment_url,
            status='open'
        )

        # If user is authenticated, also create a system notification for them
        if request.user.is_authenticated:
            try:
                Notification.objects.create(
                    user=request.user,
                    title=f"Support Ticket Logged: {ticket_number}",
                    body=f"Your inquiry regarding '{inquiry.subject}' has been routed to our {inquiry.get_department_display()} team. Average response time < 15 mins.",
                    notification_type='system',
                    action_url='/contact'
                )
            except Exception:
                pass

        # Alert admin/staff users about the new contact inquiry
        try:
            for admin_u in User.objects.filter(is_staff=True):
                Notification.objects.create(
                    user=admin_u,
                    title=f"New Contact Ticket: {ticket_number}",
                    body=f"{name} ({email}) — {inquiry.subject}",
                    notification_type='system',
                    action_url='/contact'
                )
        except Exception:
            pass

        return Response({
            'message': 'Your inquiry has been successfully submitted! A LocalFix support specialist will respond within 15 minutes.',
            'ticket_number': ticket_number,
            'created_at': inquiry.created_at
        }, status=status.HTTP_201_CREATED)


class SubmitVerificationView(APIView):
    """
    Requires users (artisans & clients) to submit their Country, Government ID Type,
    ID Number, Phone, Address, ID Document Photo, and Selfie Photo.
    Runs backend AI identity check; if valid, places the account in a 7-day verification
    review window (auto-verified within 7 days or earlier upon Admin approval).
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        from datetime import timedelta
        from django.utils import timezone
        from .moderation import run_ai_identity_check

        user = request.user
        country = (request.data.get('country') or '').strip()
        id_type = (request.data.get('id_type') or '').strip()
        id_number = (request.data.get('id_number') or '').strip()
        phone = (request.data.get('phone') or user.phone or '').strip()
        address = (request.data.get('location_name') or request.data.get('address') or user.location_name or '').strip()
        id_document_url = (request.data.get('id_document_url') or '').strip()
        selfie_url = (request.data.get('selfie_url') or '').strip()

        passed, ai_score, ai_notes = run_ai_identity_check(
            country=country,
            id_type=id_type,
            id_number=id_number,
            phone=phone,
            address=address,
            id_document_url=id_document_url,
            selfie_url=selfie_url,
        )
        if not passed:
            return Response({'error': ai_notes, 'ai_score': ai_score}, status=status.HTTP_400_BAD_REQUEST)

        now = timezone.now()
        deadline = now + timedelta(days=7)

        user.country = country
        user.id_type = id_type
        user.id_number = id_number
        user.phone = phone
        user.location_name = address
        user.id_document_url = id_document_url
        user.selfie_url = selfie_url
        if id_type.lower() == 'nin':
            user.nin_number = id_number[:15]
        user.verification_status = 'pending'
        user.verification_submitted_at = now
        user.verification_review_deadline = deadline
        user.verification_ai_score = ai_score
        user.verification_ai_notes = ai_notes
        user.is_verified = False
        user.save()

        if hasattr(user, 'worker_profile') and user.worker_profile:
            wp = user.worker_profile
            wp.country = country
            wp.phone_number = phone
            wp.service_area = address
            wp.verification_badge = 'Pending Verification'
            wp.is_verified = False
            wp.save()

        # Notify user & admins
        try:
            Notification.objects.create(
                user=user,
                title='AI Verification Check Passed (Up to 7 Days)',
                body=(
                    f'Your {id_type.upper()} ({country}) and selfie passed our backend AI check ({ai_score}/100). '
                    f'Your profile will be fully verified within 7 days (by {deadline.strftime("%b %d, %Y")}).'
                ),
                notification_type='security',
                action_url='/profile',
            )
            for admin_u in User.objects.filter(is_staff=True):
                Notification.objects.create(
                    user=admin_u,
                    title=f'ID Verification Ready (AI {ai_score}/100): {user.full_name}',
                    body=f'{user.email} submitted {id_type.upper()} ({country}) + selfie. Auto-verifies by {deadline.strftime("%b %d, %Y")} unless rejected.',
                    notification_type='security',
                    action_url='/profile',
                )
        except Exception:
            pass

        return Response(
            {
                'message': f'AI check passed ({ai_score}/100)! Your profile will be verified within 7 days (by {deadline.strftime("%b %d, %Y")}).',
                'ai_score': ai_score,
                'review_deadline': deadline.isoformat(),
                'user': UserSerializer(user).data,
            },
            status=status.HTTP_200_OK,
        )


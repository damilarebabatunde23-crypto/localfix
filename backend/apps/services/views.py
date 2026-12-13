from rest_framework import generics, permissions
from django.db.models import Q
from .models import ServiceCategory, WorkerProfile
from .serializers import ServiceCategorySerializer, WorkerProfileSerializer

class ServiceCategoryListView(generics.ListAPIView):
    queryset = ServiceCategory.objects.all()
    serializer_class = ServiceCategorySerializer
    permission_classes = [permissions.AllowAny]
    pagination_class = None

def ensure_missing_worker_profiles():
    """Auto-heal any registered worker user (or user with a saved profession) who is missing a WorkerProfile row."""
    from django.contrib.auth import get_user_model
    User = get_user_model()
    missing_workers = User.objects.filter(
        Q(role='worker') | (~Q(profession='') & Q(profession__isnull=False)),
        worker_profile__isnull=True,
    )
    for u in missing_workers:
        try:
            if u.role == 'customer' and (getattr(u, 'profession', '') or '').strip():
                u.role = 'worker'
                u.save(update_fields=['role'])
            WorkerProfile.objects.get_or_create(
                user=u,
                defaults={
                    'profession': (getattr(u, 'profession', '') or '').strip() or 'Independent Artisan',
                    'category': None,
                    'bio': u.bio or f"Skilled artisan serving {u.location_name or 'your area'}.",
                    'years_experience': 3,
                    'service_area': u.location_name or 'Global',
                    'service_radius_km': 20,
                    'latitude': u.latitude if u.latitude is not None else 6.6018,
                    'longitude': u.longitude if u.longitude is not None else 3.3515,
                    'callout_rate': 10000.00,
                    'phone_number': u.phone or '',
                    'whatsapp_number': u.phone or '',
                    'is_verified': bool(u.is_verified),
                    'verification_badge': 'Verified Pro' if u.is_verified else 'Unverified',
                    'is_online': True,
                    'is_available': True,
                },
            )
        except Exception as exc:
            print(f"Auto-heal WorkerProfile warning for {u.email}: {exc}")


class WorkerProfileListView(generics.ListAPIView):
    serializer_class = WorkerProfileSerializer
    permission_classes = [permissions.AllowAny]
    pagination_class = None

    def get_queryset(self):
        ensure_missing_worker_profiles()
        queryset = WorkerProfile.objects.select_related('user', 'category').prefetch_related('portfolio_items', 'reviews').all()
        
        category_slug = self.request.query_params.get('category')
        if category_slug:
            queryset = queryset.filter(
                Q(profession__icontains=category_slug) |
                Q(category__slug__iexact=category_slug) |
                Q(category__name__icontains=category_slug)
            )

        profession_query = self.request.query_params.get('profession')
        if profession_query:
            queryset = queryset.filter(profession__icontains=profession_query)
            
        search_query = self.request.query_params.get('search')
        if search_query:
            queryset = queryset.filter(
                Q(user__first_name__icontains=search_query) |
                Q(user__last_name__icontains=search_query) |
                Q(profession__icontains=search_query) |
                Q(service_area__icontains=search_query) |
                Q(bio__icontains=search_query)
            )
            
        verified_only = self.request.query_params.get('verified')
        if verified_only and verified_only.lower() in ('true', '1'):
            queryset = queryset.filter(is_verified=True)

        return queryset

class WorkerProfileDetailView(generics.RetrieveAPIView):
    queryset = WorkerProfile.objects.select_related('user', 'category').prefetch_related('portfolio_items', 'reviews').all()
    serializer_class = WorkerProfileSerializer
    permission_classes = [permissions.AllowAny]
    lookup_field = 'id'


class BoostWorkerProfileView(generics.GenericAPIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        from datetime import timedelta
        from django.utils import timezone
        from rest_framework.response import Response
        from rest_framework import status as http_status

        if not hasattr(request.user, 'worker_profile') or not request.user.worker_profile:
            return Response(
                {'error': 'Only registered artisans can boost their trade listing.'},
                status=http_status.HTTP_403_FORBIDDEN,
            )

        days = int(request.data.get('days', 7) or 7)
        days = max(1, min(days, 90))
        wp = request.user.worker_profile
        wp.is_sponsored = True
        wp.sponsored_until = timezone.now() + timedelta(days=days)
        wp.save(update_fields=['is_sponsored', 'sponsored_until'])

        return Response(
            {
                'message': f'Your trade profile is now Sponsored and pinned at the top for {days} days!',
                'is_sponsored': True,
                'sponsored_until': wp.sponsored_until.isoformat(),
            },
            status=http_status.HTTP_200_OK,
        )

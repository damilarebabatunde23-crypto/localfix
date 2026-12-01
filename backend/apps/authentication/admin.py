from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from .models import User, Notification, ContactInquiry

@admin.register(User)
class CustomUserAdmin(UserAdmin):
    model = User
    list_display = ('email', 'first_name', 'last_name', 'role', 'country', 'id_type', 'verification_status', 'is_verified', 'is_staff')
    list_filter = ('role', 'verification_status', 'is_verified', 'country', 'is_staff', 'is_active')
    search_fields = ('email', 'first_name', 'last_name', 'phone', 'country', 'id_number', 'location_name')
    ordering = ('-created_at',)
    actions = ['approve_verification', 'reject_verification']
    
    fieldsets = (
        (None, {'fields': ('email', 'password')}),
        ('Personal Info', {'fields': ('first_name', 'last_name', 'phone', 'avatar', 'avatar_url', 'bio', 'country', 'location_name', 'tier')}),
        ('Verification & Country ID', {'fields': ('role', 'verification_status', 'is_verified', 'nin_verified', 'id_type', 'id_number', 'nin_number', 'id_document_url', 'selfie_url')}),
        ('Moderation', {'fields': ('posting_blocked_until', 'posting_block_reason')}),
        ('Permissions', {'fields': ('is_active', 'is_staff', 'is_superuser', 'groups', 'user_permissions')}),
        ('Important dates', {'fields': ('last_login', 'date_joined')}),
    )

    @admin.action(description='Approve & Verify selected users (Country ID verified)')
    def approve_verification(self, request, queryset):
        for u in queryset:
            u.is_verified = True
            u.nin_verified = True
            u.verification_status = 'verified'
            u.tier = 'Vetted Pro Artisan' if u.role == 'worker' else 'Verified Resident'
            u.save(update_fields=['is_verified', 'nin_verified', 'verification_status', 'tier'])
            if hasattr(u, 'worker_profile') and u.worker_profile:
                wp = u.worker_profile
                wp.is_verified = True
                wp.verification_badge = 'Verified Pro'
                wp.save(update_fields=['is_verified', 'verification_badge'])
            Notification.objects.create(
                user=u,
                title='Account Verified!',
                body='Your Country ID and verification documents have been approved. Your Verified badge is now active.',
                notification_type='security',
                action_url='/profile',
            )

    @admin.action(description='Reject verification for selected users')
    def reject_verification(self, request, queryset):
        for u in queryset:
            u.is_verified = False
            u.verification_status = 'rejected'
            u.save(update_fields=['is_verified', 'verification_status'])
            Notification.objects.create(
                user=u,
                title='Verification Needs Attention',
                body='Your submitted ID could not be verified. Please re-upload a clear government ID in your Profile.',
                notification_type='security',
                action_url='/profile',
            )

@admin.register(Notification)
class NotificationAdmin(admin.ModelAdmin):
    list_display = ('title', 'user', 'notification_type', 'is_read', 'created_at')
    list_filter = ('notification_type', 'is_read', 'created_at')
    search_fields = ('title', 'body', 'user__email', 'user__first_name', 'user__last_name')

@admin.register(ContactInquiry)
class ContactInquiryAdmin(admin.ModelAdmin):
    list_display = ('ticket_number', 'name', 'email', 'department', 'subject', 'status', 'created_at')
    list_filter = ('department', 'status', 'created_at')
    search_fields = ('ticket_number', 'name', 'email', 'subject', 'message')
    readonly_fields = ('ticket_number', 'created_at')

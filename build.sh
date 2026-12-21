#!/usr/bin/env bash
# Exit immediately if a command exits with a non-zero status
set -o errexit

echo "🚀 [1/3] Building React Frontend with Vite..."
cd frontend
npm install
npm run build
cd ..

echo "📦 [2/3] Installing Python Backend dependencies..."
cd backend
pip install -r requirements.txt

echo "🗄️ [3/3] Running database migrations and collecting static files..."
if [ -n "${DATABASE_URL:-}" ]; then
  echo "✅ Persistent PostgreSQL DATABASE_URL detected — all user data is preserved across deploys."
else
  echo "⚠️  WARNING: DATABASE_URL is NOT set! Falling back to local SQLite (ephemeral on Render unless a persistent disk or PostgreSQL DATABASE_URL is attached)."
fi
if [ -n "${CLOUDINARY_URL:-}" ] || [ -n "${CLOUDINARY_CLOUD_NAME:-}" ]; then
  echo "✅ Cloudinary media storage detected — all uploaded photos and videos are stored permanently."
else
  echo "ℹ️  CLOUDINARY_URL is not set — uploads will use local media storage (add CLOUDINARY_URL in Render Environment for permanent photos/videos)."
fi
python manage.py migrate --noinput
python manage.py collectstatic --noinput --clear

echo "🔑 Configuring admin superuser credentials..."
python manage.py shell <<EOF
import os
from django.contrib.auth import get_user_model
User = get_user_model()
admin_pwd = os.environ.get('ADMIN_PASSWORD', 'LocalFix@2026')

try:
    from apps.services.models import WorkerProfile
    primary_admin = User.objects.filter(email='localfixservice493@gmail.com').first()
    company_logo = 'https://localfixglobal.com/logo.png'
    company_bio = 'Official LocalFix Global company account — platform announcements, verified artisan spotlights, repair tips, and 24/7 support.'
    if not primary_admin:
        primary_admin = User.objects.create_user(
            email='localfixservice493@gmail.com',
            password=admin_pwd,
            first_name='LocalFix',
            last_name='Official',
            role='admin',
            tier='Official Company Account',
            profession='',
            bio=company_bio,
            avatar_url=company_logo,
            location_name='Worldwide',
            is_staff=True,
            is_superuser=True,
            is_verified=True,
            is_email_verified=True,
            nin_verified=True,
            verification_status='verified',
        )
    else:
        primary_admin.first_name = 'LocalFix'
        primary_admin.last_name = 'Official'
        primary_admin.role = 'admin'
        primary_admin.tier = 'Official Company Account'
        primary_admin.profession = ''
        if not primary_admin.bio:
            primary_admin.bio = company_bio
        primary_admin.avatar_url = company_logo
        primary_admin.location_name = 'Worldwide'
        primary_admin.set_password(admin_pwd)
        primary_admin.is_staff = True
        primary_admin.is_superuser = True
        primary_admin.is_active = True
        primary_admin.is_verified = True
        primary_admin.is_email_verified = True
        primary_admin.nin_verified = True
        primary_admin.verification_status = 'verified'
        primary_admin.save()
    # Keep the official company account as a verified brand account (not a regular plumber/artisan card)
    WorkerProfile.objects.filter(user=primary_admin).delete()
    print("⚡ Official Verified Company Account localfixservice493@gmail.com (LocalFix Official ✓) is active.")
except Exception as e:
    print(f"Primary admin setup notice: {e}")

try:
    admin_user = User.objects.filter(email='admin@localfix.ng').first()
    if not admin_user:
        admin_user = User.objects.create_user(
            email='admin@localfix.ng',
            password='admin123',
            first_name='Super',
            last_name='Admin',
            role='admin',
            is_staff=True,
            is_superuser=True,
            is_verified=True,
            is_email_verified=True
        )
    else:
        admin_user.set_password('admin123')
        admin_user.is_staff = True
        admin_user.is_superuser = True
        admin_user.is_active = True
        admin_user.save()
    print("⚡ Backup superuser admin@localfix.ng is active.")
except Exception as e:
    print(f"Admin setup notice: {e}")

try:
    user = User.objects.filter(email='damilarebabatunde23@gmail.com').first()
    if user:
        user.is_staff = True
        user.is_superuser = True
        user.save()
        print("⚡ Superuser granted to damilarebabatunde23@gmail.com")
except Exception as e:
    print(f"User promotion notice: {e}")
EOF

echo "✅ All-in-one build completed successfully!"

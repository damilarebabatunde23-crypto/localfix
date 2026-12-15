import os
from pathlib import Path
from datetime import timedelta
import dotenv

# Build paths inside the project like this: BASE_DIR / 'subdir'.
BASE_DIR = Path(__file__).resolve().parent.parent

# Load environment variables from .env file if present
dotenv.load_dotenv(BASE_DIR / '.env')

SECRET_KEY = os.getenv('SECRET_KEY', 'django-insecure-localfix-hyperlocal-escrow-secret-key-2026')

DEBUG = os.getenv('DEBUG', 'True').lower() in ('true', '1', 't')

ALLOWED_HOSTS = ['*']
CSRF_TRUSTED_ORIGINS = [
    'https://*.onrender.com',
    'https://*.pages.dev',
    'https://localfixglobal.com',
    'https://www.localfixglobal.com',
    'https://api.localfixglobal.com',
    'https://*.localfixglobal.com',
    'https://*.azurewebsites.net',
    'https://*.azurestaticapps.net',
]

# Application definition
INSTALLED_APPS = [
    # Daphne for ASGI WebSockets support
    'daphne',
    
    # Django core
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',

    # Third-party packages
    'rest_framework',
    'rest_framework_simplejwt',
    'corsheaders',

    # LocalFix Apps
    'apps.authentication',
    'apps.services',
    'apps.bookings',
    'apps.escrow',
    'apps.disputes',
    'apps.marketplace',
    'apps.feed',
    'apps.chat',
    'apps.assistant',
]

MIDDLEWARE = [
    'corsheaders.middleware.CorsMiddleware',
    'django.middleware.security.SecurityMiddleware',
    'whitenoise.middleware.WhiteNoiseMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'localfix_backend.urls'

# Path to Frontend Build (for all-in-one unified hosting)
FRONTEND_DIST_DIR = BASE_DIR.parent / 'frontend' / 'dist'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [BASE_DIR / 'templates', FRONTEND_DIST_DIR] if FRONTEND_DIST_DIR.exists() else [BASE_DIR / 'templates'],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'localfix_backend.wsgi.application'
ASGI_APPLICATION = 'localfix_backend.asgi.application'

# Database
# Production: set DATABASE_URL (Postgres, e.g. Render Postgres or Neon) so users,
# profiles, chats, bookings, and posts survive every redeploy.
# Optionally set SQLITE_PATH (e.g. /var/data/db.sqlite3 on a persistent disk).
SQLITE_DB_PATH = Path(os.environ.get('SQLITE_PATH', str(BASE_DIR / 'db.sqlite3')))
SQLITE_DB_PATH.parent.mkdir(parents=True, exist_ok=True)

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.sqlite3',
        'NAME': SQLITE_DB_PATH,
    }
}

if os.environ.get('DATABASE_URL'):
    try:
        import dj_database_url

        DATABASES['default'] = dj_database_url.config(
            default=os.environ['DATABASE_URL'],
            conn_max_age=60,
            conn_health_checks=True,
            ssl_require=os.environ.get('DATABASE_SSL', 'True') == 'True',
        )
        DATABASES['default'].setdefault('OPTIONS', {})['connect_timeout'] = 10
    except ImportError:
        print('DATABASE_URL is set but dj-database-url is not installed; falling back to SQLite.')

# Custom User Model
AUTH_USER_MODEL = 'authentication.User'

AUTHENTICATION_BACKENDS = [
    'apps.authentication.backends.CaseInsensitiveEmailBackend',
    'django.contrib.auth.backends.ModelBackend',
]

# Password validation
AUTH_PASSWORD_VALIDATORS = [
    { 'NAME': 'django.contrib.auth.password_validation.UserAttributeSimilarityValidator' },
    { 'NAME': 'django.contrib.auth.password_validation.MinimumLengthValidator', 'OPTIONS': {'min_length': 8} },
    { 'NAME': 'django.contrib.auth.password_validation.CommonPasswordValidator' },
    { 'NAME': 'django.contrib.auth.password_validation.NumericPasswordValidator' },
]

# Internationalization
LANGUAGE_CODE = 'en-us'
TIME_ZONE = 'Africa/Lagos'
USE_I18N = True
USE_TZ = True

# Static files (CSS, JavaScript, Images)
STATIC_URL = '/static/'
STATIC_ROOT = BASE_DIR / 'staticfiles'
STATICFILES_DIRS = [
    BASE_DIR / 'static',
]
if FRONTEND_DIST_DIR.exists():
    if (FRONTEND_DIST_DIR / 'assets').exists():
        STATICFILES_DIRS.append(('assets', FRONTEND_DIST_DIR / 'assets'))

# Let WhiteNoise serve root assets (index.html, favicon, etc.) directly at root
WHITENOISE_ROOT = str(FRONTEND_DIST_DIR) if FRONTEND_DIST_DIR.exists() else None

MEDIA_URL = '/media/'
MEDIA_ROOT = Path(os.environ.get('MEDIA_ROOT', str(BASE_DIR / 'media')))
MEDIA_ROOT.mkdir(parents=True, exist_ok=True)

DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'

# Django REST Framework Settings
REST_FRAMEWORK = {
    'DEFAULT_AUTHENTICATION_CLASSES': (
        'apps.authentication.backends.SafeJWTAuthentication',
        'rest_framework.authentication.SessionAuthentication',
    ),
    'DEFAULT_PERMISSION_CLASSES': [
        'rest_framework.permissions.IsAuthenticatedOrReadOnly',
    ],
    'DEFAULT_THROTTLE_CLASSES': [
        'rest_framework.throttling.AnonRateThrottle',
        'rest_framework.throttling.UserRateThrottle',
    ],
    'DEFAULT_THROTTLE_RATES': {
        'anon': '120/minute',
        'user': '300/minute',
    },
    'DEFAULT_PAGINATION_CLASS': 'rest_framework.pagination.PageNumberPagination',
    'PAGE_SIZE': 20,
}

# SimpleJWT Settings
SIMPLE_JWT = {
    'ACCESS_TOKEN_LIFETIME': timedelta(days=1),
    'REFRESH_TOKEN_LIFETIME': timedelta(days=14),
    'ROTATE_REFRESH_TOKENS': True,
    'BLACKLIST_AFTER_ROTATION': False,
    'ALGORITHM': 'HS256',
    'SIGNING_KEY': SECRET_KEY,
    'AUTH_HEADER_TYPES': ('Bearer',),
}

# CORS Settings (strict allow-list in production; open only in local DEBUG mode)
CORS_ALLOW_ALL_ORIGINS = DEBUG
CORS_ALLOWED_ORIGINS = [
    'https://localfixglobal.com',
    'https://www.localfixglobal.com',
    'https://api.localfixglobal.com',
    'https://mobile.localfixglobal.com',
    'https://localfix-qsv2.onrender.com',
    'http://localhost:5173',
    'http://127.0.0.1:5173',
]
CORS_ALLOW_CREDENTIALS = True

# Production HTTPS & Secure Cookie Hardening
SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')
if not DEBUG:
    SESSION_COOKIE_SECURE = True
    CSRF_COOKIE_SECURE = True
    SESSION_COOKIE_HTTPONLY = True
    SECURE_CONTENT_TYPE_NOSNIFF = True
    X_FRAME_OPTIONS = 'DENY'
    SECURE_HSTS_SECONDS = 31536000
    SECURE_HSTS_INCLUDE_SUBDOMAINS = True

# LocalFix Escrow Business Rules
LOCALFIX_ESCROW_RULES = {
    'PLATFORM_FEE_PERCENTAGE': 2.5,      # 2.5% deducted upon job fulfillment before worker payout
    'CANCELLATION_FEE_PERCENTAGE': 1.0,  # 1% deducted if service unavailable / cancelled
    'CLIENT_REFUND_PERCENTAGE': 99.0,    # 99% sent back to client upon cancellation
    'CURRENCY': 'NGN',
    'SETTLEMENT_WINDOW_HOURS': 24,
}

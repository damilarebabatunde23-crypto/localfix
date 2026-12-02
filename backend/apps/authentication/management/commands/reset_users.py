from django.core.management.base import BaseCommand
from django.contrib.auth import get_user_model


class Command(BaseCommand):
    help = 'Delete all non-superuser accounts and their related data to start fresh.'

    def add_arguments(self, parser):
        parser.add_argument(
            '--include-admin',
            action='store_true',
            help='Also delete superuser accounts except admin@localfix.ng',
        )

    def handle(self, *args, **options):
        User = get_user_model()
        if options['include_admin']:
            qs = User.objects.exclude(email='admin@localfix.ng')
        else:
            qs = User.objects.filter(is_superuser=False)

        count = qs.count()
        qs.delete()
        self.stdout.write(self.style.SUCCESS(f'Deleted {count} user account(s). Database is clean and ready to start fresh.'))

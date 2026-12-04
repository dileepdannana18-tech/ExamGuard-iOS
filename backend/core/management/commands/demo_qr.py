from datetime import timedelta
from pathlib import Path
from django.contrib.auth import get_user_model
from django.core import signing
from django.core.management.base import BaseCommand, CommandError
from django.utils import timezone
from core.models import AttendanceSession
import qrcode

class Command(BaseCommand):
    help = 'Create a local demonstration QR image to scan from the laptop with one iPhone.'
    def handle(self, *args, **kwargs):
        teacher = get_user_model().objects.filter(username='teacher', is_staff=True).first()
        if not teacher:
            raise CommandError('Run seed_demo first.')
        session = AttendanceSession.objects.create(teacher=teacher, title='Demo Lab Attendance', expires_at=timezone.now()+timedelta(minutes=10))
        code = signing.dumps({'session': session.id}, salt='examguard-attendance')
        path = Path('demo-attendance.png').resolve()
        qrcode.make(code).save(path)
        self.stdout.write(f'QR valid for 60 seconds. Open and scan now: {path}')

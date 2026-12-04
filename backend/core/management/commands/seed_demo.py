from django.core.management.base import BaseCommand
from django.contrib.auth import get_user_model
from core.models import Exam, Question
class Command(BaseCommand):
    help='Create local demonstration accounts and a sample quiz. Never use demo credentials in production.'
    def handle(self,*args,**kwargs):
        User=get_user_model()
        for name,staff in [('teacher',True),('student',False)]:
            u,created=User.objects.get_or_create(username=name,defaults={'is_staff':staff,'is_superuser':staff})
            if created: u.set_password('ExamDemo123!'); u.save()
        t=User.objects.get(username='teacher')
        exam,created=Exam.objects.get_or_create(title='Computer Networks · Practice',teacher=t,defaults={'published':True,'duration_minutes':5})
        if created:
            for prompt,opts,correct in [('Which protocol resolves domain names?',['HTTP','DNS','FTP','SSH'],1),('Which transport protocol provides reliable ordered delivery?',['UDP','IP','TCP','ARP'],2),('What does HTTPS add to HTTP?',['TLS encryption','No headers','UDP only','A database'],0),('Which device forwards packets between networks?',['Keyboard','Switch only','Monitor','Router'],3)]:
                Question.objects.create(exam=exam,prompt=prompt,option_a=opts[0],option_b=opts[1],option_c=opts[2],option_d=opts[3],correct=correct)
        self.stdout.write('Demo accounts: teacher / student; password: ExamDemo123!')

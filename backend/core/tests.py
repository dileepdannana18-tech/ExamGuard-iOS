from datetime import timedelta
from django.contrib.auth import get_user_model
from django.utils import timezone
from rest_framework.test import APITestCase
from .models import Exam,Question,Attempt,Attendance
class Flows(APITestCase):
    def setUp(self):
        U=get_user_model(); self.t=U.objects.create_user('teacher',password='demo',is_staff=True); self.s=U.objects.create_user('student',password='demo'); self.other=U.objects.create_user('other')
        self.e=Exam.objects.create(title='Quiz',teacher=self.t,published=True,duration_minutes=5); self.q=Question.objects.create(exam=self.e,prompt='2+2?',option_a='4',option_b='5',option_c='6',option_d='7',correct=0)
        self.client.force_authenticate(self.s)
    def start(self): return self.client.post(f'/api/exams/{self.e.id}/start/').data
    def test_exam(self):
        a=self.start(); self.assertNotIn('correct',a['questions'][0]); self.assertEqual(self.start()['id'],a['id']); url=f'/api/attempts/{a["id"]}/'; payload={'answers':{str(self.q.id):0},'revision':1,'submit':True}; r=self.client.post(url,payload,format='json'); self.assertEqual(r.data['score'],1); self.assertEqual(self.client.post(url,payload,format='json').data['score'],1); self.client.force_authenticate(self.other); self.assertEqual(self.client.get(url).status_code,404)
    def test_deadline(self):
        a=self.start(); Attempt.objects.filter(pk=a['id']).update(deadline=timezone.now()-timedelta(seconds=1)); r=self.client.post(f'/api/attempts/{a["id"]}/',{'answers':{str(self.q.id):0},'revision':1},format='json'); self.assertTrue(r.data['submitted']); self.assertEqual(r.data['score'],0)
    def test_stale(self):
        a=self.start(); u=f'/api/attempts/{a["id"]}/'; self.client.post(u,{'answers':{str(self.q.id):1},'revision':2},format='json'); self.assertEqual(self.client.post(u,{'answers':{},'revision':1},format='json').status_code,409)
    def test_qr(self):
        self.assertEqual(self.client.post('/api/attendance/sessions/',{'title':'Lab'}).status_code,403); self.client.force_authenticate(self.t); s=self.client.post('/api/attendance/sessions/',{'title':'Lab'}).data; code=self.client.get(f'/api/attendance/sessions/{s["id"]}/code/').data['code']; self.client.force_authenticate(self.s); self.assertEqual(self.client.post('/api/attendance/mark/',{'code':code}).status_code,200); self.assertTrue(self.client.post('/api/attendance/mark/',{'code':code}).data['already_marked']); self.assertEqual(Attendance.objects.count(),1); self.assertEqual(self.client.post('/api/attendance/mark/',{'code':'fake'}).status_code,400)

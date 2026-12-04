from datetime import timedelta
from django.contrib.auth import authenticate
from django.core import signing
from django.db import transaction
from django.utils import timezone
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.authtoken.models import Token
from rest_framework.response import Response
from .models import Exam, Attempt, AttendanceSession, Attendance

def error(message,status=400): return Response({'detail':message},status=status)
def teacher(user): return user.is_staff

def finalize(a, now):
    if a.submitted_at is None:
        a.score=sum(a.answers.get(str(q.id)) == q.correct for q in a.exam.questions.all())
        a.submitted_at=now
        a.save(update_fields=['score','submitted_at'])

def state(a,now):
    return {'id':a.id,'exam_id':a.exam_id,'title':a.exam.title,'deadline':a.deadline.isoformat(),'server_now':now.isoformat(),'submitted':a.submitted_at is not None,'score':a.score,'total':a.exam.questions.count(),'answers':a.answers,'revision':a.revision,'background_events':a.background_events,'questions':[{'id':q.id,'prompt':q.prompt,'options':q.options} for q in a.exam.questions.order_by('id')]}

@api_view(['GET'])
@permission_classes([AllowAny])
def health(request): return Response({'status':'ok'})

@api_view(['POST'])
@permission_classes([AllowAny])
def login(request):
    user=authenticate(username=request.data.get('username'),password=request.data.get('password'))
    if not user: return error('Invalid credentials',401)
    token,_=Token.objects.get_or_create(user=user)
    return Response({'token':token.key,'username':user.username,'role':'teacher' if teacher(user) else 'student'})

@api_view(['GET'])
def exams(request):
    if teacher(request.user):
        return Response([{'id':e.id,'title':e.title,'duration_minutes':e.duration_minutes,'published':e.published} for e in Exam.objects.filter(teacher=request.user)])
    return Response([{'id':e.id,'title':e.title,'duration_minutes':e.duration_minutes,'attempt_id':Attempt.objects.filter(exam=e,student=request.user).values_list('id',flat=True).first()} for e in Exam.objects.filter(published=True)])

@api_view(['POST'])
@transaction.atomic
def start(request,pk):
    if teacher(request.user): return error('Students only',403)
    exam=Exam.objects.filter(pk=pk,published=True).first()
    if not exam: return error('Exam unavailable',404)
    if not exam.questions.exists(): return error('Exam has no questions')
    now=timezone.now()
    a,_=Attempt.objects.get_or_create(exam=exam,student=request.user,defaults={'deadline':now+timedelta(minutes=exam.duration_minutes)})
    if now>=a.deadline: finalize(a,now)
    return Response(state(a,now))

@api_view(['GET','POST'])
@transaction.atomic
def attempt(request,pk):
    a=Attempt.objects.select_for_update().filter(pk=pk,student=request.user).select_related('exam').first()
    if not a: return error('Attempt not found',404)
    now=timezone.now()
    if now>=a.deadline: finalize(a,now)
    if request.method=='GET' or a.submitted_at: return Response(state(a,now))
    answers=request.data.get('answers'); revision=request.data.get('revision'); events=request.data.get('background_events',0)
    allowed={str(q) for q in a.exam.questions.values_list('id',flat=True)}
    if not isinstance(answers,dict) or any(k not in allowed or type(v) is not int or v not in range(4) for k,v in answers.items()): return error('Invalid answers')
    if type(revision) is not int or not 0<=revision<=2147483647 or type(events) is not int or not 0<=events<=2147483647: return error('Invalid revision or event count')
    if type(request.data.get('submit',False)) is not bool: return error('Invalid submit flag')
    if revision<a.revision or (revision==a.revision and answers!=a.answers): return Response({'detail':'Stale revision','attempt':state(a,now)},status=409)
    a.answers=answers; a.revision=revision; a.background_events=max(a.background_events,events)
    a.save(update_fields=['answers','revision','background_events'])
    if request.data.get('submit',False): finalize(a,now)
    return Response(state(a,now))

@api_view(['POST'])
def new_session(request):
    if not teacher(request.user): return error('Teachers only',403)
    title=request.data.get('title','')
    if not isinstance(title,str) or not title.strip() or len(title)>120: return error('Enter a title of up to 120 characters')
    s=AttendanceSession.objects.create(teacher=request.user,title=title.strip(),expires_at=timezone.now()+timedelta(minutes=10))
    return Response({'id':s.id,'title':s.title,'expires_at':s.expires_at.isoformat()},status=201)

@api_view(['GET'])
def session_code(request,pk):
    s=AttendanceSession.objects.filter(pk=pk,teacher=request.user).first()
    if not teacher(request.user) or not s: return error('Session not found',404)
    if timezone.now()>=s.expires_at: return error('Session expired',410)
    code=signing.dumps({'session':s.id},salt='examguard-attendance')
    return Response({'code':code,'valid_seconds':60,'count':Attendance.objects.filter(session=s).count()})

@api_view(['POST'])
def mark(request):
    if teacher(request.user): return error('Students only',403)
    code=request.data.get('code')
    if not isinstance(code,str) or len(code)>1024: return error('Invalid QR code')
    try: data=signing.loads(code,salt='examguard-attendance',max_age=60)
    except signing.BadSignature: return error('Invalid or expired QR code')
    s=AttendanceSession.objects.filter(pk=data['session'],expires_at__gt=timezone.now()).first()
    if not s: return error('Session expired',410)
    a,created=Attendance.objects.get_or_create(session=s,student=request.user)
    return Response({'title':s.title,'marked_at':a.marked_at.isoformat(),'already_marked':not created})

@api_view(['GET'])
def history(request):
    return Response([{'title':a.session.title,'marked_at':a.marked_at.isoformat()} for a in Attendance.objects.filter(student=request.user).select_related('session').order_by('-marked_at')])

from django.conf import settings
from django.db import models
from django.core.validators import MinValueValidator, MaxValueValidator

class Exam(models.Model):
    title=models.CharField(max_length=160)
    teacher=models.ForeignKey(settings.AUTH_USER_MODEL,on_delete=models.CASCADE)
    duration_minutes=models.PositiveIntegerField(default=10,validators=[MinValueValidator(1),MaxValueValidator(180)])
    published=models.BooleanField(default=False)
    def __str__(self): return self.title

class Question(models.Model):
    exam=models.ForeignKey(Exam,on_delete=models.CASCADE,related_name='questions')
    prompt=models.TextField()
    option_a=models.CharField(max_length=250)
    option_b=models.CharField(max_length=250)
    option_c=models.CharField(max_length=250)
    option_d=models.CharField(max_length=250)
    correct=models.PositiveSmallIntegerField(choices=[(i,chr(65+i)) for i in range(4)])
    @property
    def options(self): return [self.option_a,self.option_b,self.option_c,self.option_d]

class Attempt(models.Model):
    exam=models.ForeignKey(Exam,on_delete=models.CASCADE)
    student=models.ForeignKey(settings.AUTH_USER_MODEL,on_delete=models.CASCADE)
    deadline=models.DateTimeField()
    submitted_at=models.DateTimeField(null=True,blank=True)
    answers=models.JSONField(default=dict,blank=True)
    score=models.PositiveIntegerField(null=True,blank=True)
    revision=models.PositiveIntegerField(default=0)
    background_events=models.PositiveIntegerField(default=0)
    class Meta:
        constraints=[models.UniqueConstraint(fields=['exam','student'],name='one_attempt')]

class AttendanceSession(models.Model):
    teacher=models.ForeignKey(settings.AUTH_USER_MODEL,on_delete=models.CASCADE)
    title=models.CharField(max_length=120)
    expires_at=models.DateTimeField()
    def __str__(self): return self.title

class Attendance(models.Model):
    session=models.ForeignKey(AttendanceSession,on_delete=models.CASCADE)
    student=models.ForeignKey(settings.AUTH_USER_MODEL,on_delete=models.CASCADE)
    marked_at=models.DateTimeField(auto_now_add=True)
    class Meta:
        constraints=[models.UniqueConstraint(fields=['session','student'],name='one_attendance')]

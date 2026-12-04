from django.contrib import admin
from .models import Exam, Question, Attempt, AttendanceSession, Attendance
class QuestionInline(admin.TabularInline):
    model=Question
    extra=1
@admin.register(Exam)
class ExamAdmin(admin.ModelAdmin):
    inlines=[QuestionInline]
    list_display=['title','teacher','published','duration_minutes']
admin.site.register([Attempt,AttendanceSession,Attendance])

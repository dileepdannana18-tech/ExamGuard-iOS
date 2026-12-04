from django.urls import path
from . import views
urlpatterns=[path('health/',views.health),path('login/',views.login),path('exams/',views.exams),path('exams/<int:pk>/start/',views.start),path('attempts/<int:pk>/',views.attempt),path('attendance/sessions/',views.new_session),path('attendance/sessions/<int:pk>/code/',views.session_code),path('attendance/mark/',views.mark),path('attendance/history/',views.history)]

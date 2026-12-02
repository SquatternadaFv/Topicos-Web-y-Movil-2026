from django.urls import path
from . import views
urlpatterns = [
    path('salud/', views.salud),
    path('catalogo/', views.catalogo),
    path('catalogo/<slug:codigo>/', views.detalle),
    path('recomendaciones/', views.recomendar),
    path('ordenes/', views.ordenes),
    path('ordenes/<uuid:folio>/', views.consultar),
    path('ordenes/<uuid:folio>/pago/', views.pagar),
    path('asistente/', views.asistente),
    path('cuenta/', views.cuenta),
    path('cuenta/registro/', views.registro),
    path('cuenta/entrar/', views.entrar),
    path('cuenta/salir/', views.salir),
    path('cuenta/google/', views.google_estado),
    path('cuenta/google/iniciar/', views.google_iniciar),
    path('cuenta/google/retorno/', views.google_retorno),
    path('cuenta/google/completar/', views.google_completar),
]

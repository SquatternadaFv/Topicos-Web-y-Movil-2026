import uuid
from django.conf import settings
from django.db import models
from django.db.models import Q

class Paquete(models.Model):
    codigo = models.SlugField(unique=True)
    nombre = models.CharField(max_length=100)
    descripcion = models.TextField()
    precio = models.DecimalField(max_digits=9, decimal_places=2)
    tratamientos = models.JSONField(default=list)
    fotocromatico = models.BooleanField(default=False)
    ficha_optica = models.JSONField(default=dict, blank=True)
    disponible = models.BooleanField(default=True)
    activo = models.BooleanField(default=True)

    class Meta:
        ordering = ['precio', 'codigo']
        constraints = [models.CheckConstraint(condition=Q(precio__gt=0), name='precio_positivo')]

    def __str__(self):
        return self.nombre

class Orden(models.Model):
    folio = models.UUIDField(default=uuid.uuid4, unique=True, editable=False)
    clave_idempotencia = models.UUIDField(unique=True)
    # Las órdenes anteriores a la 2.0.0 no tienen cuenta asociada.
    usuario = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.PROTECT, related_name='ordenes')
    paquete = models.ForeignKey(Paquete, on_delete=models.PROTECT)
    entradas = models.JSONField()
    resultado = models.JSONField()
    precio_confirmado = models.DecimalField(max_digits=9, decimal_places=2)
    creada = models.DateTimeField(auto_now_add=True)
    estado = models.CharField(max_length=30, default='registrada')

    class Meta:
        ordering = ['-creada']

class Pago(models.Model):
    """Intento de cobro simulado. Nunca guarda el número completo, la vigencia ni el CVV."""
    orden = models.ForeignKey(Orden, on_delete=models.PROTECT, related_name='pagos')
    clave_idempotencia = models.UUIDField(unique=True)
    monto = models.DecimalField(max_digits=9, decimal_places=2)
    estado = models.CharField(max_length=12, choices=[('aprobado', 'Aprobado'), ('rechazado', 'Rechazado')])
    marca = models.CharField(max_length=20)
    ultimos4 = models.CharField(max_length=4)
    autorizacion = models.CharField(max_length=20, blank=True)
    motivo = models.CharField(max_length=120, blank=True)
    creado = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-creado']
        constraints = [models.UniqueConstraint(fields=['orden'], condition=Q(estado='aprobado'), name='un_pago_aprobado_por_orden')]

class SesionApp(models.Model):
    """Sesión de web, móvil o escritorio. Se guarda la huella del token, no el token."""
    usuario = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='sesiones_app')
    huella = models.CharField(max_length=64, unique=True)
    creada = models.DateTimeField(auto_now_add=True)
    vence = models.DateTimeField()

class CuentaGoogle(models.Model):
    usuario = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='cuenta_google')
    sub = models.CharField(max_length=255, unique=True)

class IntentoGoogle(models.Model):
    """Acceso con Google en curso: la app lo abre, el navegador lo aprueba y la app lo completa."""
    huella_ticket = models.CharField(max_length=64, unique=True)
    state = models.CharField(max_length=64, unique=True)
    nonce = models.CharField(max_length=64)
    verificador = models.CharField(max_length=128)
    usuario = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, on_delete=models.CASCADE)
    huella_codigo = models.CharField(max_length=64, blank=True)
    intentos = models.PositiveSmallIntegerField(default=0)
    creado = models.DateTimeField(auto_now_add=True)

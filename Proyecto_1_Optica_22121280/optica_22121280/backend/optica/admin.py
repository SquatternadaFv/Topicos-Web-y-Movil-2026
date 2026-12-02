from django.contrib import admin
from .models import Paquete, Orden, Pago
@admin.register(Paquete)
class PaqueteAdmin(admin.ModelAdmin):
    list_display = ['codigo', 'nombre', 'precio', 'disponible', 'activo']
    list_filter = ['disponible', 'activo', 'fotocromatico']
    search_fields = ['codigo', 'nombre']
@admin.register(Orden)
class OrdenAdmin(admin.ModelAdmin):
    list_display = ['folio', 'usuario', 'paquete', 'precio_confirmado', 'estado', 'creada']
    readonly_fields = ['folio', 'clave_idempotencia', 'usuario', 'paquete', 'entradas', 'resultado', 'precio_confirmado', 'creada']
    def has_add_permission(self, request):
        return False
@admin.register(Pago)
class PagoAdmin(admin.ModelAdmin):
    list_display = ['orden', 'estado', 'monto', 'marca', 'ultimos4', 'autorizacion', 'creado']
    list_filter = ['estado', 'marca']
    def has_add_permission(self, request):
        return False
    def has_change_permission(self, request, obj=None):
        return False
    def has_delete_permission(self, request, obj=None):
        return False

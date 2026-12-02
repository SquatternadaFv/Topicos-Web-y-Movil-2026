"""Borde de persistencia del catálogo y de los pedidos."""
from .models import Paquete, Orden
from django.db.models import Q

class CatalogoRepository:
    def listar(self, busqueda=''):
        qs = Paquete.objects.filter(activo=True)
        if busqueda:
            qs = qs.filter(Q(nombre__icontains=busqueda) | Q(codigo__icontains=busqueda) |
                           Q(descripcion__icontains=busqueda) | Q(ficha_optica__tipo__icontains=busqueda))
        return list(qs)

    def obtener(self, codigo):
        return Paquete.objects.filter(codigo=codigo, activo=True).first()

class OrdenRepository:
    def por_clave(self, clave):
        return Orden.objects.select_related('paquete').filter(clave_idempotencia=clave).first()

    def por_folio(self, folio):
        return Orden.objects.select_related('paquete').filter(folio=folio).first()

    def de_usuario(self, usuario):
        return list(Orden.objects.select_related('paquete').filter(usuario=usuario)[:50])

    def crear(self, **datos):
        return Orden.objects.create(**datos)

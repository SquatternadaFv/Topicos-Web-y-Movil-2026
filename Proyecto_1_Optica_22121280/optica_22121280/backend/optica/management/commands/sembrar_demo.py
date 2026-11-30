from dataclasses import asdict

from django.core.management.base import BaseCommand

from optica.catalogo_demo import CATALOGO
from optica.models import Paquete


class Command(BaseCommand):
    help = 'Completa el catálogo académico y conserva los precios, el stock y las órdenes existentes.'

    def handle(self, *args, **options):
        for codigo, paquete in CATALOGO.items():
            ficha = asdict(paquete.ficha)
            registro, creado = Paquete.objects.get_or_create(codigo=codigo, defaults={
                'nombre': paquete.nombre,
                'descripcion': paquete.descripcion,
                'precio': paquete.precio,
                'tratamientos': list(paquete.tratamientos),
                'fotocromatico': paquete.fotocromatico,
                'ficha_optica': ficha,
            })
            if not creado and not registro.ficha_optica:
                Paquete.objects.filter(pk=registro.pk, ficha_optica={}).update(ficha_optica=ficha)
        self.stdout.write(self.style.SUCCESS(f'Catálogo demo listo: {len(CATALOGO)} fichas definidas.'))

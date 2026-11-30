"""Políticas comerciales explícitas, independientes del modelo estadístico."""
from decimal import Decimal
from typing import Protocol
from .catalogo_demo import Especificacion
from .receta import OJOS

class Regla(Protocol):
    def evaluar(self, paquete, entradas: dict) -> str | None: ...

class ReglaPresupuesto:
    def evaluar(self, paquete, entradas):
        if paquete.precio > Decimal(str(entradas['presupuesto'])):
            return f'Precio ${paquete.precio} superior al presupuesto ${entradas["presupuesto"]:.2f}.'
        return None

class ReglaDisponibilidad:
    def evaluar(self, paquete, entradas):
        return None if paquete.disponible else 'Paquete temporalmente no disponible.'

class ReglaPreferencia:
    def evaluar(self, paquete, entradas):
        if entradas['prefiere_fotocromatico'] and not paquete.fotocromatico:
            return 'No satisface la preferencia explícita de fotocromático.'
        return None

class ReglaReceta:
    def evaluar(self, paquete, entradas):
        receta, ficha = entradas.get('receta'), paquete.ficha_optica
        if not isinstance(ficha, dict):
            return 'El paquete tiene una ficha óptica inválida.' if receta else None
        if not receta:
            return 'Requiere una receta en ambos ojos.' if ficha.get('solo_con_receta') else None
        if not ficha:
            return 'El paquete carece de rangos ópticos registrados.'
        try:
            especificacion = Especificacion(**ficha)
            fuera = [ojo.upper() for ojo in OJOS if not especificacion.admite(receta[ojo])]
        except (TypeError, ValueError):
            return 'El paquete tiene una ficha óptica inválida.'
        return 'Fuera del rango de fabricación simulado para ' + ' y '.join(fuera) + '.' if fuera else None


REGLAS: tuple[Regla, ...] = (ReglaPresupuesto(), ReglaDisponibilidad(), ReglaPreferencia(), ReglaReceta())

def motivos_descarte(paquete, entradas, reglas=REGLAS):
    return [motivo for regla in reglas if (motivo := regla.evaluar(paquete, entradas))]

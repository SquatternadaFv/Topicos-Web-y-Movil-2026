"""Paquetes y rangos de fabricación simulados, sin especificaciones de proveedor."""
from dataclasses import dataclass


@dataclass(frozen=True)
class Especificacion:
    tipo: str
    material: str
    indice: str
    potencia_min: float
    potencia_max: float
    cilindro_max: float
    adicion_min: float = 0
    adicion_max: float = 0
    solo_con_receta: bool = False

    def admite(self, ojo):
        esfera, cilindro = ojo['esfera'], ojo['cilindro']
        return (
            self.potencia_min <= esfera + cilindro <= esfera <= self.potencia_max
            and abs(cilindro) <= self.cilindro_max
            and self.adicion_min <= ojo['adicion'] <= self.adicion_max
        )


BASE = Especificacion('Monofocal', 'Resina orgánica', '1.50', -4, 3, 2)
LIGERO = Especificacion('Monofocal', 'Policarbonato', '1.59', -6, 4, 3, solo_con_receta=True)
DELGADO = Especificacion('Monofocal', 'Resina de alto índice', '1.67', -12, 8, 5, solo_con_receta=True)
ALTO = Especificacion('Monofocal', 'Resina de alto índice', '1.74', -18, 10, 6, solo_con_receta=True)
PROGRESIVO = Especificacion('Progresivo', 'Resina orgánica', '1.60', -7, 5, 4, .75, 3.5, True)
PROGRESIVO_ALTO = Especificacion('Progresivo', 'Resina de alto índice', '1.67', -12, 8, 5, .75, 3.5, True)


@dataclass(frozen=True)
class PaqueteDemo:
    nombre: str
    descripcion: str
    precio: str
    tratamientos: tuple
    fotocromatico: bool
    ficha: Especificacion


CATALOGO = {
    'esencial': PaqueteDemo('Esencial', 'Una opción accesible para el uso cotidiano.', '650.00',
                           ('Lente monofocal base', 'Capa endurecida'), False, BASE),
    'antirreflejante': PaqueteDemo('Claridad', 'Tratamiento antirreflejante para uso en interiores.', '1100.00',
                                 ('Lente monofocal base', 'Antirreflejante', 'Capa endurecida'), False, BASE),
    'fotocromatico': PaqueteDemo('Transición', 'Tratamiento fotocromático para alternar entre interiores y exteriores.', '1800.00',
                               ('Lente monofocal base', 'Fotocromático', 'Capa endurecida'), True, BASE),
    'premium': PaqueteDemo('Integral', 'Combina antirreflejante y fotocromático.', '2400.00',
                          ('Lente monofocal base', 'Antirreflejante', 'Fotocromático', 'Capa endurecida'), True, BASE),
    'policarbonato': PaqueteDemo('Ligereza 1.59', 'Monofocal de policarbonato para cotizar con receta.', '1550.00',
                                ('Capa endurecida', 'Antirreflejante'), False, LIGERO),
    'alto-indice-167': PaqueteDemo('Alto Índice 1.67', 'Monofocal para graduaciones fuera del rango de la familia base.', '2700.00',
                                  ('Antirreflejante', 'Capa endurecida'), False, DELGADO),
    'alto-indice-foto': PaqueteDemo('Alto Índice Fotocromático', 'Monofocal de alto índice con cambio de tono.', '3450.00',
                                   ('Antirreflejante', 'Fotocromático'), True, DELGADO),
    'alto-indice-174': PaqueteDemo('Alto Índice 1.74', 'Monofocal con el rango de potencia más amplio del catálogo demo.', '4200.00',
                                  ('Antirreflejante', 'Capa endurecida'), False, ALTO),
    'progresivo': PaqueteDemo('Progresivo 1.60', 'Diseño progresivo para recetas con adición de cerca en ambos ojos.', '3200.00',
                             ('Antirreflejante', 'Capa endurecida'), False, PROGRESIVO),
    'progresivo-foto': PaqueteDemo('Progresivo Fotocromático', 'Diseño progresivo de alto índice con cambio de tono.', '4800.00',
                                  ('Antirreflejante', 'Fotocromático'), True, PROGRESIVO_ALTO),
}

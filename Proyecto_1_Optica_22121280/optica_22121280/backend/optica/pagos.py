"""Pasarela de pagos SIMULADA: solo acepta tarjetas de prueba y no mueve dinero."""
import re
import secrets
from dataclasses import dataclass
from typing import Protocol

from django.db import IntegrityError, transaction
from django.utils import timezone

from .models import Orden, Pago
from .validation import ErrorDominio

PENDIENTE_PAGO, CONFIRMADO, PENDIENTE_REVISION = 'pendiente de pago', 'confirmado', 'pendiente de revisión'
# Números públicos de prueba de las pasarelas reales; ninguno pertenece a una persona.
TARJETAS_PRUEBA = {
    '4242424242424242': ('Visa', ''),
    '5555555555554444': ('Mastercard', ''),
    '4000000000000002': ('Visa', 'El banco de prueba rechazó la tarjeta.'),
    '4000000000009995': ('Visa', 'Fondos insuficientes (simulado).'),
}


@dataclass(frozen=True)
class ResultadoCobro:
    aprobado: bool
    marca: str
    ultimos4: str
    autorizacion: str = ''
    motivo: str = ''


class PasarelaPago(Protocol):
    def cobrar(self, tarjeta: dict, monto) -> ResultadoCobro: ...


class PasarelaSimulada:
    def cobrar(self, tarjeta, monto):
        numero = tarjeta['numero']
        marca, motivo = TARJETAS_PRUEBA[numero]
        return ResultadoCobro(not motivo, marca, numero[-4:],
                              '' if motivo else 'SIM-' + secrets.token_hex(4).upper(), motivo)


def validar_tarjeta(datos):
    if not isinstance(datos, dict) or set(datos) - {'titular', 'numero', 'vencimiento', 'cvv'}:
        raise ErrorDominio('Envía titular, numero, vencimiento y cvv. El monto lo pone el servidor.')
    textos = {}
    for campo in ('titular', 'numero', 'vencimiento', 'cvv'):
        valor = datos.get(campo)
        textos[campo] = valor.strip() if isinstance(valor, str) else ''
    textos['numero'] = re.sub(r'[ -]', '', textos['numero'])
    errores = {}
    if not 3 <= len(textos['titular']) <= 80:
        errores['titular'] = 'Escribe el nombre del titular.'
    if textos['numero'] not in TARJETAS_PRUEBA:
        errores['numero'] = 'Es una pasarela simulada: usa una de las tarjetas de prueba, nunca una real.'
    vence = re.fullmatch(r'(0[1-9]|1[0-2])/([0-9]{2})', textos['vencimiento'])
    hoy = timezone.localdate()
    if not vence or (2000 + int(vence[2]), int(vence[1])) < (hoy.year, hoy.month):
        errores['vencimiento'] = 'Usa MM/AA con una fecha vigente.'
    if not re.fullmatch(r'[0-9]{3}', textos['cvv']):
        errores['cvv'] = 'Escribe los 3 dígitos.'
    if errores:
        raise ErrorDominio('Revisa los datos de pago.', campos=errores)
    return textos


class PagoService:
    """Facade del cobro: valida, cobra una sola vez y actualiza el estado del pedido."""
    def __init__(self, pasarela: PasarelaPago | None = None):
        self.pasarela = pasarela or PasarelaSimulada()

    def pagar(self, folio, usuario, datos, clave):
        tarjeta = validar_tarjeta(datos)
        try:
            with transaction.atomic():
                orden = Orden.objects.select_for_update().filter(folio=folio, usuario=usuario).first()
                if orden is None:
                    raise ErrorDominio('No se encontró ese pedido en tu cuenta.', 404)
                pago = Pago.objects.filter(clave_idempotencia=clave).first()
                if pago and pago.orden_id != orden.pk:
                    raise ErrorDominio('La clave de pago ya se usó en otro pedido.', 409)
                if pago is None:
                    if orden.estado != PENDIENTE_PAGO:
                        raise ErrorDominio('Este pedido ya está pagado.', 409)
                    r = self.pasarela.cobrar(tarjeta, orden.precio_confirmado)
                    pago = Pago.objects.create(
                        orden=orden, clave_idempotencia=clave, monto=orden.precio_confirmado,
                        estado='aprobado' if r.aprobado else 'rechazado', marca=r.marca,
                        ultimos4=r.ultimos4, autorizacion=r.autorizacion, motivo=r.motivo)
                    if r.aprobado:
                        orden.estado = PENDIENTE_REVISION if orden.entradas.get('receta') else CONFIRMADO
                        orden.save(update_fields=['estado'])
        except IntegrityError:
            raise ErrorDominio('Este pago ya se está procesando. Consulta tu pedido.', 409)
        # Fuera de la transacción: un rechazo también queda registrado.
        if pago.estado == 'rechazado':
            raise ErrorDominio(pago.motivo + ' Puedes intentar con otra tarjeta de prueba.', 402)
        return orden


def pago_json(orden):
    pago = orden.pagos.filter(estado='aprobado').first()
    if pago is None:
        return None
    return {'estado': pago.estado, 'monto': str(pago.monto), 'marca': pago.marca, 'ultimos4': pago.ultimos4,
            'autorizacion': pago.autorizacion, 'fecha': pago.creado.isoformat(), 'simulado': True}

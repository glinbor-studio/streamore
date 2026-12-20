# 22-remove-recent-channel: propuesta

## Qué

Poder quitar un canal de la fila «Vistos hace poco» de TV en directo con una
crucecita en su tarjeta, igual que ya se quita de «Seguir viendo» o de
«Mi lista», con aviso de deshacer.

## Por qué

Los recientes guardan los últimos 12 canales vistos y no hay forma de
sacar uno concreto: solo caen al ver otros canales o al cerrar sesión. Si
un canal ya no interesa, se queda ocupando la fila.

## Alcance

1. Crucecita en la tarjeta de canal dentro de la fila «Vistos hace poco»,
   reutilizando el botón de quitar existente (círculo de 28 px, objetivo
   táctil de 48 px, tooltip «Quitar de Vistos hace poco»).
2. Al tocarla, el canal sale de recientes y se persiste el cambio; el
   resto de la fila y los favoritos no se tocan.
3. Aviso «Quitado de Vistos hace poco» con «Deshacer» que restaura la
   lista tal y como estaba, en el mismo orden.

## Fuera de alcance

- Cambiar el límite de 12 recientes.
- Crucecita en Favoritos o en la rejilla de todos los canales.
- Borrar todos los recientes de golpe.

## Criterios de éxito

- La crucecita solo aparece en la fila «Vistos hace poco».
- Quitar un canal lo saca de la fila y del almacenamiento; al reabrir la
  app sigue fuera.
- Deshacer lo devuelve a su posición original.
- `flutter analyze --fatal-infos` y `flutter test` en verde.

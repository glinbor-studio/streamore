# 39-epg-cards: propuesta

Parte de #133 (2/3), cierra #135.

## Qué

Cada tarjeta de canal (rejilla, Favoritos y Vistos hace poco) gana una
segunda línea «20:00–21:00 · Programa» con el programa actual y una
barra de progreso fina debajo. Solo «ahora + progreso», sin el
siguiente. La altura de esa zona se reserva siempre, haya guía o no,
para que el layout no salte cuando la guía llega. Sin guía para un
canal, la zona queda vacía, como el trending cuando no hay datos.

## Cómo

- Una sola descarga XMLTV (`epgLiteData`) al entrar en Directo, en
  paralelo con los canales y sin bloquear la rejilla; nada de pedir
  EPG tarjeta a tarjeta.
- Los canales guardan su `epg_channel_id` (hoy descartado en el
  mapper) y la guía se indexa por ese id; un grupo de copias prueba
  los ids de todas sus copias, mejor calidad primero.
- La guía se poda a una ventana alrededor de ahora (pasado reciente
  y 48 h) y se refresca cada 45 minutos; el progreso se repinta cada
  minuto. Si la descarga falla, las tarjetas se quedan sin línea y se
  reintenta antes.
- Horas en hora local desde los instantes UTC del XMLTV; títulos que
  vengan en base64 se decodifican.
- Demo Mode genera una guía sintética para sus canales, así las
  capturas de CI enseñan la línea EPG antes/después sin red.

El fallback con `get_short_epg` en el reproductor queda para la
sub-issue 3 (#136), que es donde se pinta la EPG del reproductor.

## Criterios de éxito

- Tarjeta con guía: línea «HH:MM–HH:MM · Programa» y progreso.
- Tarjeta sin guía: misma altura, zona vacía, sin salto de layout.
- La rejilla pinta aunque la guía tarde o falle.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
- Capturas antes/después de Directo con la línea EPG.

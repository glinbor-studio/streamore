# 40-epg-player: propuesta

Parte de #133 (3/3), cierra #136.

## Qué

La guía llega al reproductor en directo:

- Junto al badge «EN DIRECTO» (que se queda como está), la línea
  «Ahora: programa · hasta HH:MM» con una barra de progreso fina
  debajo cuando cabe; sin guía, solo el badge, como hasta ahora.
- Botón de info arriba a la derecha, a la izquierda del botón de
  canales (que sigue en su sitio, separado de los de reproducción):
  abre el panel de guía con ahora/después, la descripción y los
  próximos programas, en filas estilo Categorías (azul, tarjeta con
  borde) con check y progreso en el programa actual. Sin guía, el
  panel lo dice con una fila deshabilitada.
- La lista de canales muestra el programa actual en cada fila
  («HH:MM–HH:MM · Programa»), con la altura de esa línea reservada
  siempre para que no salte cuando la guía llega.
- Los botones de audio/subtítulos siguen ocultos sin elección de
  pista, en directo, películas y series.

## Cómo

- Se reutiliza la guía XMLTV de #138, indexada por `epg_channel_id`
  probando los ids de todas las copias del canal (mejor calidad
  primero). El reproductor recibe la guía ya descargada en Directo
  para pintar al instante y la refresca cada 45 minutos; el progreso
  se repinta cada minuto.
- Si el XMLTV no casa con el canal actual (sin programa en curso),
  fallback con `get_short_epg` de ese canal, una sola petición por
  canal y solo para el que se está viendo, nunca para toda la lista.
- Nada bloquea la reproducción: el stream arranca igual y la línea
  aparece cuando la guía llega; si falla, el reproductor se queda
  como hasta ahora. Zapear actualiza línea, panel y lista al momento
  desde la guía ya en memoria.
- Demo Mode genera ahora/después/próximos con descripción, así las
  capturas de CI enseñan línea, panel y filas con datos demo.

## Criterios de éxito

- En directo con guía: «Ahora: X · hasta HH:MM» junto a EN DIRECTO,
  con progreso; zapear cambia la línea al canal nuevo.
- El panel de guía enseña ahora (check), después, descripción y
  próximos en filas estilo Categorías.
- Cada fila de la lista de canales enseña su programa actual.
- Canal sin XMLTV: el fallback `get_short_epg` rellena su guía.
- `flutter analyze --fatal-infos` y `flutter test` en verde.
- Capturas antes/después de lo que cambia y pantallas nuevas de la
  línea EPG y el panel, renderizadas con datos demo sin vídeo.

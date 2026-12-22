# Tareas

- [x] Dominio EPG: programa, guía indexada por `epg_channel_id`,
      programa actual de un grupo de copias y progreso.
- [x] `LiveChannel` guarda `epgChannelId`; mapper Xtream lo rellena y
      mapea el XMLTV lite a la guía (poda, orden, base64).
- [x] Repositorio: `liveGuide()` en Xtream (una descarga XMLTV),
      Demo (guía sintética) y caché (sin memoizar; refresca el
      provider).
- [x] Provider EPG: arranca al entrar en Directo sin bloquear,
      refresco 45 min, reintento tras fallo y repintado cada minuto.
- [x] Tarjeta de canal: segunda línea y barra con altura reservada,
      en rejilla, Favoritos y Vistos hace poco.
- [x] Tests de dominio, mapper, tarjeta y pantalla; capturas
      antes/después con la guía demo.

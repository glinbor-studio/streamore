# Tareas

- [x] Tests primero: política `SourceFailover`, clasificación de
      error, prefs de copia recordada, targets de directo y aviso.
- [x] Dominio: clasificación de error y política pura con reloj
      inyectable (salud +2 s, errores, sin fotograma 8/15/10 s,
      congelación 12 s, completed +2 s, máx. 6 intentos/90 s,
      pausa/segundo plano suspenden, gracia de 10 s al volver).
- [x] `PlaybackTarget`: copias del grupo en orden de prueba con
      constructor perezoso, `sourceGroupId`, flags manual/
      recordada y callbacks confirmed/forgotten; zap por grupo.
- [x] `ChannelPrefs`: copia recordada por grupo, 30 días, máx.
      100, sin URLs; chip, selector y representante desde la
      recordada; pick manual.
- [x] `liveTarget` construye copias y callbacks; Directo pasa el
      mapa de recordadas y los callbacks.
- [x] Reproductor: streams posición/buffer/buffering/playing/
      error/completed, aviso píldora azul 4 s sobre los controles
      (sin aviso en PiP), estable 30 s confirma, recordada que
      falla se olvida, retry/zap reinician, lifecycle
      suspende/reanuda.
- [x] Captura demo del aviso en archivo separado para que la base
      no rompa el antes/después.

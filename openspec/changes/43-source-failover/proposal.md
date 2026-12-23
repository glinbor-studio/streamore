# 43-source-failover: propuesta

Cierra #144.

## Qué

Cuando una emisión en directo falla, Streamore prueba solo la
siguiente copia del mismo canal, sin salir del reproductor:

- Orden de prueba: la copia de arranque (pick manual, copia
  recordada o la mejor), después la recordada tras un pick manual
  y el resto de mejor a peor calidad. Las copias viajan en el
  target, construidas de forma perezosa, con su grupo, flags
  manual/recordada y callbacks de confirmación/olvido. El zapping
  reconoce el grupo aunque la copia en reproducción no sea la
  representante de la lista.
- Aviso discreto en píldora azul estilo selectores sobre los
  controles, «Probando otra fuente · HD», durante 4 segundos.
  En PiP no se muestra; el cambio de fuente sigue funcionando.
- La copia que reproduce estable 30 segundos queda recordada por
  grupo (30 días, máximo 100 grupos, solo ids, sin URLs): la
  tarjeta de Directo la usa como representante, el chip muestra
  su calidad y el selector la marca. Si la recordada falla, se
  olvida. El pick manual manda en el arranque y, si se estabiliza,
  pasa a ser la recordada.
- Si ninguna copia funciona: error claro con reintento, como hoy.
  Reintentar y zapear reinician la búsqueda.

## Cómo

- Política pura `SourceFailover` con reloj inyectable, alimentada
  por los streams de media_kit (posición, buffer, buffering,
  playing, error, completed) y un tick periódico:
  - Salud: la posición avanza 2 segundos; eso rellena el único
    reintento de conexión.
  - Error 404, formato no compatible o 401/403: salta a la
    siguiente copia. Error de conexión: reabre la misma una vez
    y luego salta.
  - Sin primer fotograma: 8 segundos la primera copia (15 si el
    buffer avanza), 10 las siguientes.
  - Congelación (buffering con la posición parada) 12 segundos:
    reabre una vez y luego salta; 3 congelaciones en 5 minutos
    saltan sin reabrir.
  - `completed` en directo es fallo tras 2 segundos de gracia si
    la posición no sigue.
  - Máximo 6 aperturas y 90 segundos de búsqueda, sin repetir
    copias: sin bucles.
  - Pausa y segundo plano suspenden los temporizadores; al
    volver hay 10 segundos de gracia. Un error que llega en pausa
    o en segundo plano se aplica al volver.
- Solo Directo. Películas y series conservan su recuperación
  actual; su posición de reproducción queda fuera de alcance.
- Seguridad: ni avisos ni errores muestran URLs; la memoria de
  copias guarda solo ids y fecha.

## Criterios de éxito

- La copia de arranque no carga y la app reproduce otra copia
  sola, con el aviso breve y la calidad real en el aviso.
- Sin bucles: intentos y tiempo acotados; si todo falla, error
  con reintento.
- Pausa, PiP, zapping y pick manual no disparan cambios
  indebidos.
- Chip, selector y representante siguen a la copia recordada; la
  recordada que falla se olvida.
- Tests de política, clasificación de error, prefs recordadas,
  targets y aviso; captura demo del aviso en archivo separado.
- `flutter analyze --fatal-infos` y `flutter test` en verde, y
  APK de la PR para probar antes de mergear.

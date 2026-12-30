# 64-windows-desktop: propuesta

Resuelve la #79 [Windows] Integración con el escritorio: ventana única,
teclas multimedia y atajos.

## Qué

- La ventana se abre con el tamaño, la posición y el maximizado que tenía.
  La primera vez, o si ese monitor ya no está, sale centrada.
- Abrir Streamore otra vez trae al frente la ventana que ya estaba abierta.
- Las teclas multimedia y el panel de Windows controlan la reproducción
  aunque Streamore no esté delante.
- Atajos: `Ctrl+F` buscar, `Ctrl+1` a `Ctrl+4` secciones, `Alt+←` atrás y
  `?` para ver la ayuda.
- «Ayuda» en el menú lateral: qué Streamore está instalado, su versión y
  los atajos.

## Cómo

- Sin plugins: `window_manager` tiene fallos abiertos con el tamaño mínimo
  y varios monitores, y `smtc_windows` añade Rust a la compilación.
- La ventana se guarda en el registro del usuario. La pantalla completa y
  la minimizada no cuentan.
- El tamaño mínimo es 960×600, o el espacio disponible si es menor.
- Si la otra instancia no tiene ventana ni termina en 5 segundos, se abre
  una nueva: es mejor que no abrir nada.
- El reproductor manda a Windows el título y el estado por un canal, igual
  que ya hace con Android.
- Los atajos no actúan al escribir, salvo `Ctrl+F`, ni en el reproductor.
- CI guarda la app de Windows de cada PR para probarla antes de fusionar.

## Límites

- Mi lista no tiene buscador: `Ctrl+F` no hace nada ahí.

## Fuera de alcance

- La ayuda de la tele y del móvil, que va en su propia issue.
- Mini-reproductor, bandeja del sistema y reproducción con la ventana
  cerrada.

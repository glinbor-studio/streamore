# 47-android-tv-focus: propuesta

Refs #80. Android TV completo en una sola PR, para probar un único
APK en hardware real: manifiesto de TV, banner y foco direccional
en todo el recorrido, del login al reproductor.

## Qué

- El mismo APK instala en móvil y en televisor, sin flavor:
  `LEANBACK_LAUNCHER` junto a `LAUNCHER`, `android.software.leanback`
  y `android.hardware.touchscreen` con `required="false"`, y banner
  de TV 320×180 con el nombre y la identidad visual de la app. Desde
  esta PR la app aparece en el launcher de Android TV / Fire TV.
- El shell ancho, TV en directo, Películas y Series se recorren
  solo con D-pad/flechas, OK y atrás: foco inicial en la sección
  seleccionada del rail, entrada a cada sección por su primera
  tarjeta, foco visible con el lenguaje visual de la app, zonas
  (rail, buscador y categorías, filas y rejilla) con memoria al
  volver a cada una, scroll que sigue al foco y atrás predecible
  (cierra panel o diálogo, luego vuelve al rail y en la raíz sale).
- El detalle de película y de serie abre con el foco en Reproducir
  y se recorre con el mando (Mi lista, calidad, temporadas y
  episodios); atrás vuelve a la tarjeta de la que se entró.
- Mi lista se recorre con el mando: carpetas y títulos con foco
  visible y memoria por zonas, la tecla de menú abre las opciones
  de carpeta y de título (no hay pulsación larga en un mando) y
  atrás cierra la carpeta restaurando su tarjeta.
- Login y búsqueda con teclado en pantalla: selector Xtream/M3U,
  campos y botón de entrar navegables; las flechas no quedan
  atrapadas en un campo de texto (abajo/arriba salen siempre, y
  en los bordes del texto también izquierda/derecha), y pegar una
  URL M3U larga sigue siendo viable.
- Reproductor con mando: OK muestra/oculta los controles y alterna
  pausa; canal+/canal− y las teclas multimedia (play/pausa, stop,
  siguiente/anterior) hacen zapping en directo y cambian de
  episodio en series; izquierda/derecha buscan ±10 s en VOD y
  hacen zapping en directo; arriba abre la guía y abajo la lista
  de canales en directo, y en VOD suben y bajan el volumen; la
  tecla de menú abre las opciones (canales, guía, audio,
  subtítulos cuando hay más de una pista, ajustar imagen) con la
  misma hoja de selectores del resto de la app. Atrás sale y
  restaura el foco en la tarjeta de origen. En un televisor atrás
  no flota la ventana ni se ofrece el botón de PiP; en el móvil
  el PiP no cambia.
- Media session de Android con título y subtítulo, play/pausa,
  stop, anterior/siguiente y seek para el mando, la pantalla de
  bloqueo y Bluetooth, y pantalla encendida mientras reproduce.
- Las pantallas no seleccionadas del shell quedan fuera del recorrido
  de foco.
- El tacto en móvil y el ratón en Windows no cambian.

## Cómo

- Banner como vector drawable generado por
  `tool/generate_tv_banner.py` desde el logo y los colores de la
  app, sin binarios nuevos en el repo.
- Zonas de foco con `FocusScope` y memoria de la última posición de
  cada zona; anillo de foco reforzado en tarjetas y botones.
- Campos de texto con nodo de foco direccional compartido; tecla de
  menú como equivalente a la pulsación larga en carpetas, títulos
  y reproductor.
- Atajos del mando en el reproductor sin robar OK ni flechas a un
  botón enfocado; media session y detección de televisor en
  `MainActivity` por el canal existente del PiP.

## Fuera de alcance

Overscan y documentación de instalación (PR 5), Google Play,
vinculación con código para credenciales y release.

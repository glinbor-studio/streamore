# 47-android-tv-focus: propuesta

Refs #80. Primeras PR del plan de Android TV en una sola PR, para probar
un único APK en hardware real: manifiesto de TV, banner y foco
direccional en el shell/rail, TV en directo, Películas, Series
y sus detalles.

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
- Las pantallas no seleccionadas del shell quedan fuera del recorrido
  de foco.
- El tacto en móvil y el ratón en Windows no cambian.

## Cómo

- Banner como vector drawable generado por
  `tool/generate_tv_banner.py` desde el logo y los colores de la
  app, sin binarios nuevos en el repo.
- Zonas de foco con `FocusScope` y memoria de la última posición de
  cada zona; anillo de foco reforzado en tarjetas y botones.

## Fuera de alcance

Foco en Mi lista/login/búsqueda (PR 3),
reproductor con mando (PR 4), overscan y documentación (PR 5),
Google Play y release.

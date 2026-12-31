# 66-player-spinner-arrows: propuesta

Resuelve la #213: dos ruletas distintas al reproducir y la flecha de episodio
anterior en el primer episodio.

## Qué

- Una sola ruleta, blanca como los botones, desde que se abre el reproductor
  hasta que se ve el vídeo, también si se para a cargar a mitad. Vale para series, películas y
  directo.
- La flecha de episodio anterior no sale en el primero, ni la de siguiente en
  el último.
- La tele no enseña el botón de «Ventana flotante», que allí no hacía nada.

## Por qué pasaba

- La app ponía una ruleta azul hasta la primera imagen y los controles del
  vídeo, otra blanca mientras cargaban datos.
- Los botones de episodio de la librería de vídeo salen siempre que la serie
  tiene más de uno. La ventana flotante lo calcula aparte, y por eso allí
  estaba bien.

## Cómo

- `PlayerSpinner` cubre las dos esperas en el móvil y la tele. En Windows, la
  ruleta es la de los controles, igual de blanca.
- Los botones de episodio son ahora de la app. En el móvil y la tele se guarda
  el hueco, para que el botón de reproducir siga en el centro.

## Fuera de alcance

- Los tiempos de carga.

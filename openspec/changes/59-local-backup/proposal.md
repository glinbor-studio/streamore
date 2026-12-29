# 59-local-backup: propuesta

Resuelve la #171 [Feature] Copia de seguridad.

## Qué

- «Copia de seguridad» en el menú de Cuenta (móvil) y en el rail
  (Windows/TV), con «Exportar copia» y «Restaurar copia».
- El archivo lleva progreso, vistos, Mi lista con sus carpetas,
  canales favoritos y recientes, categorías ocultas y ajuste de
  imagen.
- Antes de restaurar se muestra la fecha y el contenido, y se elige
  entre combinar con lo que hay o reemplazarlo.
- El Modo demo no tiene copia.

## Cómo

- Archivo JSON con versión, fecha, cuenta y un bloque por tipo de
  dato. La cuenta es la misma huella que usan las categorías ocultas:
  no contiene servidor, usuario ni contraseña.
- El archivo se comprueba entero antes de tocar nada. Dañado, de una
  versión posterior, de más de 5 MB o de otra cuenta se rechaza.
- Al combinar gana el progreso más reciente y el resto se une. Un
  título terminado después de la copia no vuelve a Seguir viendo.
- Se escribe todo o nada: si falla una escritura, se devuelven los
  valores anteriores tal como estaban.
- `file_picker` abre el selector del sistema en Android y Windows. Si
  el dispositivo no tiene ninguno, la pantalla lo explica.

## Límites

- Si el proveedor cambia de dirección o de usuario, la huella cambia
  y las copias anteriores no se pueden restaurar.
- En M3U los ids salen del nombre de cada entrada: si el proveedor la
  renombra, esa entrada no se recupera.

## Fuera de alcance

- Copia automática o en la nube.
- Descargas y credenciales.
- Pasar la copia a una tele sin selector de archivos.

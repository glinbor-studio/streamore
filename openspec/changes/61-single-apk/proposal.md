# 61-single-apk: propuesta

## Qué

- Un solo APK, `streamore-android.apk`, para móviles, Android TV y Fire
  TV, de 32 y 64 bits. El instalador de Windows pasa a llamarse
  `streamore-windows-setup.exe`.
- Las novedades de cada versión enseñan solo esos dos archivos y el
  código de Downloader, que no cambia.

## Por qué

- Había tres APK, dos de ellos idénticos, y no estaba claro cuál bajar.
- El archivo del código de Downloader era solo de 64 bits, y muchos
  aparatos de TV solo ejecutan apps de 32.

## Cómo

- Los nombres con versión dejan de publicarse. La v0.13.1 y las
  siguientes buscan los nombres fijos para actualizarse.
- El APK de 64 bits sumaba 2000 a su número de compilación. El único
  sigue sumándolo, o Android no lo aceptaría encima del instalado.
- La release comprueba ese número y los dos procesadores antes de
  publicar.

## Límites

- La v0.12.0 y la v0.13.0 siguen avisando, pero su botón «Actualizar»
  no encuentra el archivo: hay que instalar la v0.13.1 a mano una vez.
  La tele no se ve afectada, porque usa el código de Downloader.
- La descarga pesa más, porque lleva las dos versiones dentro.

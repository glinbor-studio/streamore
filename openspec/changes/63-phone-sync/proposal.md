# 63-phone-sync: propuesta

Resuelve la #204 [Feature] Sincronizar el móvil con la tele o el PC
mediante un QR.

## Qué

- «Copia de seguridad» pasa a ser «Sincronizar y copia». En la tele y en
  Windows, «Mostrar el código» enseña un QR.
- La cámara del móvil abre una página con «Abrir en Streamore», que sigue
  en la app.
- El móvil compara lo que hay en los dos y ofrece sincronizar los dos,
  pasar del móvil al otro aparato o al revés. En un solo sentido, el que
  recibe queda igual que el otro y se avisa de lo que se borra.
- La copia en un archivo sigue igual.

## Cómo

- Se reutilizan el código de un solo uso, el cifrado y la dirección de
  red de la #195, y el formato, la comprobación y la escritura todo o nada
  de la #171.
- El código va en el enlace detrás de `#`, que el navegador no envía. La
  página lo pasa a la app con un enlace `intent:` hacia `streamore://sync`.
  La app solo acepta direcciones de una red de casa.
- Cifran y descifran las dos apps, en segundo plano. La copia más grande
  que calculamos ocupa 325 KB; se admiten hasta 7,5 MB por mensaje.
- El móvil junta los datos y los guarda primero en el otro aparato. Si ese
  falla, el móvil no cambia; si falla el móvil, se avisa.
- Al sincronizar los dos:
  - gana el progreso más reciente y el resto se une;
  - un título terminado en uno no se queda a medias por el otro;
  - uno que se está viendo otra vez se conserva;
  - cada pantalla mantiene su ajuste de imagen.
- La cuenta se comprueba antes de enviar datos.

## Límites

- No es automático: hay que escanear el QR cada vez.
- Al juntar, vuelve lo que se quitó en un aparato si sigue en el otro.
- Hace falta la misma cuenta, la misma red y esta versión en los dos. Las
  redes de invitados pueden aislar los aparatos.
- La página llega por HTTP: se protege de quien escucha en la red, no de
  quien la manipula.
- En Windows, el cortafuegos puede pedir permiso la primera vez.

## Fuera de alcance

- Sincronización automática, en la nube o entre la tele y el PC.
- La cuenta y las descargas.

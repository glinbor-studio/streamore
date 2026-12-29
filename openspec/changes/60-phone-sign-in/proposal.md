# 60-phone-sign-in: propuesta

Resuelve la #195 [Feature] Añadir la cuenta en la tele con el móvil.

## Qué

- «Usar el móvil» en el acceso y en «Editar cuenta», solo en la tele.
- La pantalla muestra un QR, los pasos y, por si la cámara no lo lee,
  la dirección y el código escritos.
- El móvil abre una página con los mismos campos (Xtream o M3U), sin
  instalar nada. El resultado se ve en los dos.
- Al editar una cuenta solo se admite el mismo tipo de cuenta.

## Cómo

- La tele sirve la página solo en su dirección de la red de casa y solo
  mientras se ve el QR. Descarta VPN y datos móviles.
- El código tiene 12 caracteres, sirve una vez y caduca en 10 minutos.
  Va en el enlace detrás de `#`, la parte que el navegador no envía, y
  es también la clave que cifra los datos.
- El navegador solo ofrece su cifrado con HTTPS, y un certificado propio
  haría saltar un aviso. La página cifra y autentica con HMAC-SHA256; un
  test comprueba que la app abre lo que cifra la página.
- La cuenta se comprueba y se guarda igual que en el formulario.
- `qr` calcula el código QR y `crypto` da HMAC-SHA256.

## Límites

- La página llega por HTTP: quien controle la red podría cambiarla. Se
  protege de quien escucha, no de quien manipula la red.
- Si la wifi aísla los dispositivos entre sí (redes de invitados), el
  móvil no llega a la tele. Queda el formulario.

## Fuera de alcance

- Windows, que ya tiene teclado.
- Enviar la copia de seguridad a la tele.

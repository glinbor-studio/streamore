# Guía de envío a la tienda de Amazon

Cómo enviar Streamore a la tienda de Amazon para **Fire TV**.

> **No incluir aquí ni en GitHub:** datos del DNI, dirección, servidor del
> proveedor, usuario ni contraseña.

## 1. Antes de enviar

- [ ] Probada en un Fire TV real (#176). Amazon también lo pide.
- [ ] Release publicada con el artifact `amazon-store`.
- [ ] Imágenes de `docs/screenshots/amazon/` al día.

El APK sale del workflow de release y no se publica en GitHub Releases:

```bash
gh run download <run-id> -n amazon-store -D streamore-amazon
```

Es la misma app, sin avisos de actualización y sin permiso para instalar
aplicaciones. Amazon la firma con su propia clave.

## 2. Consola de Amazon

Entrar en <https://developer.amazon.com/apps-and-games/console/app/list> →
**Add New App**.

| Campo | Valor |
|---|---|
| Nombre | `Streamore` |
| Precio | Gratis, sin compras dentro de la app |
| Dispositivos | **Solo Fire TV**. En tablets no está probada |
| Países | Todos |
| Correo de soporte | `glinborstudio@gmail.com` |
| Web de soporte | `https://github.com/glinbor-studio/streamore/issues` |
| Política de privacidad | `https://github.com/glinbor-studio/streamore/blob/main/docs/PRIVACY.md` |
| Anuncios, apuestas, ubicación, chat | No |
| Datos personales | La cuenta del proveedor se guarda en el aparato y solo va al servidor que elige el usuario. El desarrollador no recibe nada |
| Violencia | Fantástica leve: el Modo demo incluye *Sintel* |

Lo que no encaje en esta tabla se contesta con lo que hace la app, sin suavizarlo.

## 3. Textos

En Fire TV solo se ven los **200 primeros caracteres** de la descripción corta. La
larga admite 4.000 y las características van de 3 a 5, una por línea.

### Español

**Descripción corta**

```text
Reproductor de canales en directo, películas y series para tu propio servidor Xtream o lista M3U. No incluye canales. Pruébalo sin cuenta con el Modo demo.
```

**Descripción larga**

```text
Streamore es un reproductor de películas, series y canales en directo (IPTV) que usa el catálogo de tu propio proveedor. No incluye, aloja ni recomienda contenido: tú conectas tu servidor Xtream o tu lista M3U.

Está pensado para el mando. Mira qué echan en todos los canales, hora a hora, y cambia de canal sin salir del reproductor. Sigue las películas y series donde las dejaste y guarda lo que quieres ver en Mi lista, con tus propias carpetas.

No hace falta escribir con el mando: escanea un código QR y pon los datos de tu cuenta desde el móvil. Con otro código pasas tu progreso y tus listas entre la tele y el móvil.

¿Quieres probarlo antes? Abre el Modo demo: es un catálogo ficticio en el que cada vídeo reproduce una película abierta de la Blender Foundation.

Tus datos de acceso se guardan solo en tu dispositivo y solo se envían al servidor que tú indicas. Sin telemetría, anuncios ni compras.
```

**Características**

```text
Canales en directo, películas y series de tu servidor Xtream o lista M3U
Guía de programación de todos los canales, hora a hora
Cambio de canal y lista de canales sin salir del reproductor
Inicio de sesión y sincronización con el móvil mediante un código QR
Modo demo sin cuenta, sin anuncios ni telemetría
```

**Palabras clave**

```text
IPTV, reproductor IPTV, M3U, Xtream, TV en directo, canales en vivo
```

### English

**Short description**

```text
Player for live channels, movies and series from your own Xtream server or M3U playlist. No channels included. Try it without an account in Demo Mode. Interface in Spanish.
```

**Long description**

```text
Streamore is a player for movies, series and live channels (IPTV) that uses the catalog of your own provider. It does not include, host or recommend any content: you connect your Xtream server or M3U playlist.

It is made for the remote. See what is on every channel, hour by hour, and change channel without leaving the player. Resume movies and series where you left off, and keep what you want to watch in My list, with your own folders.

No typing with the remote: scan a QR code and enter your account from your phone. Another code moves your progress and lists between the TV and the phone.

Want to try it first? Open Demo Mode: a fictional catalog where every video plays an open film from the Blender Foundation.

Your sign-in details are stored only on your device and are sent only to the server you choose. No telemetry, ads or purchases. The interface is in Spanish.
```

**Product features**

```text
Live channels, movies and series from your Xtream server or M3U playlist
Programme guide for every channel, hour by hour
Channel zapping and channel list inside the player
Sign in and sync with your phone by scanning a QR code
Demo Mode with no account, no ads and no telemetry
```

**Keywords**

```text
IPTV, IPTV player, M3U player, Xtream, live TV channels
```

Nunca «gratis», «canales gratis» ni marcas de otros.

## 4. Notas para el revisor

Siempre en inglés, en las instrucciones de prueba:

```text
Streamore is a generic video player. It does not include, bundle, host, recommend or link to any copyrighted video content or pirate service.

No account is needed for the review:

1. Open the app. The interface is in Spanish.
2. On the sign-in screen, move down with the remote to "Modo demo" (Demo Mode) and press OK.
3. A fictional catalog is shown (fictional titles and generated artwork). Every item plays an open film from the Blender Foundation (CC BY).

User content comes only from the Xtream server or M3U playlist entered by the user. No server address, user name or password is shipped with the app.

- No in-app purchases, subscriptions, ads, analytics or telemetry.
- This build does not check for updates and cannot install apps: the Appstore updates it.
- The account is stored only on the device and is sent only to the server the user chose. Some providers only offer plain HTTP.
- "Usar el móvil" (Use the phone) and "Sincronizar y copia" (Sync and backup) show a QR code. While it is on screen, for 10 minutes at most, the TV answers on the local network to the phone that scans it. The data is encrypted with a one-time code and no developer server is involved.
- The weekly trending list comes from TMDB, without sending any user data.

Privacy policy: https://github.com/glinbor-studio/streamore/blob/main/docs/PRIVACY.md
```

## 5. Pasar de la versión de GitHub a la de Amazon

Las dos están firmadas con claves distintas, así que lo normal es que una no se
pueda instalar encima de la otra. Hay que desinstalar la de GitHub, y eso borra
sus datos. Para no perder el progreso hace falta tener Streamore en el móvil, con
la misma cuenta y en la misma red:

1. En la tele, abrir «Sincronizar y copia» → «Mostrar el código», escanearlo con
   el móvil y pasar los datos **de la tele al móvil**.
2. Desinstalar Streamore de la tele e instalarla desde la tienda de Amazon.
3. Iniciar sesión, repetir el código y pasar los datos **del móvil a la tele**.

La cuenta y las descargas no se pasan. Quien siga con la versión de GitHub no
tiene que hacer nada: se actualiza como siempre.

## 6. Sin confirmar

La documentación de Amazon que hemos leído no lo aclara. Se completa con lo que
diga la consola:

- Versión mínima de Android y tiempo de revisión. Si pasan **seis días**, Amazon
  ofrece su formulario de contacto.
- Si la dirección del desarrollador se publica en la UE. El registro dice que no.
- Si funciona en los Fire TV con **Vega OS**. Sus apps usan otro formato (VPKG),
  así que lo prudente es contar con que no.

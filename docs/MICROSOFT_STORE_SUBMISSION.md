# Guía de envío a Microsoft Store — Streamore

Manual operativo para preparar y enviar Streamore a Microsoft Store **sin comprar certificado**: se sube el MSIX sin firmar y Microsoft lo re-firma gratis.

> En los ejemplos, `vX.Y.Z` es la versión que se envía y `X.Y.Z.0` su paquete. Qué versión hay publicada se mira en Partner Center, no aquí.
>
> **No incluir en este documento ni en GitHub:** URL del servidor del proveedor, usuario, contraseña ni contenido de `license.json`.

---

## 1. Decisiones base

| Tema | Decisión |
|---|---|
| Formato | MSIX, no EXE/MSI. Microsoft re-firma el paquete. |
| Firma del paquete | El MSIX subido debe estar **`NotSigned`**. No firmarlo con certificado propio. |
| Certificado | No comprar OV/EV. La re-firma de Store es gratuita. |
| Nombre visible | `Streamore`. |
| Identificadores internos (no cambiar) | `package:streamora`, `streamora.exe`, `applicationId`, `StreamoraApp`, `StreamoraLogo`. |
| Identidad de Store | Store ID `9NHR5R59ZSVC`, publisher `CN=25A4B3FF-12DC-4D9E-9817-6A2E10C3D823`, PFN `Glinbor10.Streamore_k06cz2fkpqxkg`. |
| Idiomas del listing | Inglés obligatorio; español opcional (España). Notas de certificación **siempre en inglés**. |
| Telemetría | Ninguna. Solo log local saneado en Debug Console. |

### Verificación previa al envío

El MSIX sale del workflow de release: basta con publicar la versión (`docs/releases/TEMPLATE.md` explica las novedades) y usar su paquete.

El workflow de release genera el APK `streamore-android.apk`, el instalador `streamore-windows-setup.exe` y el artifact `msix-store`. El APK está firmado con el keystore de release restaurado desde secretos y se verifica el digest del certificado (`EXPECTED_CERT_SHA256`).

También puede lanzarse a mano desde **Actions → Release → Run workflow**, indicando en `tag` el tag ya existente (por ejemplo `vX.Y.Z`). El workflow compila ese tag y publica la release con ese mismo nombre; al pushear un tag `v*` sigue ejecutándose automáticamente.

Descarga del paquete a subir:

```powershell
gh run download <run-id> -n msix-store -D streamore-store
```

Comprobar que está sin firmar:

```powershell
Get-AuthenticodeSignature "streamore-store\streamore-windows-X.Y.Z.0.msix" | Select-Object Status
# Debe devolver: NotSigned
```

`msix/pack.ps1` convierte `vX.Y.Z` en `X.Y.Z.0`.

---

## 2. Partner Center paso a paso

### 2.1 Crear envío

Producto **Streamore** → **Create a new submission**. Sobre la identidad creada por el producto, no cambiar el publisher ni el PFN.

### 2.2 Precios y disponibilidad

| Campo | Valor |
|---|---|
| Mercados | **Todos los mercados mundiales** + marcar "Quiero que esté disponible en cualquier mercado futuro…". |
| Visibilidad → Audiencia | **Audiencia pública**. |
| Detectabilidad | **Hacer que esté disponible y reconocible en Store** (primera opción). |
| Programación base → Lanzamiento | **Lo más pronto posible**. |
| Programación base → Detener adquisición | **Nunca**. |
| Precio base (Default, ~240 mercados) | **EUR – España, € 0**. Verificar en "Ver todos los precios de mercado" que todos salen a 0. |
| Programar cambios de precios | Vacío. |
| Prueba gratuita | No configurada. |
| Precio de venta | No configurado. |
| Licencias de organizaciones | Valor por defecto. |

Los avisos sobre Bulgaria/euro y tablas de conversión no afectan porque el precio es cero.

### 2.3 Propiedades

| Campo | Valor |
|---|---|
| Categoría | **Fotos y vídeo** → subcategoría **Reproductores de vídeo / Vídeo**. Si no aparece, *Entretenimiento*. |
| Categoría secundaria | Vacía. |
| URL de directiva de privacidad | `https://github.com/glinbor-studio/streamore/blob/main/docs/PRIVACY.md` |
| ¿Accede/recopila/transmite información personal? | **Sí** → solo **credenciales de inicio de sesión / información de cuenta**. Explicar que se guardan solo en el dispositivo y se envían únicamente al servidor elegido por el usuario. |
| Support info → Sitio web | `https://github.com/glinbor-studio/streamore/issues` |
| Teléfono / dirección | Vacío (opcional). |
| Modo de presentación (Mixed Reality) | **No**; la app es 2D. No marcas "Sentado y de pie" ni "Todas las experiencias". |
| Declaraciones de producto | Todas sin marcar. |
| Requisitos de sistema | Todo **No especificado** (o celda vacía si no existe esa opción). No marcar teclado/ratón como obligatorio: provoca avisos de incompatibilidad. |

**Trampa ya detectada:** Partner Center rechaza `https://raw.githubusercontent.com/glinbor-studio/streamore/main/docs/PRIVACY.md` con *"La URL de privacidad no es una URL válida"*, aunque responda 200 `text/plain`. Usar la URL `github.com/.../blob/...` (`text/html`) y pegarla **sin espacios ni saltos de línea**.

### 2.4 Clasificación por edades (IARC)

- Seleccionar **Estoy preparado para completar el cuestionario de IARC**. No usar ID de certificado externo.
- Tipo de aplicación: **Todos los demás tipos de aplicaciones**.
- Panel de clasificación externo / medios físicos: **No**.
- Aplicación descargada (contenido clasificable dentro del paquete): **No**. El paquete solo tiene código, iconos y `demo.json`; los vídeos se transmiten por red.
- Uso compartido de contenido del usuario: **No**. No hay chat, perfiles ni compartir.
- Contenido en línea: **Sí**. Servidor Xtream o lista M3U del usuario + vídeos abiertos de Blender Foundation en Demo Mode. El desarrollador no aloja, selecciona ni se beneficia de ese contenido.
- Promoción/venta de artículos con restricción de edad: **No**.
- Ubicación precisa compartida: **No**.
- Compra de contenido digital: **No**.
- Recompensas en metálico/crypto/NFT: **No**.
- Navegador o motor de búsqueda: **No**.
- Principalmente informativa/educativa: **No**.

Clasificaciones generadas (IARC 10.4): `CCC:TE`, `DJCTQ:L`, `ESRB:E`, `IARC:3`, `Microsoft:3`, `PCBP:0`, `PEGI:3`, `USK:Everyone`. No intentar subir la edad artificialmente.

Si aparecen preguntas nuevas de violencia/desnudos/drogas: el Demo Mode incluye *Sintel* (violencia fantástica leve), *Elephants Dream* y *Tears of Steel*. Declararlo con coherencia; no decir "no hay violencia" si el revisor puede ver Sintel.

### 2.5 Paquetes

1. Subir:
   ```
   streamore-store\streamore-windows-X.Y.Z.0.msix
   ```
2. El aviso de Visual Studio es irrelevante: el MSIX se genera con `makeappx`, no desde Visual Studio.
3. Resultado esperado: versión `X.Y.Z.0`, arquitectura `X64`, publisher `CN=25A4B3FF-...`, `Windows.Desktop min version 10.0.17763.0`.
4. Si muestra `Unsigned` / `Not signed`, es correcto: Microsoft lo re-firma tras la certificación.
5. En **Device family availability**, marcar **solo `Windows 10/11 Desktop`**. Desmarcar Mobile, Xbox, Team, Mixed Reality, Windows 8/8.1 y Phone. El `1` en la fila es el rango de prioridad, no un error.

### 2.6 Descripciones de Store

Añadir inglés (obligatorio) y español (opcional). El título de la app sigue siendo `Streamore` en ambos; el título corto del listing es `Streamore IPTV`.

Campos por idioma: descripción, notas de versión (§5.3), características (≤20 viñetas), capturas (≥1), descripción corta (≤270 caracteres recomendados), título corto, título de la voz, palabras clave (≤7, ≤40 caracteres cada una, ≤21 palabras en total), copyright, términos adicionales (vacío) y "Desarrollado por".

**Palabras clave (ES y EN):** `IPTV`, `IPTV player`, `live TV channels`, `reproductor IPTV`, `canales en vivo`, `TV en directo`, `M3U player`.

Regla de keywords: `IPTV` suelto es un término técnico legítimo porque la app reproduce canales en vivo del servidor que configura el usuario. **Nunca** `IPTV gratis`, `canales gratis`, `televisión gratis`, `ver TV sin pagar`, `piracy`, `crack`. Evitar también "free TV" y marcas de terceros (por ejemplo Stremio o nombres de proveedores). No anunciar funciones que la app no tenga.

**Copyright:** `© 2026 Guillermo Linares Borrego`. **Desarrollado por:** `Glinbor10` (o el nombre legal).

#### Capturas de pantalla y tráiler

Partner Center exige **PNG de 1366 × 768 o mayor**. Las capturas y
el tráiler viven en el repo, en `docs/screenshots/store/`
(1920 × 1080, UI real con catálogo ficticio), con orden de subida,
subtítulos ES/EN y características en su README. Regenerarlos desde
el código de la release antes de cada envío:

```bash
./tool/generate_store_assets.sh
```

Revisarlos visualmente y subirlos en ese orden. En la ficha,
destacar los diferenciadores: **Windows, Android y Android TV** y la **ventana
flotante PiP en Android** (texto y tráiler; las capturas de Windows
solo enseñan UI real de Windows). **No subir capturas de Android**
en el listing de Windows.

#### Logotipos de Store

En `docs/screenshots/store/art/`, generados con `python tool/generate_store_art.py` a partir del logo actual:

| Campo | Archivo | Tamaño | Obligatoriedad |
|---|---|---|---|
| Arte de póster 9:16 | `poster-9x16.png` | 1440 × 2160 | Recomendado; imagen principal en Windows 10/11. Solo es "necesario para Xbox" si distribuyes en Xbox. |
| Arte de caja 1:1 | `box-1x1.png` | 2160 × 2160 | Opcional. |
| Icono de la aplicación 1:1 | `icon-300.png`, `icon-150.png`, `icon-71.png` | 300/150/71 | Opcional; por defecto se usa el icono del paquete. |
| Arte de superhéroe 16:9 | `hero-16x9.png` | 1920 × 1080 | Solo con tráiler. |
| Imágenes de Xbox | — | — | Vacías: no distribuimos para Xbox. |

### 2.6.1 Posicionamiento para quien busque «IPTV»

Partner Center → **Start an update** → ficha de cada idioma.

| Campo | Valor recomendado |
|---|---|
| Título corto (≤50) | `Streamore IPTV` (visible sobre todo en Xbox). |
| Título de ordenación (≤255) | `Streamore IPTV player`. |
| Descripción y características | Las de §5.1 y §5.2. |
| Keywords | Las 7 del bloque anterior, en la sección **Información adicional** de cada idioma. |

No renombrar la app: cambiar el nombre reservado de una app publicada obligaría a cambiar también el manifiesto del paquete.

El ranking orgánico para un término competitivo como «IPTV» tarda; no comprar reseñas ni prometer canales incluidos.

### 2.7 Opciones de envío

- **Retención:** marcar *Publicar este envío tan pronto como supere la certificación*. No marcar "No publicar hasta que yo seleccione Publicar ahora" ni una fecha programada.
- **Notas para la certificación:** ver §3.
- **Funcionalidades restringidas (`runFullTrust`):** ver §4.
- **Audiencia de notificación:** valor por defecto (cuenta del publisher).

Después, **Enviar para certificación**. Microsoft re-firma el MSIX. El producto se publica automáticamente.

---

## 3. Notas para la certificación (texto exacto, en inglés)

```text
Streamore is a generic OTT player with a Netflix-style interface. It does not include, bundle, host, recommend or link to any copyrighted video content or pirate service.

For evaluation, no account is required:

1. Open the app.
2. Click Modo demo (Demo Mode) on the sign-in screen. The interface is in Spanish.
3. A fictional catalog is shown (fictional titles and generated artwork). Every item plays an open film from the Blender Foundation (CC BY) as a placeholder.

User content comes only from the Xtream server or M3U playlist explicitly entered by the user. The app also requests the public weekly trending list from TMDB, without sending any user data. No server address, username or password is shipped with the package, and no credentials are included in the submission.

- No in-app purchases, subscriptions, ads, analytics or telemetry.
- No user accounts are created by the developer.
- Xtream credentials and playlist URLs are stored locally with the platform secure storage (Windows Credential Manager / DPAPI) and are never logged or sent to a developer-operated server.
- Watch progress is stored locally and contains no playback URLs or credentials.
- Unwatched episode previews are blurred locally to avoid spoilers; no additional data is stored or transmitted.
- Watched markers are local item identifiers only and are cleared on sign-out; they contain no content metadata, URLs or credentials.
- "My list" is a local library with user-created folders. It stores only local identifiers, folder names and timestamps; titles and artwork are read from the catalog. It is cleared on sign-out.
- "Export copy" writes a backup file only where the user chooses. It holds watch progress, lists and preferences, never the server, user name, password or playlist URL. The app does not upload it.
- "Sync with the phone" runs only while its QR code is on screen, for 10 minutes at most. The PC answers on the local network to a phone that scans the code. Watch progress, lists and preferences go directly between both devices, encrypted with a one-time code, never the server, user name, password or playlist URL. No developer server is involved. Windows may ask for network access.
- Programme reminders are stored locally and need no server.
- runFullTrust is required because playback uses the Win32 media_kit/libmpv engine and credentials use the Windows Credential Manager.
- Some providers only offer plain HTTP; the app allows the user to configure such a server. Traffic goes directly to the server the user chose.

Privacy policy: https://github.com/glinbor-studio/streamore/blob/main/docs/PRIVACY.md

Contact: GitHub → Security tab → Report a vulnerability, https://github.com/glinbor-studio/streamore.
```

Fuente canónica en el repo: `docs/CERTIFICATION_NOTES.md` (actualizar la línea de privacidad si se cambia la URL).

## 4. Justificación corta de `runFullTrust`

El campo de Partner Center es corto; esta versión cabe:

```text
Required to load the bundled native libmpv/media_kit DLLs for playback and to store user credentials in Windows Credential Manager. No remote code, services, drivers or admin elevation; only user-selected URLs are played.
```

Versión aún más corta, por si el formulario limita más:

```text
Needed for the bundled native libmpv playback DLLs and local credential storage via Windows Credential Manager. Only user-selected URLs are opened; no remote code or elevation.
```

---

## 5. Textos del listing listos para pegar

### 5.1 Español (España)

**Descripción corta**
```text
Reproductor de canales en directo, películas y series (IPTV) para tu propio servidor Xtream o lista M3U. Con guía de programación, copia de seguridad y sin anuncios ni telemetría. No incluye canales. Pruébalo sin cuenta con el Modo demo.
```

**Descripción**
```text
Streamore es un reproductor de películas, series y canales en directo (IPTV) que usa el catálogo de tu propio proveedor. No incluye, aloja ni recomienda contenido: tú conectas tu servidor Xtream o tu lista M3U.

Mira qué echan en todos los canales, hora a hora, y pide un aviso cuando empiece un programa. Cambia de canal sin salir del reproductor y sigue las películas y series donde las dejaste. Organiza lo que quieres ver en Mi lista, con tus propias carpetas.

Empieza una película en el PC y síguela en el móvil: escanea un código QR y tu progreso, tus listas y tus favoritos pasan de un aparato a otro. También puedes guardar una copia en un archivo. Tu servidor y tu contraseña nunca van en esos datos.

¿Quieres probarlo antes? Abre el Modo demo: es un catálogo ficticio en el que cada vídeo reproduce una película abierta de la Blender Foundation.

Tus datos de acceso se guardan solo en tu dispositivo, con el almacenamiento seguro de Windows, y solo se envían al servidor que tú indicas. Sin telemetría, anuncios ni compras.
```

**Características**
```text
Películas, series y canales en directo (IPTV) de tu propio proveedor
Servidor Xtream o lista M3U
Guía de programación de todos los canales, hora a hora
Recordatorios de programas con la app abierta
Cambio de canal y lista de canales sin salir del reproductor
Sigue viendo donde lo dejaste
Mi lista con tus propias carpetas
Descargas para ver sin conexión
Sincronización con el móvil mediante un código QR
Copia de seguridad para cambiar de dispositivo
Teclas multimedia y atajos de teclado
Modo demo sin cuenta
Sin telemetría, anuncios ni compras
No incluye canales ni credenciales
```

### 5.2 English (United States)

**Short description**
```text
Player for live channels, movies and series (IPTV) from your own Xtream server or M3U playlist. Programme guide, backup, no ads and no telemetry. No channels included. Try it without an account in Demo Mode.
```

**Description**
```text
Streamore is a player for movies, series and live channels (IPTV) that uses the catalog of your own provider. It does not include, host or recommend any content: you connect your Xtream server or M3U playlist.

See what is on every channel, hour by hour, and ask for a reminder when a programme starts. Change channel without leaving the player, and resume movies and series where you left off. Keep what you want to watch in My list, with your own folders.

Start a film on the PC and carry on with it on your phone: scan a QR code and your progress, lists and favourites move from one device to the other. You can also save a copy to a file. Your server and password are never part of that data.

Want to try it first? Open Demo Mode: a fictional catalog where every video plays an open film from the Blender Foundation.

Your sign-in details are stored only on your device, with Windows secure storage, and are sent only to the server you choose. No telemetry, ads or purchases. The interface is in Spanish.
```

**Product features**
```text
Movies, series and live channels (IPTV) from your own provider
Xtream server or M3U playlist
Programme guide for every channel, hour by hour
Programme reminders while the app is open
Channel zapping and channel list inside the player
Resume where you left off
My list with your own folders
Downloads to watch offline
Sync with your phone by scanning a QR code
Backup to change devices
Media keys and keyboard shortcuts
Demo Mode with no account
No telemetry, ads or purchases
No channels or credentials included
```

### 5.3 Notas de versión

Se reescriben en cada envío, con lo que cambia desde la última versión que está en la Store. Estas son las de la 0.15, desde la 0.13:

**English (United States)**
```text
- Move your progress and lists between the PC and your phone with a QR code.
- Set a reminder from the guide in the player, without leaving the channel.
- The window opens the way you left it and responds to the media keys.
- New keyboard shortcuts, all listed in Help.
- Fixed: two loading spinners at once, and episode arrows with no more episodes.
```

**Español (España)**
```text
- Pasa tu progreso y tus listas entre el PC y el móvil con un código QR.
- Pon un recordatorio desde la guía del reproductor, sin dejar de ver el canal.
- La ventana se abre como la dejaste y responde a las teclas multimedia.
- Nuevos atajos de teclado, todos en Ayuda.
- Corregido: dos ruedas de carga a la vez y flechas sin más episodios.
```

---

## 6. Problemas ya encontrados y solución

| Síntoma | Causa | Solución |
|---|---|---|
| *"La URL de privacidad no es una URL válida"* | Partner Center rechaza `raw.githubusercontent.com` (`text/plain`); además había un espacio delante. | Usar `https://github.com/glinbor-studio/streamore/blob/main/docs/PRIVACY.md` (`text/html`), sin espacios. |
| Captura rechazada por tamaño | Mide menos de 1366 × 768. | Usar las de `docs/screenshots/store/`. |
| `flutter run -d windows` falla con *"An Application Control policy…"* | Smart App Control está `On`; el `.exe`/`setup.exe` sin firmar se bloquea. | **No desactivar SAC.** Seguir `docs/WINDOWS_QA.md`: VM desechable para el día a día y paquete firmado de Store para preproducción. |
| Login 403 con el proveedor | El servidor bloqueaba el User-Agent `IPTVSmartersPlayer`. | User-Agent `okhttp/4.12.0` en `lib/shared/user_agent_client.dart` (PR #27). |
| Campo de `runFullTrust` demasiado corto | El texto completo se cortaba en "configures". | Usar la versión corta del §4. |
| IARC pide preguntas nuevas | Cuestionario actualizado a 10.4. | Responder el bloque *Contenido en línea*; "descargado = No" y "en línea = Sí" no se contradicen. |

---

## 7. Después de la certificación

1. Instalar Streamore desde la Store en el PC.
2. Comprobar **Demo Mode**: catálogo ficticio y reproducción de un vídeo de Blender Foundation.
3. Comprobar **login real** con el servidor del usuario (credenciales introducidas a mano; **no documentarlas aquí**).
4. Comprobar reproducción de **un canal en vivo**. Películas/series pueden salir vacías si la licencia del proveedor tiene `portal_vod: no` / `portal_series: no`: no es un fallo de la app.
5. La actualización llega sola a quien ya la tenga, porque la identidad del paquete no cambia.

### Notas de git

- `main` protegida: cualquier cambio (incluido este documento) debe entrar por PR con los checks `render`, `verify`, `build-android`, `build-windows`.
- No hacer `git add .`: quedan sin seguimiento `nul`, `reports/`, `research_notes/` y `test/manual/`. Son helpers y notas locales; **no subirlos**.

# Guía de envío a Microsoft Store — Streamore

Manual operativo para preparar y enviar Streamore a Microsoft Store **sin comprar certificado**: se sube el MSIX sin firmar y Microsoft lo re-firma gratis.

> Estado actual: **Submission 1 publicada** con la release `v0.7.2` (paquete `0.7.2.0`). La siguiente actualización es `v0.7.3` (paquete `0.7.3.0`), ya construida y verificada; el MSIX sigue siendo `NotSigned` y Microsoft lo firma al certificar.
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
| Release publicada | `v0.7.2` (paquete `0.7.2.0`). Siguiente actualización: `v0.7.3` (paquete `0.7.3.0`). No `v1.0.0`. |
| Idiomas del listing | Inglés obligatorio; español opcional (España). Notas de certificación **siempre en inglés**. |
| Telemetría | Ninguna. Solo log local saneado en Debug Console. |
| M3U | Fuera de estos envíos; queda en `stash@{0}` para `v0.7.4` (`v0.7.2` y `v0.7.3` ya usados). |

### Verificación previa al envío

```powershell
flutter analyze --fatal-infos
flutter test                       # 102 passed, 2 skipped
git tag -a v0.7.3 -m "Streamore v0.7.3"
git push origin v0.7.3
```

El workflow de release genera APKs, `portable.zip`, `setup.exe` y el artifact `msix-store`. El APK está firmado con el keystore de release restaurado desde secretos y se verifica el digest del certificado (`EXPECTED_CERT_SHA256`).

También puede lanzarse a mano desde **Actions → Release → Run workflow**, indicando en `tag` el tag ya existente (por ejemplo `v0.7.3`). El workflow compila ese tag y publica la release con ese mismo nombre; al pushear un tag `v*` sigue ejecutándose automáticamente.

Descarga del paquete a subir:

```powershell
gh run download <run-id> -n msix-store -D "C:/Users/guill/AppData/Local/Temp/streamora-release-v0.7.3"
```

Comprobar que está sin firmar:

```powershell
Get-AuthenticodeSignature "C:\Users\guill\AppData\Local\Temp\streamora-release-v0.7.3\streamore-windows-0.7.3.0.msix" | Select-Object Status
# Debe devolver: NotSigned
```

`msix/pack.ps1` convierte `vX.Y.Z` en `X.Y.Z.0` (de ahí `0.7.3.0`). El paquete descargado y verificado tiene SHA256 `1218BA43BBD243F4585C4299C9D99626B82E43CA48244C2C466C0EE02B432885`.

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
- Contenido en línea: **Sí**. Servidor Xtream del usuario + vídeos abiertos de Blender Foundation en Demo Mode. El desarrollador no aloja, selecciona ni se beneficia de ese contenido.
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
   C:\Users\guill\AppData\Local\Temp\streamora-release-v0.7.3\streamore-windows-0.7.3.0.msix
   ```
2. El aviso de Visual Studio es irrelevante: el MSIX se genera con `makeappx`, no desde Visual Studio.
3. Resultado esperado: versión `0.7.3.0`, arquitectura `X64`, publisher `CN=25A4B3FF-...`, `Windows.Desktop min version 10.0.17763.0`.
4. Si muestra `Unsigned` / `Not signed`, es correcto: Microsoft lo re-firma tras la certificación.
5. En **Device family availability**, marcar **solo `Windows 10/11 Desktop`**. Desmarcar Mobile, Xbox, Team, Mixed Reality, Windows 8/8.1 y Phone. El `1` en la fila es el rango de prioridad, no un error.

### 2.6 Descripciones de Store

Añadir inglés (obligatorio) y español (opcional). El título de la app sigue siendo `Streamore` en ambos; el título corto del listing es `Streamore IPTV`.

Campos por idioma: descripción, notas de versión (**usar §5.3** en esta actualización), características (≤20 viñetas), capturas (≥1), descripción corta (≤270 caracteres recomendados), título corto, título de la voz, palabras clave (≤7, ≤40 caracteres cada una, ≤21 palabras en total), copyright, términos adicionales (vacío) y "Desarrollado por".

**Palabras clave usadas (ES):** `IPTV`, `IPTV player`, `live TV channels`, `reproductor IPTV`, `canales en vivo`, `TV en directo`, `reproductor de television` (16 palabras, ≤40 caracteres cada una).
**Palabras clave usadas (EN):** las mismas, o `IPTV`, `IPTV player`, `live TV channels`, `video player`, `media player`, `Xtream`, `OTT` si la ficha en inglés ya usa esos términos.

Regla de keywords: `IPTV` suelto es un término técnico legítimo porque la app reproduce canales en vivo del servidor que configura el usuario. **Nunca** `IPTV gratis`, `canales gratis`, `televisión gratis`, `ver TV sin pagar`, `piracy`, `crack`. Evitar también "free TV" y marcas de terceros (por ejemplo Stremio o nombres de proveedores). No anunciar M3U, EPG ni debrid mientras no estén implementados.

**Copyright:** `© 2026 Guillermo Linares Borrego`. **Desarrollado por:** `Glinbor10` (o el nombre legal).

#### Capturas de pantalla

Partner Center exige **PNG de 1366 × 768 o mayor**. El test del repo genera 1280 × 800, que no sirve. Se generó una copia local con el tamaño correcto:

```powershell
cp test/screenshots/screenshots_test.dart test/manual/store_screenshots_test.dart
# cambiar _suite('windows', const Size(1280, 800), 1) por Size(1366, 768)
$env:SCREENSHOTS_DIR = "C:/Users/guill/AppData/Local/Temp/streamora-store-screens-v0.7.3"
flutter test test/manual/store_screenshots_test.dart
```

Las capturas `v0.7.3` ya están generadas en `C:\Users\guill\AppData\Local\Temp\streamora-store-screens-v0.7.3\`. Subir solo `windows-2-movies.png`, `windows-3-movie-detail.png`, `windows-5-series.png` y `windows-6-live.png` (1366 × 768). **No subir las `android-*.png`** en el listing de Windows.

#### Logotipos de Store

Generados desde `assets/brand/icon-1024.png` con `System.Drawing` (azul marino `#0A1128`, cian `#3DD6F5`, icono real y texto *Streamore — Your server. Your player.*), en `C:\Users\guill\AppData\Local\Temp\streamora-store-art`:

| Campo | Archivo | Tamaño | Obligatoriedad |
|---|---|---|---|
| Arte de póster 9:16 | `poster-9x16.png` | 1440 × 2160 | Recomendado; imagen principal en Windows 10/11. Solo es "necesario para Xbox" si distribuyes en Xbox. |
| Arte de caja 1:1 | `box-1x1.png` | 2160 × 2160 | Opcional. |
| Icono de la aplicación 1:1 | `icon-300.png`, `icon-150.png`, `icon-71.png` | 300/150/71 | Opcional; por defecto se usa el icono del paquete. |
| Arte de superhéroe 16:9 | — | — | Solo con tráiler. Sin tráiler, dejar vacío. |
| Imágenes de Xbox | — | — | Vacías: no distribuimos para Xbox. |

### 2.6.1 Posicionamiento para quien busque «IPTV»

Aplicar en la actualización `v0.7.3`: Partner Center → **Start an update** → ficha de cada idioma. Esta vez cambia el paquete (`0.7.3.0`), además de los metadatos.

| Campo | Valor recomendado |
|---|---|
| Título corto (≤50) | `Streamore IPTV` (visible sobre todo en Xbox). |
| Título de ordenación (≤255) | `Streamore IPTV player`. |
| Descripción corta | «Streamore reproduce películas, series y canales en vivo (IPTV) con el proveedor que tú configures. No incluye canales, credenciales ni listas M3U. Demo Mode para probarlo sin iniciar sesión.» |
| Descripción | Empezar con «Streamore es un reproductor de películas, series y canales en vivo (IPTV) que usa el catálogo de tu propio proveedor. No incluye contenido, credenciales ni listas M3U: tú decides qué servicio conectar.» El resto del texto del §5.1 sigue siendo válido. |
| Características | Añadir `Reproductor de películas, series y canales en vivo (IPTV)` y `Usa tu propio proveedor: no incluye canales ni credenciales`. |
| Keywords | Las 7 del bloque anterior, en la sección **Información adicional** de cada idioma. |

No renombrar la app: cambiar el nombre reservado de una app publicada obligaría a cambiar también el manifiesto del paquete. Para `v0.7.3` se sube el MSIX `0.7.3.0` junto con los metadatos; **no reutilizar** el de `v0.7.2`. En **Notas para certificación** añadir: `Unwatched episode previews are blurred locally to avoid spoilers; no additional data is stored or transmitted.`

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
2. Click Demo Mode on the sign-in screen.
3. A fictional catalog is shown (fictional titles and generated artwork). Every item plays an open film from the Blender Foundation (CC BY) as a placeholder.

The app only connects to an Xtream server explicitly entered by the user. No server address, username or password is shipped with the package, and no credentials are included in the submission.

- No in-app purchases, subscriptions, ads, analytics or telemetry.
- No user accounts are created by the developer.
- Xtream credentials are stored locally with the platform secure storage (Windows Credential Manager / DPAPI) and are never logged or sent to a developer-operated server.
- Watch progress is stored locally and contains no playback URLs or credentials.
- Unwatched episode previews are blurred locally to avoid spoilers; no additional data is stored or transmitted.
- runFullTrust is required because playback uses the Win32 media_kit/libmpv engine and credentials use the Windows Credential Manager.
- Some Xtream providers only offer plain HTTP; the app allows the user to configure such a server. Traffic goes directly to the server the user chose.

Privacy policy: https://github.com/glinbor-studio/streamore/blob/main/docs/PRIVACY.md

Contact: GitHub → Security tab → Report a vulnerability, https://github.com/glinbor-studio/streamore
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
Streamore es un reproductor de vídeo que conecta con el servidor Xtream que tú indicas. Explora canales en directo, películas y series con credenciales guardadas solo en tu dispositivo. Prueba el Demo Mode sin cuenta.
```

**Descripción**
```text
Streamore es un reproductor de vídeo de propósito general con una interfaz inspirada en las plataformas de streaming. Streamore no ofrece, aloja ni recomienda ningún contenido: eres tú quien conecta tu propio servidor compatible con Xtream con tus credenciales.

Después de iniciar sesión puedes explorar canales en directo, películas y series, buscar títulos, consultar los detalles y retomar la reproducción donde la dejaste.

¿Quieres probarlo sin credenciales? Abre el Demo Mode: verás un catálogo ficticio con títulos y carátulas generados, y cada vídeo reproduce una película abierta de la Blender Foundation (Sintel, Elephants Dream y Tears of Steel).

Tus datos se quedan en tu dispositivo: la dirección del servidor, el usuario y la contraseña se guardan con el almacenamiento seguro de Windows y solo se envían al servidor que hayas indicado. No hay telemetría, anuncios, compras integradas ni cuenta creada por el desarrollador.
```

**Características**
```text
Reproductor de vídeo con interfaz de cuadrícula estilo Netflix
Conecta tu propio servidor compatible con Xtream
Canales en directo, películas y series en un solo lugar
Demo Mode sin necesidad de cuenta ni credenciales
Credenciales guardadas solo en tu dispositivo (Windows Credential Manager)
Progreso de reproducción guardado localmente
Sin telemetría, anuncios ni compras integradas
Diseñado para Windows 10 y 11 (x64)
```

### 5.2 English (United States)

**Short description**
```text
Streamore is a video player that connects to the Xtream server you configure. Browse live channels, movies and series with credentials stored only on your device. Try Demo Mode.
```

**Description**
```text
Streamore is a general-purpose video player with an interface inspired by streaming platforms. Streamore does not provide, host or recommend any content: you connect your own Xtream-compatible server with your credentials.

After signing in you can browse live channels, movies and series, search titles, open details and resume playback where you left off.

Want to try it without credentials? Open Demo Mode: a fictional catalog with generated titles and artwork, where every item plays an open film from the Blender Foundation (Sintel, Elephants Dream and Tears of Steel).

Your data stays on your device: the server URL, username and password are stored using Windows secure storage and are sent only to the server you chose. No telemetry, no ads, no in-app purchases and no account created by the developer.
```

**Product features**
```text
Netflix-style grid interface for your media library
Connect your own Xtream-compatible server
Live channels, movies and series in one place
Demo Mode with no account or credentials required
Credentials stored locally in Windows Credential Manager
Watch progress saved on your device
No telemetry, advertising or in-app purchases
Built for Windows 10/11 (x64)
```

### 5.3 Notas de versión para `v0.7.3`

**English (United States)**
```text
Episode buttons now name the next/previous episode and auto-hide during playback. Continue watching is split between movies and series, and resuming a series keeps its details screen one step back. Unwatched episodes hide their still and synopsis to avoid spoilers. The My list layout and dark theme were polished. No telemetry.
```

**Español (España)**
```text
Los botones de episodios indican a qué episodio vas y se ocultan al reproducir. Continue watching está separado entre películas y series, y al reanudar una serie vuelves a su ficha. Los episodios no vistos ocultan imagen y sinopsis. Corregida la biblioteca «My list» y renovada la paleta oscura. Sin telemetría.
```

---

## 6. Problemas ya encontrados y solución

| Síntoma | Causa | Solución |
|---|---|---|
| *"La URL de privacidad no es una URL válida"* | Partner Center rechaza `raw.githubusercontent.com` (`text/plain`); además había un espacio delante. | Usar `https://github.com/glinbor-studio/streamore/blob/main/docs/PRIVACY.md` (`text/html`), sin espacios. |
| Captura rechazada por tamaño | El test genera 1280 × 800. | Copia local del test con `Size(1366, 768)`. |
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
5. `v0.7.3` incluye la barra de episodios con destino visible, `Continue watching` separado por tipo, antiespoilers locales y la paleta oscura; las capturas y notas ya reflejan esos cambios. Si se decide seguir con M3U: recuperar `stash@{0}`, revisarlo, actualizar `docs/PRIVACY.md` y `docs/CERTIFICATION_NOTES.md`, y crear PR aparte para `v0.7.4`. La actualización llega como automática porque la identidad del paquete no cambia.

### Notas de git

- `main` protegida: cualquier cambio (incluido este documento) debe entrar por PR con los checks `render`, `verify`, `build-android`, `build-windows`.
- No hacer `git add .`: quedan sin seguimiento `nul`, `reports/`, `research_notes/` y `test/manual/`. Son helpers y notas locales; **no subirlos**.

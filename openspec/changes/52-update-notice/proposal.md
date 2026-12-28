# 52-update-notice: propuesta

Implementa la #180 [Feature] Aviso de actualización disponible
desde GitHub Releases.

## Qué

- Al entrar, si hay una versión estable más nueva publicada en
  GitHub, un diálogo avisa con la versión y las novedades de las
  notas de la release, con Actualizar / Más tarde / No.
- «Más tarde» reavisa en la siguiente apertura; «No» silencia esa
  versión y solo se reavisa si sale una aún más nueva.
- Entrada fija «Actualizaciones» en el menú de Cuenta (móvil) y
  en el rail junto a Cerrar sesión (Windows/TV), con punto de
  aviso si hay una pendiente. Dentro: versión instalada, última
  disponible, novedades y Actualizar o Buscar ahora.
- Móvil Android descarga el APK de su arquitectura y abre el
  instalador del sistema; Windows descarga el instalador con
  progreso y lo abre; en TV el aviso enseña el código Downloader
  4392890 sin descarga directa.
- La comprobación va contra la última release estable de GitHub,
  sin token, con caché diaria y silencio sin conexión. Nunca
  bloquea el arranque ni envía datos del usuario o de su cuenta.
- Canal `store` (Microsoft Store) y canal `prueba` (APK de PR)
  nunca avisan.

## Cómo

- Cada build graba su versión y canal con dart-defines
  (`STREAMORE_VERSION`, `STREAMORE_CHANNEL`): el workflow de
  release pone la versión del tag con canal `github` en el APK y
  el instalador de Windows y canal `store` en el MSIX; el de PR
  pone canal `prueba`. Sin defines (desarrollo local) no se avisa.
- Feature nueva `lib/features/updates` con capas domain/data/
  presentation: comparación de versiones y reglas de aviso puras,
  repositorio de la API de GitHub, estado en shared preferences
  (caché, última comprobación y versión silenciada) y descarga e
  instalación por plataforma.
- Android abre el instalador con un canal de métodos propio
  (FileProvider + permiso de instalar apps); si el sistema aún no
  permite instalar desde Streamore, se abre ese ajuste y el
  usuario vuelve a tocar Actualizar.

## Fuera de alcance

- Actualización silenciosa o automática, forzar la actualización
  y avisar de prereleases.
- Google Play u otras tiendas.

# Política de privacidad — Streamore

**Última actualización:** 2026-12-30

Streamore es un reproductor OTT genérico desarrollado por Guillermo Linares Borrego («el desarrollador»). Esta política describe qué datos manejan las apps de Windows y Android.

## Datos recopilados por el desarrollador

Ninguno. La app **no contiene telemetría, analítica, identificadores publicitarios, informes de fallos, estadísticas de uso, cuentas creadas por nosotros ni compras integradas**. El desarrollador no opera ningún servidor que reciba tus datos.

## Datos que aportas

Si decides conectar tu propio proveedor, introduces la **URL del servidor, el usuario y la contraseña** (Xtream) o la **URL de tu lista M3U** y, opcionalmente, la de tu guía EPG. Estos valores:

- se guardan **solo en tu dispositivo** mediante el almacenamiento seguro del sistema (Windows Credential Manager / DPAPI en Windows, preferencias cifradas en Android);
- se usan únicamente para autenticarte contra **el servidor que indicaste** o descargar **la lista que indicaste**, y para pedir el catálogo y las emisiones que seleccionas;
- nunca se registran ni se envían a un servidor del desarrollador (no existe);
- puedes eliminarlos en cualquier momento borrando tus credenciales en la app o desinstalándola.

El **Modo demo** no requiere cuenta ni guarda credenciales.

## Datos guardados localmente

- **Progreso de reproducción** (identificador del contenido, posición y fecha): se guarda en las preferencias locales de la app. No contiene credenciales ni URLs de reproducción.
- **Marcadores de visto** (solo identificadores locales, por ejemplo `episode:42`): se guardan en las preferencias locales para mostrar qué películas y episodios has terminado. No contienen título, URL ni credencial y se eliminan al cerrar sesión.
- **Mi lista** guarda las películas y series que añades, organizadas en las carpetas integradas de Películas y Series y en las carpetas que crees. Solo se conservan identificadores locales, nombres de carpetas y fechas; los títulos y las carátulas se leen del catálogo al abrir la lista. La lista se elimina al cerrar sesión.
- **Catálogo guardado** (solo con cuentas Xtream): los nombres de categorías, canales, películas y series, sus identificadores, sinopsis y direcciones de carátulas se guardan en el almacenamiento privado de la app para mostrarlos al abrirla. No contiene tu usuario, tu contraseña ni direcciones de reproducción, y se elimina al cerrar sesión.
- **Recordatorios de programas**: el canal, el título y la hora de los programas que pides recordar, y un identificador de tu cuenta del que no se pueden leer tu usuario ni tu servidor. En Android se programan como avisos del propio sistema, sin pasar por ningún servidor. Se eliminan al quitarlos, cuando empieza el programa o al cerrar sesión.
- **Preferencia de ajuste de vídeo** (llenar la pantalla o mostrar la imagen completa): se guarda en las preferencias locales. No contiene datos de cuenta, contenido ni red.
- El reproductor y la caché de imágenes pueden guardar datos multimedia localmente para acelerar la reproducción.

Todo esto permanece en tu dispositivo y se elimina al desinstalar la app.

## Añadir la cuenta con el móvil

En una tele puedes pulsar «Usar el móvil» para escribir los datos de tu cuenta en el teléfono. Mientras se muestra el código QR, la tele abre una página en tu red de casa. Se cierra al recibir la cuenta, al salir de esa pantalla o a los 10 minutos.

Los datos van **directos del móvil a la tele**, sin pasar por ningún servidor del desarrollador. Se envían cifrados con el código que muestra la tele, que sirve una sola vez. La página se carga por HTTP, sin el candado del navegador, así que úsala solo en una red de confianza.

## Sincronizar con el móvil

En una tele o en un PC puedes pulsar «Mostrar el código» para pasar datos entre ese aparato y tu móvil. Mientras se muestra el código QR, el aparato responde en tu red de casa. Se cierra al terminar, al salir de esa pantalla o a los 10 minutos.

Los dos aparatos se envían tu progreso (con los nombres de lo que estás viendo), los marcadores de visto, Mi lista, los canales favoritos y recientes, las categorías ocultas y el ajuste de vídeo. También va el identificador de tu cuenta del que no se pueden leer tu usuario ni tu servidor, para comprobar que es la misma en los dos. No se envían tu servidor, tu usuario, tu contraseña, la URL de tu lista ni las descargas.

Los datos van **directos de un aparato a otro**, sin pasar por ningún servidor del desarrollador, y cifrados con el código del QR, que sirve una sola vez. La página que abre la cámara se carga por HTTP, sin el candado del navegador, así que úsalo solo en una red de confianza.

## Copia de seguridad

Si pulsas «Exportar», la app crea un archivo **donde tú elijas**. Contiene tu progreso (con los nombres de lo que estás viendo), los marcadores de visto, Mi lista, los canales favoritos y recientes, las categorías ocultas y el ajuste de vídeo. También lleva la fecha y un identificador de tu cuenta del que no se pueden leer tu usuario ni tu servidor.

No contiene tu servidor, tu usuario, tu contraseña, la URL de tu lista ni las descargas. El archivo **no está cifrado**: quien lo abra puede ver qué estás viendo. La app no lo envía a ningún sitio y no se borra al cerrar sesión ni al desinstalarla; eliminarlo depende de ti.

## Acceso a red

La app solo se comunica con:

1. el servidor Xtream o la lista M3U y guía EPG **que tú** configuraste, y las direcciones de imágenes y vídeos que estos indiquen;
2. las URLs públicas que usa el Modo demo (películas abiertas de Blender Foundation);
3. **TMDB** (`api.themoviedb.org`), para pedir la lista semanal de tendencias. La app no le envía tu cuenta, tu catálogo ni lo que ves: la comparación con tu catálogo se hace en tu dispositivo, y
4. **GitHub** (`api.github.com` y sus descargas), para comprobar si hay una versión nueva y descargarla. Las versiones de Microsoft Store y de la tienda de Amazon no lo hacen.

Como en cualquier conexión a internet, esos servicios reciben tu dirección IP.

Además, una tele o un PC responde a tu móvil dentro de tu red de casa mientras muestra el código QR de «Usar el móvil» (solo en la tele) o de «Sincronizar con el móvil».

Algunos proveedores solo ofrecen HTTP sin cifrar. Si configuras ese tipo de servidor o lista, el tráfico hacia él no está cifrado. El desarrollador no intercepta, registra ni inspecciona ese tráfico.

## Componentes de terceros

La reproducción usa [media_kit](https://github.com/media-kit/media-kit) con libmpv (LGPL-2.1+). El Modo demo reproduce películas abiertas de [Blender Foundation](https://www.blender.org/about/projects/) (CC BY). Sus respectivos términos se aplican a esos componentes.

## Tus opciones

- Usa el **Modo demo** en lugar de iniciar sesión.
- Borra tus credenciales en la app o desinstálala para eliminar todos los datos guardados localmente.

## Contacto

Para preguntas sobre privacidad, contacta con el desarrollador de forma privada mediante **GitHub → pestaña Security → Report a vulnerability** en <https://github.com/glinbor-studio/streamore>.

## Cambios

Las actualizaciones de esta política se publicarán en esta misma URL.

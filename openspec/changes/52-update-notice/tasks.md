# Tareas

- [x] OpenSpec 52 a partir de la #180 [Feature] Aviso de
      actualización disponible desde GitHub Releases.
- [x] Tests primero de la lógica pura: comparación de versiones,
      reglas Actualizar/Más tarde/No, canal store/prueba sin
      aviso, selección de asset por plataforma y limpieza de las
      notas de la release.
- [x] Dominio y datos: versión/canal del build, repositorio de
      GitHub Releases, caché diaria y versión silenciada en
      shared preferences, con tests.
- [x] Diálogo de aviso y pantalla de Actualizaciones con la
      estética de la app, entrada en Cuenta y en el rail con
      punto de aviso, foco con mando en TV.
- [x] Descarga e instalación: APK por arquitectura con
      instalador del sistema en Android, instalador con progreso
      en Windows, código Downloader en TV.
- [ ] Workflows: versión del tag y canal en release (github /
      store) y canal prueba en el APK de PR.
- [x] `flutter analyze --fatal-infos` y `flutter test` en verde.
- [ ] PR con capturas antes/después y APK de prueba compilado
      como v0.10.0 canal github; sin mergear hasta revisión y
      sin release.

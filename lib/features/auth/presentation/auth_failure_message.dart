import 'package:streamora/features/auth/domain/auth_failure.dart';

/// Explains [type] to the user.
String authFailureMessage(AuthFailureType type) => switch (type) {
  AuthFailureType.invalidUrl => 'La dirección del servidor no es válida.',
  AuthFailureType.network =>
    'No se pudo conectar con el servidor. '
        'Comprueba tu conexión e inténtalo de nuevo.',
  AuthFailureType.unauthorized => 'Usuario o contraseña incorrectos.',
  AuthFailureType.expiredAccount =>
    'Esta cuenta ha caducado o está desactivada.',
  AuthFailureType.serverError =>
    'El proveedor devolvió un error. Inténtalo más tarde.',
  AuthFailureType.blockedNetwork =>
    'Este proveedor está bloqueado desde tu red actual.',
  AuthFailureType.invalidPlaylist =>
    'Esa dirección no devuelve una lista M3U válida.',
  AuthFailureType.emptyPlaylist =>
    'La lista no contiene canales ni películas reproducibles.',
  AuthFailureType.playlistTooLarge =>
    'La lista es demasiado grande para cargarla.',
  AuthFailureType.unknown => 'Se produjo un error. Inténtalo de nuevo.',
};

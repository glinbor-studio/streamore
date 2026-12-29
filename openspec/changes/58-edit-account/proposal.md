# 58-edit-account: propuesta

Primera parte de la #170 [Feature] Varias cuentas.

## Qué

- «Editar cuenta» en el menú de Cuenta (móvil) y en el rail
  (Windows/TV): cambia servidor, usuario y contraseña, o las URL de
  una lista M3U.
- Progreso, vistos, Mi lista, favoritos, recientes y descargas se
  conservan. Antes había que cerrar sesión, que lo borra todo.
- Los datos nuevos se comprueban antes de guardarlos: si el proveedor
  los rechaza, la cuenta sigue como estaba.
- El Modo demo no tiene cuenta que editar.

## Cómo

- Reutiliza el formulario de acceso, relleno con los datos actuales.
- Lo que se guarda con una clave derivada de la dirección (categorías
  ocultas y recordatorios) pasa a la clave nueva. El catálogo guardado
  de la clave antigua se borra y se descarga de nuevo.

## Fuera de alcance

- Guardar varias cuentas y cambiar entre ellas (resto de la #170).
- Detectar si la dirección nueva es de otro proveedor: los datos van
  por id de título y no coincidirían. El formulario lo avisa.

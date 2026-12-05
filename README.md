# Brote

**Brote** es una aplicación móvil para organizar el cuidado de plantas de interior. Permite guardar fichas de plantas, consultar cuándo revisar el riego y llevar un historial de riegos y observaciones.

## Funcionalidades

- Registro e inicio de sesión local; las contraseñas se guardan con PBKDF2-HMAC-SHA256 y una sal única.
- Fichas de plantas con nombre, especie, ubicación, luz, frecuencia de riego, notas y fotografía.
- Vista de detalle para consultar la ficha completa antes de decidir si editarla o registrar un riego.
- Altas, consultas, edición y eliminación persistentes en SQLite.
- Registro y eliminación de riegos, podas, abonos, trasplantes y observaciones.
- Búsqueda, filtro de plantas que necesitan agua, acciones táctiles y navegación adaptada a móvil y tablet.
- Los datos y las fotos permanecen en el dispositivo. No se requiere cuenta externa ni conexión a un servicio.
- Las cuentas se crean junto con sus plantas de ejemplo en una sola transacción; cada riego y su entrada de bitácora también se guardan juntos.
- Las fotos se pueden reemplazar o quitar. Las fotos temporales se limpian al cancelar el formulario y las fotos persistidas al quitar o borrar una planta.

## Datos y privacidad

El inicio de sesión es local: no crea una cuenta en internet ni sincroniza datos entre dispositivos. Las contraseñas se derivan con PBKDF2-HMAC-SHA256 y una sal única; la base de datos y el resto de la información no están cifrados como un sistema de almacenamiento seguro. Cualquier persona con acceso al dispositivo o al perfil del navegador podría acceder a los datos locales.

Brote no incluye copia de seguridad ni recuperación de cuenta. Borrar los datos de la aplicación o del navegador puede eliminar el jardín. La frecuencia de riego es una orientación configurable y no sustituye la revisión de la tierra y las necesidades reales de cada planta.

## Ejecutar

Requiere Flutter estable y Dart incluidos en el SDK.

```sh
flutter pub get
flutter run
```

En Windows también se puede ejecutar `flutter run -d windows`; la cámara se reemplaza por selección de una fotografía. En Android/iOS, **Añadir planta** abre la cámara. iOS solicita permiso con una explicación visible.

Para ver la aplicación en el navegador, ejecuta `flutter run -d edge` o `flutter run -d chrome`. La versión web también conserva sus datos en SQLite/WASM dentro de IndexedDB. El selector de archivos del navegador permite añadir fotos.

## Validar

```sh
flutter analyze
flutter test
```

La aplicación de producción está dirigida a Android e iOS. `sqflite_common_ffi` habilita el mismo esquema SQLite en Windows para desarrollo y pruebas.

La propuesta académica completa está en [PROPUESTA.md](PROPUESTA.md).

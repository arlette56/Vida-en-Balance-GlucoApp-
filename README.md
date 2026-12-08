# Vida en Balance (GlucoApp)

**Pequeños hábitos hacen grandes cambios en tu salud.**

Vida en Balance es una app Android hecha en Flutter para personas que viven con diabetes y quienes las acompañan. Permite registrar la glucosa, llevar el control de medicamentos y tomas, recibir recordatorios y consultar recomendaciones de alimentación.

<table align="center">
  <tr>
    <td align="center"><img src="vida_en_balance/screenshots/readme/01-splash.jpg" width="160" alt="Inicio de la app"><br><sub>Inicio de la app</sub></td>
    <td align="center"><img src="vida_en_balance/screenshots/readme/02-bienvenida.jpg" width="160" alt="Bienvenida"><br><sub>Bienvenida</sub></td>
    <td align="center"><img src="vida_en_balance/screenshots/readme/03-login.jpg" width="160" alt="Iniciar sesión"><br><sub>Iniciar sesión</sub></td>
    <td align="center"><img src="vida_en_balance/screenshots/readme/04-inicio.jpg" width="160" alt="Pantalla principal"><br><sub>Pantalla principal</sub></td>
    <td align="center"><img src="vida_en_balance/screenshots/readme/05-registrar-glucosa.jpg" width="160" alt="Registrar glucosa"><br><sub>Registrar glucosa</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="vida_en_balance/screenshots/readme/06-historial.jpg" width="160" alt="Historial"><br><sub>Historial</sub></td>
    <td align="center"><img src="vida_en_balance/screenshots/readme/07-recordatorios.jpg" width="160" alt="Recordatorios"><br><sub>Recordatorios</sub></td>
    <td align="center"><img src="vida_en_balance/screenshots/readme/08-alimentacion.jpg" width="160" alt="Alimentación"><br><sub>Alimentación</sub></td>
    <td align="center"><img src="vida_en_balance/screenshots/readme/09-motivacion.jpg" width="160" alt="Motivación"><br><sub>Motivación</sub></td>
    <td align="center"><img src="vida_en_balance/screenshots/readme/10-ajustes.jpg" width="160" alt="Ajustes"><br><sub>Ajustes</sub></td>
  </tr>
</table>

## Funciones

- **Registro de glucosa** por momento del día, con historial y rango objetivo configurable.
- **Medicamentos y tomas**: alta de medicamentos y registro de cada toma.
- **Recordatorios** con notificaciones locales (medicamento, glucosa, citas). La notificación solo muestra el tipo de recordatorio, nunca datos de salud.
- **Alimentación**: catálogo de alimentos y recomendaciones.
- **Tres roles**: *Cliente* (lleva su propio control), *Operador* (acompaña y registra) y *Administrador* (supervisa y administra medicamentos). El cliente comparte un código para vincular a quien lo acompaña.
- **Accesibilidad**: texto grande, lectura en voz alta y botón de emergencia que abre el marcador del teléfono.

## Descarga e instalación

La app se distribuye en dos lugares, con el mismo APK firmado:

| Plataforma | Enlace |
| --- | --- |
| **itch.io** | **https://arlette-christialy.itch.io/vida-en-balance** |
| **GitHub Releases** | **https://github.com/arlette56/vida_en_balance-GlucoApp-actualizado--3-/releases/latest** |

1. En el teléfono Android (7.0 o más nuevo), abre cualquiera de los dos enlaces y descarga `VidaEnBalance-v1.0.0.apk`.
2. Abre el archivo. Android pedirá permitir la instalación desde el navegador o el administrador de archivos que usaste; acéptalo solo para este archivo.
3. Instala, abre la app y crea una cuenta.

### Verificar que el APK es el original

Cada versión publica la huella **SHA-256** del archivo y del certificado de firma. Si alguien modificara el APK, el hash dejaría de coincidir.

```bash
# Windows (PowerShell)
certutil -hashfile VidaEnBalance-v1.0.0.apk SHA256
# Mac / Linux
shasum -a 256 VidaEnBalance-v1.0.0.apk
# Certificado de firma (apksigner viene en Android SDK / build-tools)
apksigner verify --print-certs VidaEnBalance-v1.0.0.apk
```

Huellas de la versión 1.0.0 (iguales en itch.io y en GitHub):

- **SHA-256 del APK:** `b8f7ebd104c7a227f3e805310a03c8bfb61040301184196ba76f458784ad227b`
- **SHA-256 del certificado de firma:** `66:D7:41:FE:B3:E9:75:D5:C1:71:44:E2:42:75:DC:AC:33:06:FA:E7:AE:87:E9:9F:17:26:C3:23:8E:38:65:57`

## Ficha técnica

| Campo | Valor |
| --- | --- |
| Nombre | Vida en Balance |
| Paquete (applicationId) | `com.vidaenbalance.glucoapp` |
| Versión | 1.0.0 (build 1) |
| Android mínimo | 7.0 Nougat (API 24) |
| compileSdk | 36 |
| Tipo de build | Release, firmado con keystore propio |
| Backend | Supabase (Auth + PostgreSQL con RLS) |

## Permisos

| Permiso | Para qué se usa |
| --- | --- |
| `INTERNET` | Iniciar sesión y guardar los datos en Supabase |
| `POST_NOTIFICATIONS` | Mostrar los recordatorios (Android 13+ lo pide al usuario) |
| `RECEIVE_BOOT_COMPLETED` | Volver a programar los recordatorios al reiniciar el teléfono |
| `SCHEDULE_EXACT_ALARM` | Avisar a la hora exacta de una toma; si no se concede, se usan avisos aproximados |

La app no pide ubicación, cámara, contactos, SMS, llamadas ni accesibilidad.

## Privacidad

- Los datos (perfil, glucosa, medicamentos, recordatorios y alimentación) se guardan en Supabase y cada tabla tiene seguridad por filas (RLS): cada cuenta solo ve sus datos y los de los clientes que la vincularon.
- La app no muestra publicidad ni comparte datos con terceros.
- El código solo incluye la llave **pública** de Supabase; ninguna llave secreta, contraseña ni keystore está en el repositorio.

## Compilar desde el código

Requisitos: Flutter 3.38 o más nuevo y Android SDK (se instala con Android Studio).

```bash
cd vida_en_balance
flutter pub get
flutter run                     # modo debug en un teléfono o emulador
```

Para una versión **release** firmada:

1. Crea un keystore:
   `keytool -genkey -v -keystore glucoapp-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias glucoapp`
2. Copia `android/key.properties.example` como `android/key.properties` y llena tus datos.
3. `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`

`key.properties` y los archivos `*.jks` están en `.gitignore` y **nunca** se suben al repositorio.

La base de datos se crea con `vida_en_balance/supabase/esquema.sql` (instrucciones en `vida_en_balance/GUIA_SUPABASE_Y_NOTIFICACIONES.md`).

## Equipo

- Ivon Monserrat Martínez Perales
- Arlette Christialy Campos Navarrete

Universidad Tecnológica del Norte de Guanajuato · Desarrollo de Aplicaciones Móviles · Unidad IV

# Vida en Balance · Supabase + notificaciones

## Qué cambió en `lib/`

| Archivo | Qué hace |
|---|---|
| `supabase_config.dart` (nuevo) | URL y llave de tu proyecto de Supabase |
| `database.dart` (nuevo) | Lee y guarda glucosas, medicamentos, tomas, recordatorios, alimentos y catálogo |
| `notifications.dart` (nuevo) | Programa las notificaciones de los recordatorios en el teléfono |
| `auth.dart` | Inicio de sesión y registro con Supabase Auth (ya no hay cuentas demo en memoria) |
| `state.dart` | Cada cambio se guarda en Supabase y reprograma las notificaciones |
| `main.dart` | Inicializa Supabase y las notificaciones; muestra un aviso si falla un guardado |
| `models.dart` | `GlucoseReading` ahora tiene `id`; `AppUser` ya no guarda contraseña |
| `views/ajustes_view.dart` | Botón **Probar notificación** (para la demo) |

Las demás pantallas no se tocaron.

---

## 1. Crear la base en Supabase

1. Entra a <https://supabase.com> → **New project**.
2. Ve a **SQL Editor → New query**, pega el contenido de `supabase/esquema.sql` y presiona **Run**.
   Se crean las tablas, la seguridad (RLS) y el catálogo de alimentos.
3. Ve a **Authentication → Sign In / Providers → Email** y **desactiva "Confirm email"**.
   (Si lo dejas activo, el registro pedirá confirmar el correo y la app no podrá crear el perfil.)
4. Ve a **Project Settings → API Keys** (o el botón **Connect**) y copia:
   - la **Project URL**
   - la **publishable key** (también llamada *anon key*)
5. Pégalas en `lib/supabase_config.dart`.

> Nunca pongas la *secret key* / *service_role* en la app.

## 2. Paquetes (`pubspec.yaml`)

Primero actualiza Flutter (las notificaciones piden Flutter 3.38 o más nuevo):

```bash
flutter upgrade
flutter pub add supabase_flutter flutter_local_notifications:^22.0.0 flutter_timezone:^5.0.0 timezone
```

`shared_preferences` y `crypto` ya no se usan; puedes quitarlos o dejarlos.

## 3. Android

### `android/app/src/main/AndroidManifest.xml`

Arriba, dentro de `<manifest>` (antes de `<application>`):

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" android:maxSdkVersion="32"/>
<uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
```

Dentro de `<application>` (junto a la `<activity>`):

```xml
<receiver android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
<receiver android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
    <intent-filter>
        <action android:name="android.intent.action.BOOT_COMPLETED"/>
        <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
        <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
        <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
    </intent-filter>
</receiver>
```

### `android/app/build.gradle.kts`

```kotlin
android {
    compileSdk = 36

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }
    defaultConfig {
        minSdk = 24
        // ...lo demás se queda igual
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

Si al compilar sale un error de versión del *Android Gradle Plugin*, en
`android/settings.gradle.kts` cambia `id("com.android.application") version "..."` a `"8.11.1"`.

## 4. Probar (orden recomendado para la demo)

1. `flutter clean && flutter pub get && flutter run`
2. **Registra un Cliente** (ej. María). En **Ajustes** aparece su código `VIDA-XXXXX`.
3. Cierra sesión y **registra un Operador** y un **Administrador** usando ese código.
4. Con el cliente: registra una glucosa, agrega un medicamento con recordatorio → revisa en
   Supabase (**Table Editor**) que aparecen las filas.
5. Crea un recordatorio para dentro de 2 minutos y cierra la app: debe llegar la notificación.
6. En **Ajustes → Probar notificación** sale una notificación al instante.

## Cómo funciona (para explicarlo al profe)

- **Supabase Auth** maneja las contraseñas; la tabla `perfiles` guarda nombre, rol y preferencias.
- **RLS**: cada persona solo puede leer/escribir sus datos o los de los clientes con los que
  está vinculada (tabla `vinculos`). Los permisos por rol siguen en `models.dart`.
- La app guarda primero en pantalla y luego en Supabase (en segundo plano). Si no hay internet,
  aparece el aviso «No se pudo guardar».
- **Notificaciones**: cada vez que cambia un recordatorio se borran y se vuelven a programar
  todas. Diarios → se repiten a la misma hora; con días → una por día de la semana;
  de una sola vez → en su fecha. Si se desactiva «Recibir recordatorios», se cancelan.
- Por privacidad, la notificación solo dice «Tomar medicamento», «Medir glucosa» o
  «Cita con el médico», sin nombres de medicamentos ni valores.

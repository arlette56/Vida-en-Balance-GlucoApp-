# Vida en Balance (GlucoApp)

## 1. Descripción breve

**Vida en Balance (GlucoApp)** es una aplicación móvil hecha con Flutter para el
autocuidado de personas con diabetes. Permite registrar la glucosa, llevar el
control de medicamentos, consultar recomendaciones de alimentación y programar
recordatorios. Operadores y administradores pueden acompañar al
cliente con permisos distintos.

Lema: *pequeños hábitos hacen grandes cambios en tu salud.*

## 2. Los 3 tipos de usuario y sus dashboards

Los permisos de cada rol se definen en un solo lugar (`UserRole` en
`lib/models.dart`). Las rutas (`lib/routes.dart`), los botones y el estado
consultan esa misma tabla. El menú principal (`MenuScreen`) muestra un
contenido propio para cada rol: el cliente ve el menú completo; el operador
y el administrador ven además un resumen del cliente que acompañan
(`lib/widgets/role_dashboard.dart`) y solo los accesos que su rol permite.

| Rol | Dashboard | Puede |

| **Administrador** | Promedio, porcentaje en rango y número de lecturas de 7 días del cliente que supervisa | Consultar historial, agregar medicamentos, administrar recordatorios y editar alimentación. No registra glucosa |
| **Cliente** | Saludo, última glucosa y accesos a registrar glucosa, medicamentos, alimentación, recordatorios y motivación (su código de vinculación está en Ajustes) | Registrar glucosa, ver y agregar medicamentos, marcar tomas, administrar recordatorios, ver alimentación y motivación |
| **Operador** | Última glucosa del cliente (con alerta fuera de rango), tomas pendientes y recordatorios de hoy | Registrar glucosa, marcar tomas, administrar recordatorios. No cambia medicamentos |

Cuentas de demostración (contraseña `Demo1234`):

- `admin@demo.com` (Administrador)
- `cliente@demo.com` (Cliente)
- `operador@demo.com` (Operador)

Un operador o administrador se registra con el código de vinculación del
cliente (el cliente demo usa `VIDA-2026`). Con la **misma cuenta** puede
vincular a **más personas** desde Ajustes → «Vincular a otra persona» (segundo
cliente demo: `VIDA-2027`) y cambiar entre ellas desde el menú o Ajustes con
«Estás viendo a:». Las cuentas demo de operador y administrador ya acompañan
a dos clientes (`cliente@demo.com` y `cliente2@demo.com`).

### Flujo de inicio

`Splashscreen` (3 s, barra de carga, pasa sola) → si hay una **sesión
activa** va directo al `Menú principal`; si no, a `Inicio` (botón **Comenzar**)
→ `Login` / `Registro` → `Menú principal` según el rol.

La sesión activa se recuerda guardando solo el **correo** en el teléfono
(`shared_preferences`, nunca la contraseña) y se borra al cerrar sesión. Como los
datos viven en memoria, al reabrir la app solo se recuperan las cuentas de
demostración.

### Imágenes

Las ilustraciones se cargan desde `assets/`. Si un archivo no existe, la app
muestra un respaldo y no falla:

- `assets/pareja.png`: pantalla de Inicio.
- `assets/medicinas.png`: pantalla «Medicamento registrado».
- `assets/icons/*.png`: íconos de los botones del menú principal.

### Pantallas y datos

- **Listas con datos dinámicos:** medicamentos, historial de glucosa,
  recordatorios y alimentación. Todas muestran un mensaje de **estado vacío**
  cuando no hay elementos (por ejemplo, al registrar un cliente nuevo).
- **Formularios:** registrar glucosa, agregar medicamento, agregar
  recordatorio, agregar alimento y editar perfil, con validación.

### Pensado para adultos mayores

- **Agregar medicamento:** un mismo medicamento se marca en varios horarios a la
  vez (desayuno, comida, cena u otro) y cada toma tiene su hora, que se cambia
  tocándola. Se crea una toma programada por horario.
- **Alimentación:** además de «Qué comer», hay «Lo que he comido»: historial por
  día de lo que el **administrador** registra con **Registrar lo que comió**
  (eligiendo la comida y tocando un alimento sugerido o escribiendo otro).
  Cliente y operador solo consultan; no modifican la alimentación. Si coincide con un
  alimento restringido, se marca con un aviso.

### Pantallas obligatorias del documento

| Pantalla | Qué incluye |
|---|---|
| Dashboard | Última glucosa con fecha, momento e indicador informativo; **tendencia de 7 días**; próximas tomas; recordatorios de hoy con su estado; mensaje motivacional; accesos rápidos (registrar glucosa, registrar toma, crear recordatorio). |
| Registro de glucosa | Valor, **fecha y hora**, momento y **observaciones**; avisos informativos fuera de rango; **corregir** un registro desde el Historial (con confirmación). |
| Medicamentos | Nombre, dosis, frecuencia, hora y estado; filtro **Activos / Inactivos / Todos**; alta, **edición** y **desactivación** (con confirmación; el historial se conserva). |
| Tomas | Confirmación con medicamento, hora programada y fecha/hora; **Tomar** o **No la tomé**; **Historial de tomas** filtrable por fecha y medicamento. |
| Recordatorios | Título, tipo, fecha y hora, repetición y estado; **filtros**, **completar**, **editar** y apagar; al completar uno de medicamento se ofrece registrar la toma. |
| Días del medicamento | Al agregar o editar un medicamento se marcan los **días** en que se toma (botones grandes; «Todos los días» viene marcado). Solo aparece como pendiente los días que toca («Hoy no toca» los demás) y su recordatorio vinculado suena solo esos días. |
| Recordatorios ↔ medicamentos | Un recordatorio de tipo medicamento queda **vinculado** a un medicamento (`medicationId`). Al agregar un medicamento se puede crear su recordatorio diario por cada horario; si el medicamento cambia de hora o nombre, el recordatorio lo sigue; si se desactiva, el recordatorio se apaga; y al completarlo se registra la toma. |
| Historial | Solo lectura: glucosas y tomas con gráfica; filtros por tipo, **fecha** y **momento**; toca un registro para ver el **detalle**. |
| Recomendaciones y alimentos | Dos listas relacionadas. **Recomendación:** categoría, descripción y si es restringida (muestra los alimentos que le pertenecen). **Alimento:** nombre, categoría, descripción y la recomendación a la que pertenece. Ambas se filtran por categoría y los alimentos también por nombre. Solo el administrador agrega o quita (con confirmación; una recomendación con alimentos no se puede quitar). |
| Preferencias | Tamaño de texto, **notificaciones** (sin datos de salud en ellas) y **tema** claro/oscuro. El tamaño de texto también se elige al crear la cuenta. |
| Seguridad | Leyenda permanente de que la app no sustituye la atención médica; no se borran registros históricos sin confirmación. |

> El tema oscuro invierte el brillo de toda la app con un filtro de color (solución
> simple); las ilustraciones también se ven invertidas.

### Decisiones sobre las observaciones del modelo

| Observación | Cómo se resolvió |
|---|---|
| Historial sin relación clara con Usuario / relación «RegistroGlucosa consulta Historial» ambigua | El historial **no es una tabla propia**: es una vista de solo lectura **derivada** (`AppState.history()`) que junta las glucosas y las tomas del cliente en orden cronológico. Cada entrada lleva `patientId` (relación directa con el Usuario), igual que cada glucosa y cada toma; así pertenece al cliente en sesión (o al que acompaña un operador/administrador). Se puede filtrar por Todo, Glucosa o Tomas. |
| RegistroGlucosa debe tener unidad y rango objetivo configurable y validado | Cada registro guarda su `unit` (mg/dL) y el `targetMin`/`targetMax` vigentes al momento de registrarlo. El rango es por cliente y se cambia en **Ajustes → Rango objetivo de glucosa** (lo editan el cliente y el administrador; el operador solo lo consulta). Se valida: mínimo 40–120, máximo 100–300 y mínimo < máximo. |
| TomaMedicamento sin relación con Usuario | Nuevo modelo `MedicationIntake` con `patientId` (usuario/cliente dueño), `medicationId`, fecha y hora, y `taken` (tomado / no tomado). Las tomas **nunca se borran** y se muestran en el historial. En Medicamentos hay dos acciones: **Tomar** y **No la tomé**. |
| MensajeMotivacional sin relación | Modelo `MotivationalMessage` con `patientId` opcional: `null` = **mensaje global** (todos los actuales), con un id = mensaje personalizado de ese cliente. El mensaje inicial cambia cada día del año y el botón «Otro mensaje» muestra el siguiente. |
| Credenciales de acceso | La contraseña nunca se guarda en texto legible: se guarda `sha256(sal:contraseña)` con una sal aleatoria por usuario, y el inicio de sesión usa el mismo mensaje de error para correo y contraseña. Está detrás de `AuthRepository` para cambiarlo por Firebase/API en producción. |

Las alertas de glucosa fuera de rango son **informativas**: se muestran como
aviso («por debajo / por encima de tu rango objetivo») junto con la leyenda de
que no son un diagnóstico ni sustituyen la atención médica.

## 3. Manejo de estado elegido (y por qué)

Se usa **`ChangeNotifier` + `InheritedNotifier`** (`AppState` y `AppScope` en
`lib/state.dart`), sin paquetes externos.

- `AppState` concentra la sesión, los permisos, las preferencias y los datos
  de salud. Las pantallas llaman a sus métodos y se reconstruyen solas con
  `notifyListeners()`.
- `AppScope` expone el estado a todo el árbol de widgets con
  `AppScope.of(context)`.
- Los datos de salud se guardan por cliente, así que operador y administrador
  ven y modifican el mismo `PatientData`, según sus permisos.
- Es suficiente para el tamaño de la app, no añade dependencias y es fácil de
  explicar. La autenticación está detrás de la interfaz `AuthRepository`
  (`lib/auth.dart`), por lo que se puede cambiar a Firebase o a una API sin
  tocar las pantallas.

> Los datos viven en memoria: el estado se conserva al navegar entre pantallas,
> pero se reinicia al cerrar la app.

### Estructura del proyecto

```
lib/
├── main.dart            # arranque, tema y localización
├── routes.dart          # rutas y guardia de acceso por rol
├── state.dart           # AppState + AppScope (manejo de estado)
├── auth.dart            # autenticación (interfaz + implementación local)
├── models.dart          # modelos, roles y permisos
├── theme.dart / format.dart
├── views/               # pantallas (una por archivo o por flujo)
│   ├── splash_view.dart, inicio_view.dart
│   ├── login_view.dart, registro_view.dart, acceso_denegado_view.dart
│   ├── menu_view.dart, glucosa_view.dart, historial_view.dart
│   ├── medicamentos_view.dart, alimentacion_view.dart
│   └── recordatorios_view.dart, motivacion_view.dart, ajustes_view.dart
└── widgets/             # componentes reutilizables
    ├── widgets.dart     # exporta todos (las vistas importan solo este)
    ├── nav_scaffold.dart, buttons.dart, cards.dart
    ├── form_fields.dart, images.dart, layout.dart
    └── role_dashboard.dart
```

## 4. Cómo ejecutar la app

Requisitos: Flutter (SDK de Dart `^3.4.0`) y un emulador o dispositivo Android.

```bash
flutter pub get
flutter run
```

Pruebas:

```bash
flutter test
```

## 5. Demostración al docente

- Dispositivo/emulador usado: [Android/iOS · modelo/versión]
- Fecha y modalidad de la demostración: [presencial / videollamada]

## 6. Screenshots

Cada captura indica el tipo de usuario con el que se tomó.

### Splashscreen
![Splash](vida_en_balance/screenshots/01-splash.png)
![Bienvenida](vida_en_balance/screenshots/01b-bienvenida.png)

### Autenticación
**Login**

![Login](vida_en_balance/screenshots/02-login.png)
![Login con validación](vida_en_balance/screenshots/02b-login-validacion.png)

**Registro (selección de rol y datos)**

![Registro: rol Cliente](vida_en_balance/screenshots/03-registro.png)
![Registro: rol Operador](vida_en_balance/screenshots/03e-registro-rol-operador.png)
![Registro: rol Administrador](vida_en_balance/screenshots/03d-registro-rol-administrador.png)
![Registro: datos de la cuenta](vida_en_balance/screenshots/03b-registro-datos.png)
![Registro: datos (continuación)](vida_en_balance/screenshots/03c-registro-datos-2.png)
![Registro Cliente: objetivo](vida_en_balance/screenshots/03g-registro-objetivo-cliente.png)
![Registro Operador/Admin: código de vinculación](vida_en_balance/screenshots/03h-registro-codigo-vinculacion.png)

### Dashboards
**Administrador**

![Dashboard Administrador](vida_en_balance/screenshots/04-dashboard-admin.png)
![Dashboard Administrador (2)](vida_en_balance/screenshots/04b-dashboard-admin-2.png)
![Dashboard Administrador (login)](vida_en_balance/screenshots/04c-dashboard-admin-login.png)

**Cliente**

![Dashboard Cliente](vida_en_balance/screenshots/05-dashboard-cliente.png)
![Dashboard Cliente (2)](vida_en_balance/screenshots/05b-dashboard-cliente-2.png)
![Dashboard Cliente (login)](vida_en_balance/screenshots/05c-dashboard-cliente-login.png)
![Dashboard Cliente (cuenta nueva)](vida_en_balance/screenshots/05d-dashboard-cliente-nuevo.png)
![Motivación](vida_en_balance/screenshots/15-motivacion-cliente.png)

**Operador**

![Dashboard Operador](vida_en_balance/screenshots/06-dashboard-operador.png)
![Dashboard Operador (2)](vida_en_balance/screenshots/06b-dashboard-operador-2.png)
![Dashboard Operador (login)](vida_en_balance/screenshots/06c-dashboard-operador-login.png)

### Listas
**Lista principal**

![Mis medicamentos (Cliente)](vida_en_balance/screenshots/07-lista-principal-cliente.png)
![Alimentación (Cliente)](vida_en_balance/screenshots/07b-lista-alimentacion-cliente.png)
![Recordatorios (Cliente)](vida_en_balance/screenshots/07c-lista-recordatorios-cliente.png)
![Medicamentos (Operador)](vida_en_balance/screenshots/07d-lista-medicamentos-operador.png)
![Medicamentos (Administrador)](vida_en_balance/screenshots/07e-lista-medicamentos-admin.png)

**Lista detalle**

![Historial de glucosa](vida_en_balance/screenshots/08-lista-detalle-cliente.png)

**Estado vacío**

![Mis medicamentos vacío](vida_en_balance/screenshots/09-lista-vacia.png)
![Recordatorios vacío](vida_en_balance/screenshots/09b-recordatorios-vacio.png)
![Historial vacío](vida_en_balance/screenshots/09c-historial-vacio.png)

### Formularios
**Cliente**

![Registrar glucosa](vida_en_balance/screenshots/10-formulario-glucosa-cliente.png)
![Agregar medicamento](vida_en_balance/screenshots/10b-formulario-medicamento-cliente.png)
![Agregar medicamento (2)](vida_en_balance/screenshots/10c-formulario-medicamento-cliente-2.png)
![Medicamento registrado](vida_en_balance/screenshots/10d-medicamento-registrado-cliente.png)
![Agregar recordatorio](vida_en_balance/screenshots/10e-formulario-recordatorio-cliente.png)
![Perfil](vida_en_balance/screenshots/10f-perfil-cliente.png)
![Perfil (2)](vida_en_balance/screenshots/10g-perfil-cliente-2.png)

**Operador**

![Perfil Operador](vida_en_balance/screenshots/11-formulario-perfil-operador.png)

**Administrador**

![Perfil Administrador](vida_en_balance/screenshots/12-formulario-perfil-admin.png)

**Ajustes**

![Ajustes Cliente](vida_en_balance/screenshots/16-ajustes-cliente.png)
![Ajustes Cliente (2)](vida_en_balance/screenshots/16b-ajustes-cliente-2.png)
![Ajustes Operador](vida_en_balance/screenshots/16c-ajustes-operador.png)
![Ajustes Administrador](vida_en_balance/screenshots/16d-ajustes-admin.png)

### Evidencia funcional
![Foto del equipo](vida_en_balance/screenshots/13-foto-equipo.png)
![Navegación](vida_en_balance/screenshots/14-navegacion.png)

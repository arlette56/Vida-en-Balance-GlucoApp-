import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'notifications.dart';
import 'routes.dart';
import 'state.dart';
import 'supabase_config.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 1) Conexión con la base de datos.
  await Supabase.initialize(
      url: supabaseUrl, publishableKey: supabasePublishableKey);
  // 2) Notificaciones locales de los recordatorios.
  await Notificaciones.init();
  runApp(const VidaEnBalanceApp());
}

/// Permite mostrar avisos (SnackBar) desde cualquier parte de la app.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Invierte brillo y conserva el color (equivale a invert + hue-rotate 180°).
const _darkFilter = ColorFilter.matrix(<double>[
  0.574, -1.430, -0.144, 0, 255, //
  -0.426, -0.430, -0.144, 0, 255, //
  -0.426, -1.430, 0.856, 0, 255, //
  0, 0, 0, 1, 0, //
]);

class VidaEnBalanceApp extends StatefulWidget {
  const VidaEnBalanceApp({super.key});

  @override
  State<VidaEnBalanceApp> createState() => _VidaEnBalanceAppState();
}

class _VidaEnBalanceAppState extends State<VidaEnBalanceApp> {
  final _state = AppState();

  @override
  void initState() {
    super.initState();
    // Si falla un guardado en Supabase, se avisa en pantalla.
    _state.onError = (msg) => messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: MaterialApp(
        title: 'Vida en Balance',
        scaffoldMessengerKey: messengerKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('es', 'MX'),
        supportedLocales: const [Locale('es', 'MX'), Locale('es')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // Aplica el «Tamaño del texto» de Ajustes a toda la app.
        builder: (context, child) {
          final state = AppScope.of(context);
          // En pantallas angostas el aumento se reduce un poco para que la
          // letra grande nunca se salga de los límites de la pantalla.
          final ancho = MediaQuery.sizeOf(context).width;
          final ajuste = ancho < 380 ? ancho / 380 : 1.0;
          final scale = (state.textSize.scale * ajuste).clamp(1.0, 1.2).toDouble();
          Widget app = MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            // Los íconos crecen en la misma proporción que el texto.
            child: IconTheme.merge(
              data: IconThemeData(size: 24 * scale),
              child: child!,
            ),
          );
          // Tema oscuro: se invierte la luminosidad de toda la app
          // conservando los tonos (solución simple, sin duplicar colores).
          if (state.theme == ThemeOption.oscuro) {
            app = ColorFiltered(colorFilter: _darkFilter, child: app);
          }
          return app;
        },
        initialRoute: Routes.splash,
        onGenerateRoute: buildRouter(_state),
      ),
    );
  }
}

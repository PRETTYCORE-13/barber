import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/auth_repository.dart';
import 'domain/app_context.dart';
import 'login.dart';
import 'ui/shell/app_shell.dart';

class GoRouterRefreshStream extends ChangeNotifier {
  late final StreamSubscription _sub;
  GoRouterRefreshStream(Stream stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

// Variable global para el router
late final GoRouter _routerGlobal;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar formateo de fechas en español
  await initializeDateFormatting('es_ES', null);

  // Credenciales de Supabase
  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://bhtuixbuzaqmlofcchej.supabase.co',
  );
  const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_glXU-vkriT23vY84GPSTbg_MBzMxS6O',
  );

  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );

  await SystemChrome.setPreferredOrientations(
    [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
  );

  // Crear el router una sola vez
  _routerGlobal = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/', builder: (ctx, st) => const AppShell()),
      GoRoute(path: '/login', builder: (ctx, st) => const LoginPage()),
    ],
    redirect: (ctx, st) {
      final usuarioSupabase = Supabase.instance.client.auth.currentUser;
      final adminLocal = SesionLocal.estaLogueadoComoAdmin;
      final estaLogueado = usuarioSupabase != null || adminLocal;
      final enLogin = st.matchedLocation == '/login';

      if (!estaLogueado && !enLogin) return '/login';
      if (estaLogueado && enLogin) return '/';
      return null;
    },
    refreshListenable: GoRouterRefreshStream(
      Supabase.instance.client.auth.onAuthStateChange,
    ),
  );

  runApp(const MiApp());
}

class MiApp extends StatelessWidget {
  const MiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ContextoApp(),
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: 'PrettyCore',
        theme: ThemeData.dark().copyWith(
          colorScheme: ColorScheme.dark(
            primary: const Color(0xFF7C3AED),
            secondary: const Color(0xFF7C3AED),
          ),
          scaffoldBackgroundColor: Colors.black,
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          cardColor: const Color(0xFF1E1E1E),
          useMaterial3: true,
        ),
        routerConfig: _routerGlobal,
      ),
    );
  }
}

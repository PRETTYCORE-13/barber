import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../data/auth_repository.dart';
import '../domain/models/profile.dart';
import '../ui/perfil/pages/perfil_page.dart';
import '../ui/shell/app_shell.dart';
import '../ui/tienda/tienda_page.dart';
import '../login.dart';

class EstadoSesion with ChangeNotifier {
  final _auth = RepoAuth();
  Perfil? perfil;

  EstadoSesion() {
    _auth.onAuthState().listen((_) async {
      perfil = await _auth.miPerfil();
      notifyListeners();
    });
    Future(() async {
      perfil = await _auth.miPerfil();
      notifyListeners();
    });
  }

  bool get esAnon => perfil == null;
  String get rol => perfil?.rol ?? 'usuario';
}

GoRouter crearRouter() => GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/', builder: (_, __) => const AppShell()),
        GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      ],
      redirect: (ctx, state) {
        final sesion = ctx.read<EstadoSesion>();
        final anon = sesion.esAnon;
        final esLogin = state.uri.toString() == '/login';

        // Forzar login si no hay sesión
        if (anon && !esLogin) return '/login';

        // Si ya hay sesión y está en /login, ir al home
        if (!anon && esLogin) return '/';

        return null;
      },
    );

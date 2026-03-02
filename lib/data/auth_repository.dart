import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/models/profile.dart';
import 'supabase_service.dart';

/// Usuario hardcodeado en la app
class UsuarioLocal {
  final String usuario;
  final String password;
  final String id;
  final String rol;
  final String displayName;
  final String? employeeId; // Para empleados, su ID en la tabla employees

  const UsuarioLocal({
    required this.usuario,
    required this.password,
    required this.id,
    required this.rol,
    required this.displayName,
    this.employeeId,
  });
}

/// Credenciales hardcodeadas en la app (funcionan offline)
class CredencialesLocales {
  static const List<UsuarioLocal> usuarios = [
    UsuarioLocal(
      usuario: 'admin',
      password: 'admin',
      id: 'admin-local-user',
      rol: 'admin_supremo',
      displayName: 'Administrador',
    ),
    UsuarioLocal(
      usuario: 'daniela',
      password: 'barber_app',
      id: 'daniela-local-user',
      rol: 'empleado',
      displayName: 'Daniela',
      employeeId: 'daniela-employee-id',
    ),
    UsuarioLocal(
      usuario: 'fernando',
      password: 'barber_app',
      id: 'fernando-local-user',
      rol: 'empleado',
      displayName: 'Fernando',
      employeeId: 'fernando-employee-id',
    ),
    UsuarioLocal(
      usuario: 'usuario',
      password: 'usuario',
      id: 'usuario-local-user',
      rol: 'usuario',
      displayName: 'Usuario Prueba',
    ),
  ];

  static UsuarioLocal? buscar(String usuario, String password) {
    try {
      return usuarios.firstWhere(
        (u) => u.usuario == usuario && u.password == password,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Estado de sesion local (para usuarios hardcodeados)
class SesionLocal {
  static UsuarioLocal? _usuarioActual;

  static bool get estaLogueado => _usuarioActual != null;
  static UsuarioLocal? get usuarioActual => _usuarioActual;
  static String? get displayName => _usuarioActual?.displayName;
  static String? get rol => _usuarioActual?.rol;
  static String? get employeeId => _usuarioActual?.employeeId;

  // Compatibilidad con codigo existente
  static bool get estaLogueadoComoAdmin => _usuarioActual != null;
  static String? get adminDisplayName => _usuarioActual?.displayName;

  static void login(UsuarioLocal usuario) {
    _usuarioActual = usuario;
  }

  static void logout() {
    _usuarioActual = null;
  }
}

class RepoAuth {
  /// Intenta iniciar sesion. Primero verifica credenciales locales hardcodeadas,
  /// luego intenta con Supabase.
  Future<bool> iniciarSesion(String usuario, String pass) async {
    // Verificar credenciales hardcodeadas (admin, daniela, fernando, usuario)
    final usuarioLocal = CredencialesLocales.buscar(usuario, pass);
    if (usuarioLocal != null) {
      SesionLocal.login(usuarioLocal);
      return true; // Login exitoso como usuario local
    }

    // Si no es usuario local, intentar con Supabase
    SesionLocal.logout();
    await Supabase.instance.client.auth
        .signInWithPassword(email: usuario, password: pass);
    return true;
  }

  Future<void> crearCuenta(String correo, String pass) async {
    final c = Supabase.instance.client;
    final res = await c.auth.signUp(email: correo, password: pass);
    final uid = res.user?.id;
    if (uid != null) {
      await c.from('profiles').upsert({
        'id': uid,
        'role': 'usuario',
        'display_name': correo.split('@').first,
      });
    }
  }

  Future<void> cerrarSesion() async {
    SesionLocal.logout();
    await Supabase.instance.client.auth.signOut();
  }

  Stream<AuthState> onAuthState() =>
      Supabase.instance.client.auth.onAuthStateChange;

  /// Verifica si hay usuario logueado (local o Supabase)
  bool get estaLogueado =>
      SesionLocal.estaLogueado ||
      Supabase.instance.client.auth.currentUser != null;

  /// Obtiene el perfil del usuario actual
  Future<Perfil?> miPerfil() async {
    // Si es usuario local, retornar su perfil
    final local = SesionLocal.usuarioActual;
    if (local != null) {
      return Perfil(
        id: local.id,
        rol: local.rol,
        nombre: local.displayName,
        telefono: null,
      );
    }

    // Si no, buscar en Supabase
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return null;
    final m = await sbSingle('profiles', where: {'id': uid});
    return m == null ? null : Perfil.fromMap(m);
  }
}

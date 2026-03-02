import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/auth_repository.dart';
import '../../data/product_repository.dart';
import '../../domain/app_context.dart';
import '../../domain/services/role_service.dart';
import '../theme/app_theme.dart';
import '../tienda/tienda_page.dart';
import '../reservas/reservas_page.dart';
import '../perfil/pages/perfil_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with SingleTickerProviderStateMixin {
  bool _cargando = true;
  String _rol = 'usuario';
  int _selectedIndex = 0;
  late PageController _pageController;
  final _repoProductos = RepoProductos();

  bool get _esAdmin => _rol == 'admin' || _rol == 'admin_supremo';

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
    _cargar();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _onNavTapped(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    try {
      // Verificar si es usuario local hardcodeado
      final usuarioLocal = SesionLocal.usuarioActual;
      if (usuarioLocal != null) {
        _rol = usuarioLocal.rol;
        if (mounted) {
          final contexto = context.read<ContextoApp>();
          contexto.setRol(_rol);
          contexto.setEmpleadoId(usuarioLocal.employeeId);
        }
        return;
      }

      // Si no es usuario local, verificar usuario de Supabase
      final uid = Supabase.instance.client.auth.currentUser?.id;
      if (uid != null) {
        // Obtener perfil del usuario
        final perfil = await Supabase.instance.client
            .from('profiles')
            .select('role')
            .eq('id', uid)
            .maybeSingle();

        if (perfil != null) {
          _rol = (perfil['role'] as String?)?.trim().toLowerCase() ?? 'usuario';
        }

        // Si es empleado, obtener su ID de empleado
        String? empleadoId;
        if (RoleService.esEmpleado(_rol) || RoleService.esAdmin(_rol)) {
          final empleado = await Supabase.instance.client
              .from('employees')
              .select('id')
              .eq('user_id', uid)
              .maybeSingle();

          if (empleado != null) {
            empleadoId = empleado['id'] as String;
          }
        }

        // Propagar datos al Provider
        if (mounted) {
          final contexto = context.read<ContextoApp>();
          contexto.setRol(_rol);
          contexto.setEmpleadoId(empleadoId);
        }
      } else {
        _rol = 'usuario';
      }
    } catch (e) {
      // En caso de error, usar valores por defecto
      _rol = 'usuario';
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Scaffold(
        backgroundColor: AppColors.black,
        body: Center(
          child: CircularProgressIndicator(
            color: AppColors.primary,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.black,
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        physics: const BouncingScrollPhysics(),
        children: const [
          TiendaPage(),
          ReservasPage(),
          PerfilPage(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: NavigationBar(
          backgroundColor: const Color(0xFF1A1A1A),
          indicatorColor: AppColors.primary.withValues(alpha: 0.2),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          selectedIndex: _selectedIndex,
          animationDuration: const Duration(milliseconds: 400),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_today_outlined),
              selectedIcon: Icon(Icons.calendar_today),
              label: 'Reservas',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Perfil',
            ),
          ],
          onDestinationSelected: _onNavTapped,
        ),
      ),
      floatingActionButton: _selectedIndex == 0 ? _fabSiAplica() : null,
    );
  }

  Widget? _fabSiAplica() {
    if (!RoleService.puedeCrearProductos(_rol)) return null;

    return FloatingActionButton(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      onPressed: () => _mostrarDialogoCrearProducto(),
      child: const Icon(Icons.add),
    );
  }

  Future<void> _mostrarDialogoCrearProducto() async {
    final nombreController = TextEditingController();
    final precioController = TextEditingController(text: '0');
    final stockController = TextEditingController(text: '0');
    final formKey = GlobalKey<FormState>();

    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('Crear Producto',
            style: TextStyle(color: Colors.white, fontSize: 20)),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Nombre
                TextFormField(
                  controller: nombreController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Nombre del producto *',
                    labelStyle: const TextStyle(color: Colors.white70),
                    prefixIcon:
                        const Icon(Icons.shopping_bag, color: AppColors.primary),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white30),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white30),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Requerido' : null,
                ),
                const SizedBox(height: 16),
                // Precio
                TextFormField(
                  controller: precioController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Precio',
                    labelStyle: const TextStyle(color: Colors.white70),
                    prefixIcon:
                        const Icon(Icons.attach_money, color: AppColors.primary),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white30),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white30),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return null;
                    if (num.tryParse(v) == null) return 'Número inválido';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                // Stock
                TextFormField(
                  controller: stockController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Stock',
                    labelStyle: const TextStyle(color: Colors.white70),
                    prefixIcon:
                        const Icon(Icons.inventory, color: AppColors.primary),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white30),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white30),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return null;
                    if (int.tryParse(v) == null) return 'Número inválido';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(true);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Crear Producto'),
          ),
        ],
      ),
    );

    if (resultado == true && mounted) {
      try {
        // Crear producto con los datos del formulario
        await _repoProductos.agregar(
          nombre: nombreController.text.trim(),
          precio: num.tryParse(precioController.text) ?? 0,
          stock: int.tryParse(stockController.text) ?? 0,
        );

        if (mounted) {
          // Notificar que se creó un producto
          context.read<ContextoApp>().notificarProductoCreado();

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  '✅ "${nombreController.text.trim()}" creado exitosamente'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Error: ${e.toString()}'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }

    // Limpiar controladores
    nombreController.dispose();
    precioController.dispose();
    stockController.dispose();
  }
}

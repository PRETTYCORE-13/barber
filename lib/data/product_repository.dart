import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/models/product.dart';
import 'auth_repository.dart';

class RepoProductos {
  final _sb = Supabase.instance.client;

  Future<List<Producto>> listarTodos() async {
    print('🔍 Consultando productos...');
    final List<dynamic> rows = await _sb
        .from('products')
        .select('*')
        .order('created_at', ascending: false);
    print('📦 Productos obtenidos: ${rows.length}');
    print('📄 Datos: $rows');
    // Filtrar solo productos activos (maneja tanto bool como string)
    final productos = rows
        .cast<Map<String, dynamic>>()
        .map(Producto.fromMap)
        .where((p) => p.activo)
        .toList();
    print('✅ Productos activos: ${productos.length}');
    return productos;
  }

  Future<void> agregar({
    required String nombre,
    num precio = 0,
    int stock = 0,
    String? urlImagen,
    String? descripcionCorta,
  }) async {
    print('✏️ Creando producto: $nombre, precio: $precio, stock: $stock');

    try {
      // Verificar usuario (local o Supabase)
      final usuarioLocal = SesionLocal.usuarioActual;
      // Para Supabase: usar UUID real. Para local: null (no hay UUID valido)
      final userId = _sb.auth.currentUser?.id;

      if (usuarioLocal == null && userId == null) {
        print('❌ Error: No hay usuario autenticado');
        throw Exception('Usuario no autenticado');
      }

      print('👤 Usuario: ${usuarioLocal?.displayName ?? userId}');

      final resultado = await _sb.from('products').insert({
        'name': nombre,
        'price': precio,
        'stock': stock,
        'image_url': urlImagen,
        'short_desc': descripcionCorta,
        'created_by': userId, // null para usuarios locales
        'active': true,
      }).select();

      print('✅ Producto creado exitosamente: $resultado');
    } catch (e, stack) {
      print('❌ Error al crear producto: $e');
      print('Stack trace: $stack');
      rethrow;
    }
  }

  Future<void> actualizar({
    required String id,
    required String nombre,
    num precio = 0,
    int stock = 0,
    String? urlImagen,
    String? descripcionCorta,
  }) async {
    print('✏️ Actualizando producto: $id - $nombre');

    try {
      final resultado = await _sb.from('products').update({
        'name': nombre,
        'price': precio,
        'stock': stock,
        'image_url': urlImagen,
        'short_desc': descripcionCorta,
      }).eq('id', id).select();

      print('✅ Producto actualizado exitosamente: $resultado');
    } catch (e, stack) {
      print('❌ Error al actualizar producto: $e');
      print('Stack trace: $stack');
      rethrow;
    }
  }

  Future<void> eliminar(String id) async {
    print('🗑️ Eliminando producto: $id');

    try {
      // Soft delete: marcar como inactivo en lugar de eliminar
      await _sb.from('products').update({
        'active': false,
      }).eq('id', id);

      print('✅ Producto eliminado exitosamente (marcado como inactivo)');
    } catch (e, stack) {
      print('❌ Error al eliminar producto: $e');
      print('Stack trace: $stack');
      rethrow;
    }
  }
}

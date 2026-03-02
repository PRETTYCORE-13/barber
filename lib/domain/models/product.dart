class Producto {
  final String id;
  final String? idApp;
  final String nombre;
  final String? descripcionCorta;
  final String? urlImagen;
  final num precio;
  final int stock;
  final bool activo;

  Producto({
    required this.id,
    this.idApp,
    required this.nombre,
    this.descripcionCorta,
    this.urlImagen,
    required this.precio,
    required this.stock,
    required this.activo,
  });

  factory Producto.fromMap(Map<String, dynamic> m) {
    // Convertir el campo 'active' que puede ser bool o string
    bool activo = true;
    final activeValue = m['active'];
    if (activeValue is bool) {
      activo = activeValue;
    } else if (activeValue is String) {
      activo = activeValue.toLowerCase() == 'true';
    }

    return Producto(
      id: m['id'] as String,
      idApp: m['app_id'] as String?,
      nombre: (m['name'] ?? '') as String,
      descripcionCorta: m['short_desc'] as String?,
      urlImagen: m['image_url'] as String?,
      precio: (m['price'] ?? 0) as num,
      stock: (m['stock'] ?? 0) is int
          ? m['stock'] as int
          : int.tryParse('${m['stock'] ?? 0}') ?? 0,
      activo: activo,
    );
  }
}

class Perfil {
  final String id;
  final String rol; // admin_supremo, admin, empleado, usuario
  final String? nombre;
  final String? telefono;

  Perfil({required this.id, required this.rol, this.nombre, this.telefono});

  factory Perfil.fromMap(Map<String, dynamic> m) => Perfil(
        id: m['id'],
        rol: m['role'],
        nombre: m['display_name'],
        telefono: m['phone'],
      );
}

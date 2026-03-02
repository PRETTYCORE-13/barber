import '../domain/models/employee.dart';
import 'supabase_service.dart';

class RepoEmpleados {
  Future<List<Empleado>> listarActivos() async {
    final data = await sbSelect('employees', where: {'active': true});
    return data.map(Empleado.fromMap).toList();
  }

  Future<Empleado?> obtenerPorId(String id) async {
    final data = await sbSingle('employees', where: {'id': id});
    if (data == null) return null;
    return Empleado.fromMap(data);
  }
}

class UserModel {
  final String id;
  final String name;
  final String email;
  final List<String> roles; // Ej: ['Residente', 'Administrador / Junta', 'superadmin']
  final String? unitNumber; // Ej: "Torre A - 402"
  final String? phoneNumber;
  final String? buildingId; // Esencial para saber el edificio actual

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.roles,
    this.unitNumber,
    this.phoneNumber,
    this.buildingId,
  });

  // Getters globales para validar permisos de forma limpia en toda la app
  bool get isSuperAdmin => roles.any((r) => r.toLowerCase() == 'superadmin' || r.toLowerCase() == 'superadministrador');
  bool get isAdmin => isSuperAdmin || roles.any((r) => r.toLowerCase().contains('admin'));

  // Método para convertir un JSON o mapa de datos de Supabase en un Objeto UserModel
  factory UserModel.fromJson(Map<String, dynamic> json) {
    // Soportar de forma flexible si Supabase manda 'roles' (lista) o 'role' (string único)
    List<String> parsedRoles = ['Residente'];
    
    if (json['roles'] != null) {
      if (json['roles'] is List) {
        parsedRoles = List<String>.from(json['roles']);
      } else if (json['roles'] is String) {
        parsedRoles = [json['roles']];
      }
    } else if (json['role'] != null) {
      parsedRoles = [json['role'].toString()];
    }

    return UserModel(
      id: json['id'] ?? '',
      name: json['name'] ?? json['full_name'] ?? '',
      email: json['email'] ?? '',
      roles: parsedRoles,
      unitNumber: json['unit_number'] ?? json['unitNumber'],
      phoneNumber: json['phone_number'] ?? json['phoneNumber'],
      buildingId: json['building_id'] ?? json['buildingId'],
    );
  }

  // Método para convertir nuestro objeto UserModel a un mapa para Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'roles': roles,
      'unit_number': unitNumber,
      'phone_number': phoneNumber,
      'building_id': buildingId,
    };
  }
}
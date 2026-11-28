class PackageModel {
  final String id;
  final String buildingId;
  final String unitId;
  final String? unitNumber; // Extraído del join con la tabla 'units'
  final String courier;
  final String? trackingCode;
  final String description;
  final String status; // 'pending', 'delivered'
  final String receivedAt;
  final String? deliveredAt;

  PackageModel({
    required this.id,
    required this.buildingId,
    required this.unitId,
    this.unitNumber,
    required this.courier,
    this.trackingCode,
    required this.description,
    required this.status,
    required this.receivedAt,
    this.deliveredAt,
  });

  factory PackageModel.fromJson(Map<String, dynamic> json) {
    // Si la consulta trae los datos anidados de la tabla 'units'
    String? extractedUnit;
    if (json['units'] != null && json['units'] is Map) {
      final tower = json['units']['tower'] ?? '';
      final number = json['units']['unit_number'] ?? '';
      extractedUnit = tower.isNotEmpty && tower != 'Única' ? '$tower - $number' : number;
    }

    return PackageModel(
      id: json['id'] ?? '',
      buildingId: json['building_id'] ?? '',
      unitId: json['unit_id'] ?? '',
      unitNumber: extractedUnit,
      courier: json['courier'] ?? 'Encomienda',
      trackingCode: json['tracking_code'],
      description: json['description'] ?? '',
      status: json['status'] ?? 'pending',
      receivedAt: json['received_at'] ?? '',
      deliveredAt: json['delivered_at'],
    );
  }
}
class TicketModel {
  final String id;
  final String buildingId;
  final String unitId;
  final String? unitNumber;
  final String title;
  final String description;
  final String category;
  final String status;
  final String createdAt;

  TicketModel({
    required this.id,
    required this.buildingId,
    required this.unitId,
    this.unitNumber,
    required this.title,
    required this.description,
    required this.category,
    required this.status,
    required this.createdAt,
  });

  factory TicketModel.fromJson(Map<String, dynamic> json) {
    String? extractedUnit;
    if (json['units'] != null && json['units'] is Map) {
      final tower = json['units']['tower'] ?? '';
      final number = json['units']['unit_number'] ?? '';
      extractedUnit = tower.isNotEmpty && tower != 'Única' ? '$tower - $number' : number;
    }

    return TicketModel(
      id: json['id'] ?? '',
      buildingId: json['building_id'] ?? '',
      unitId: json['unit_id'] ?? '',
      unitNumber: extractedUnit,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      category: json['category'] ?? 'General',
      status: json['status'] ?? 'pending',
      createdAt: json['created_at'] ?? '',
    );
  }
}
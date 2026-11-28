class VisitorModel {
  final String id;
  final String buildingId;
  final String unitId;
  final String visitorName;
  final String visitorId;
  final String expectedDate;
  final String status; // 'pending', 'checked_in', 'cancelled'
  final String createdAt;

  VisitorModel({
    required this.id,
    required this.buildingId,
    required this.unitId,
    required this.visitorName,
    required this.visitorId,
    required this.expectedDate,
    required this.status,
    required this.createdAt,
  });

  factory VisitorModel.fromJson(Map<String, dynamic> json) {
    return VisitorModel(
      id: json['id'] ?? '',
      buildingId: json['building_id'] ?? '',
      unitId: json['unit_id'] ?? '',
      visitorName: json['visitor_name'] ?? '',
      visitorId: json['visitor_id'] ?? '',
      expectedDate: json['expected_date'] ?? '',
      status: json['status'] ?? 'pending',
      createdAt: json['created_at'] ?? '',
    );
  }
}
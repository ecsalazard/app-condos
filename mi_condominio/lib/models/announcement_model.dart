class AnnouncementModel {
  final String id;
  final String buildingId;
  final String title;
  final String content;
  final String priority; // 'normal', 'important', 'urgent'
  final String createdAt;

  AnnouncementModel({
    required this.id,
    required this.buildingId,
    required this.title,
    required this.content,
    required this.priority,
    required this.createdAt,
  });

  factory AnnouncementModel.fromJson(Map<String, dynamic> json) {
    return AnnouncementModel(
      id: json['id'] ?? '',
      buildingId: json['building_id'] ?? '',
      title: json['title'] ?? '',
      content: json['content'] ?? '',
      priority: json['priority'] ?? 'normal',
      createdAt: json['created_at'] ?? '',
    );
  }
}
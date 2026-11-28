class PollModel {
  final String id;
  final String buildingId;
  final String title;
  final String description;
  final List<String> options;
  final bool isActive;
  final String createdAt;

  PollModel({
    required this.id,
    required this.buildingId,
    required this.title,
    required this.description,
    required this.options,
    required this.isActive,
    required this.createdAt,
  });

  factory PollModel.fromJson(Map<String, dynamic> json) {
    var rawOptions = json['options'];
    List<String> parsedOptions = [];
    
    if (rawOptions is List) {
      parsedOptions = rawOptions.map((e) => e.toString()).toList();
    }

    return PollModel(
      id: json['id'] ?? '',
      buildingId: json['building_id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      options: parsedOptions,
      isActive: json['is_active'] ?? true,
      createdAt: json['created_at'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'building_id': buildingId,
      'title': title,
      'description': description,
      'options': options,
      'is_active': isActive,
    };
  }
}
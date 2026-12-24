import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/announcement_model.dart';
import '../../core/utils/building_context.dart';

class AnnouncementsListView extends StatefulWidget {
  const AnnouncementsListView({super.key});

  @override
  State<AnnouncementsListView> createState() => _AnnouncementsListViewState();
}

class _AnnouncementsListViewState extends State<AnnouncementsListView> {
  final supabase = Supabase.instance.client;
  late Future<List<AnnouncementModel>> _announcementsFuture;

  @override
  void initState() {
    super.initState();
    _announcementsFuture = _fetchAnnouncements();
    BuildingContext.instance.addListener(_onContextChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onContextChanged);
    super.dispose();
  }

  void _onContextChanged() {
    if (!mounted) return;
    _refreshAnnouncements();
  }

  Future<List<AnnouncementModel>> _fetchAnnouncements() async {
    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id']?.toString();

    if (buildingId == null || buildingId.isEmpty) return [];

    final response = await supabase
        .from('announcements')
        .select()
        .eq('building_id', buildingId)
        .order('created_at', ascending: false);

    return (response as List)
        .map(
          (json) => AnnouncementModel.fromJson(Map<String, dynamic>.from(json)),
        )
        .toList();
  }

  void _refreshAnnouncements() {
    if (!mounted) return;
    setState(() {
      _announcementsFuture = _fetchAnnouncements();
    });
  }

  Color _getPriorityColor(String priority) {
    switch (priority.trim().toLowerCase()) {
      case 'urgent':
      case 'urgente':
        return Colors.red.shade700;
      case 'important':
      case 'importante':
        return Colors.orange.shade800;
      case 'normal':
      default:
        return Colors.indigo.shade700;
    }
  }

  String _getPriorityLabel(String priority) {
    switch (priority.trim().toLowerCase()) {
      case 'urgent':
      case 'urgente':
        return 'URGENTE';
      case 'important':
      case 'importante':
        return 'IMPORTANTE';
      case 'normal':
      default:
        return 'INFORMATIVO';
    }
  }

  String _formatDate(String rawDate) {
    final trimmed = rawDate.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.contains('T') ? trimmed.split('T')[0] : trimmed;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Anuncios y Comunicados'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar anuncios',
            onPressed: _refreshAnnouncements,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: FutureBuilder<List<AnnouncementModel>>(
            future: _announcementsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      'Error al cargar anuncios: ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final announcements = snapshot.data ?? [];

              if (announcements.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.campaign_outlined,
                        size: 64,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No hay comunicados publicados aún.',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async => _refreshAnnouncements(),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: announcements.length,
                  itemBuilder: (context, index) {
                    final item = announcements[index];
                    final priorityColor = _getPriorityColor(item.priority);
                    final formattedDate = _formatDate(item.createdAt);

                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: priorityColor.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: priorityColor.withValues(
                                        alpha: 0.4,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    _getPriorityLabel(item.priority),
                                    style: TextStyle(
                                      color: priorityColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 24),
                            Text(
                              item.content,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.black87,
                                height: 1.4,
                              ),
                            ),
                            if (formattedDate.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Icon(
                                    Icons.access_time,
                                    size: 14,
                                    color: Colors.grey[500],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    formattedDate,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
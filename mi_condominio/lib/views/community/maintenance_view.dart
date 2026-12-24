import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/ticket_model.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

class MaintenanceView extends StatefulWidget {
  const MaintenanceView({super.key});

  @override
  State<MaintenanceView> createState() => _MaintenanceViewState();
}

class _MaintenanceViewState extends State<MaintenanceView> {
  final supabase = Supabase.instance.client;
  bool _isAdmin = false;
  late Future<List<TicketModel>> _ticketsFuture;
  String? _lastContextKey;

  @override
  void initState() {
    super.initState();
    _ticketsFuture = _fetchTickets();
    BuildingContext.instance.addListener(_onContextChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onContextChanged);
    super.dispose();
  }

  void _onContextChanged() {
    if (!mounted) return;
    setState(() {
      _ticketsFuture = _fetchTickets();
    });
  }

  Future<List<TicketModel>> _fetchTickets() async {
    final user = supabase.auth.currentUser;
    if (user == null) return [];

    final profile = await supabase
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();

    final userRole = profile?['role']?.toString();
    final isAdminRole = (userRole == 'admin' || userRole == 'superadmin');

    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id']?.toString();
    final unitId = contextData['unit_id']?.toString();
    final isPreview = contextData['is_preview']?.toString() == 'true';

    if (mounted) {
      setState(() => _isAdmin = isAdminRole);
    } else {
      _isAdmin = isAdminRole;
    }

    if (buildingId == null || buildingId.isEmpty) return [];

    var query = supabase
        .from('maintenance_tickets')
        .select('*, units(tower, unit_number)')
        .eq('building_id', buildingId);

    if (!(isAdminRole && !isPreview) &&
        unitId != null &&
        unitId.isNotEmpty) {
      query = query.eq('unit_id', unitId);
    }

    final response = await query.order('created_at', ascending: false);
    return (response as List)
        .map((json) => TicketModel.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }

  Future<void> _showCreateTicketModal() async {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    String category = 'Plomería';

    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id']?.toString();
    final unitId = contextData['unit_id']?.toString();

    if (!mounted) {
      titleController.dispose();
      descController.dispose();
      return;
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(modalContext).viewInsets.bottom + 20,
          top: 24,
          left: 24,
          right: 24,
        ),
        child: StatefulBuilder(
          builder: (context, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Reportar Avería o Mantenimiento',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: titleController,
                decoration: InputDecoration(
                  labelText: 'Título del Problema',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: InputDecoration(
                  labelText: 'Categoría',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: const [
                  'Plomería',
                  'Electricidad',
                  'Áreas Comunes',
                  'Ascensor',
                  'Otro',
                ]
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) =>
                    setModalState(() => category = val ?? 'Plomería'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Descripción detallada',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: 'Enviar Reporte',
                icon: Icons.send,
                backgroundColor: Colors.indigo.shade900,
                height: 44,
                onPressed: () async {
                  if (titleController.text.trim().isEmpty ||
                      descController.text.trim().isEmpty) {
                    return;
                  }
                  if (buildingId == null ||
                      buildingId.isEmpty ||
                      unitId == null ||
                      unitId.isEmpty) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Error: No se encontró edificio o unidad asociada.',
                        ),
                      ),
                    );
                    return;
                  }

                  await supabase.from('maintenance_tickets').insert({
                    'building_id': buildingId,
                    'unit_id': unitId,
                    'title': titleController.text.trim(),
                    'description': descController.text.trim(),
                    'category': category,
                    'status': 'pending',
                  });

                  if (!mounted) return;
                  Navigator.of(modalContext).pop();
                  setState(() => _ticketsFuture = _fetchTickets());
                },
              ),
            ],
          ),
        ),
      ),
    );

    titleController.dispose();
    descController.dispose();
  }

  Future<void> _updateStatus(String ticketId, String newStatus) async {
    await supabase
        .from('maintenance_tickets')
        .update({'status': newStatus})
        .eq('id', ticketId);
    if (!mounted) return;
    setState(() => _ticketsFuture = _fetchTickets());
  }

  String _normalizeDropdownStatus(String status) {
    final lower = status.trim().toLowerCase();
    if (lower == 'in_progress' || lower == 'resolved') return lower;
    return 'pending';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Helpdesk y Averías'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.indigo.shade800,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Reportar Avería'),
        onPressed: _showCreateTicketModal,
      ),
      body: FutureBuilder<List<TicketModel>>(
        future: _ticketsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Error al cargar averías: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final tickets = snapshot.data ?? [];
          if (tickets.isEmpty) {
            return const Center(
              child: Text('No hay reportes de averías activos.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: tickets.length,
            itemBuilder: (context, index) {
              final t = tickets[index];
              final dropdownValue = _normalizeDropdownStatus(t.status);

              Color statusColor = Colors.orange;
              String statusText = 'PENDIENTE';
              if (dropdownValue == 'in_progress') {
                statusColor = Colors.blue;
                statusText = 'EN PROCESO';
              } else if (dropdownValue == 'resolved') {
                statusColor = Colors.green;
                statusText = 'RESUELTO';
              }

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              t.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: statusColor),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (_isAdmin && t.unitNumber != null)
                        Text(
                          'Reportado por: ${t.unitNumber}',
                          style: const TextStyle(
                            color: Colors.indigo,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      Text(
                        'Categoría: ${t.category}',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Text(t.description),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            t.createdAt.split('T')[0],
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 11,
                            ),
                          ),
                          if (_isAdmin)
                            DropdownButton<String>(
                              value: dropdownValue,
                              items: const [
                                DropdownMenuItem(
                                  value: 'pending',
                                  child: Text('Pendiente'),
                                ),
                                DropdownMenuItem(
                                  value: 'in_progress',
                                  child: Text('En Proceso'),
                                ),
                                DropdownMenuItem(
                                  value: 'resolved',
                                  child: Text('Resuelto'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) _updateStatus(t.id, val);
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
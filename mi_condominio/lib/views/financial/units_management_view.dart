import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/unit_model.dart';
import '../../widgets/status_badge.dart';
import '../../core/utils/building_context.dart';
import '../dashboard/resident_dashboard_view.dart';

class UnitsManagementView extends StatefulWidget {
  const UnitsManagementView({super.key});

  @override
  State<UnitsManagementView> createState() => _UnitsManagementViewState();
}

class _UnitsManagementViewState extends State<UnitsManagementView> {
  final supabase = Supabase.instance.client;
  late Future<List<UnitModel>> _unitsFuture;
  String? _lastBuildingId;

  @override
  void initState() {
    super.initState();
    _lastBuildingId = BuildingContext.instance.selectedBuildingId;
    _unitsFuture = _fetchUnits();
    BuildingContext.instance.addListener(_onBuildingChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingChanged);
    super.dispose();
  }

  void _onBuildingChanged() {
    final currentBuildingId = BuildingContext.instance.selectedBuildingId;
    if (mounted && currentBuildingId != _lastBuildingId) {
      _lastBuildingId = currentBuildingId;
      _refreshUnits();
    }
  }

  double _parseAliquotCoefficient(dynamic rawAliquot) {
    if (rawAliquot == null) return 0.0;
    final cleaned = rawAliquot.toString().replaceAll(',', '.').trim();
    final parsed = double.tryParse(cleaned) ?? 0.0;
    return parsed / 100;
  }

  Future<List<UnitModel>> _fetchUnits() async {
    final buildingId = BuildingContext.instance.selectedBuildingId;
    _lastBuildingId = buildingId;

    if (buildingId == null || buildingId.isEmpty) return [];

    final response = await supabase
        .from('units')
        .select()
        .eq('building_id', buildingId)
        .order('tower', ascending: true)
        .order('unit_number', ascending: true);

    return (response as List)
        .map((raw) => Map<String, dynamic>.from(raw))
        .map((json) {
          return UnitModel(
            id: (json['id'] ?? '').toString(),
            towerName: (json['tower'] ?? 'Única').toString(),
            unitNumber: (json['unit_number'] ?? 'N/A').toString(),
            ownerName: (json['owner_name'] ?? 'Sin asignar').toString(),
            ownerEmail: (json['owner_email'] ?? '').toString(),
            participationCoefficient: _parseAliquotCoefficient(json['aliquot']),
            status: (json['status'] ?? 'Al día').toString(),
          );
        })
        .where((unit) => unit.id.isNotEmpty)
        .toList();
  }

  void _refreshUnits() {
    if (!mounted) return;
    setState(() {
      _lastBuildingId = BuildingContext.instance.selectedBuildingId;
      _unitsFuture = _fetchUnits();
    });
  }

  void _openResidentPreview(UnitModel unit) {
    final unitLabel = (unit.towerName.isNotEmpty && unit.towerName != 'Única')
        ? '${unit.towerName} - ${unit.unitNumber}'
        : unit.unitNumber;

    BuildingContext.instance.startResidentPreview(
      unitId: unit.id.toString(),
      unitLabel: unitLabel,
    );

    final previewEmail = unit.ownerEmail.isNotEmpty
        ? '${unit.ownerEmail} (Vista Previa)'
        : 'Superadmin (Modo Auditoría)';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ResidentDashboardView(userEmail: previewEmail),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Control de Unidades'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar lista',
            onPressed: _refreshUnits,
          ),
        ],
      ),
      body: FutureBuilder<List<UnitModel>>(
        future: _unitsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Error al cargar unidades: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final units = snapshot.data ?? [];

          if (units.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.apartment, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  const Text(
                    'No hay unidades registradas aún.',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _refreshUnits(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: units.length,
              itemBuilder: (context, index) {
                final unit = units[index];
                final percentage =
                    (unit.participationCoefficient * 100).toStringAsFixed(2);

                return Card(
                  elevation: 1,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.indigo.shade50,
                      child: Icon(
                        Icons.door_front_door,
                        color: Colors.indigo.shade900,
                      ),
                    ),
                    title: Text(
                      '${unit.towerName} - ${unit.unitNumber}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${unit.ownerName} • Alícuota: $percentage%',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge(status: unit.status),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(
                            Icons.visibility_rounded,
                            color: Colors.indigo,
                          ),
                          tooltip: 'Ver como este residente',
                          onPressed: () => _openResidentPreview(unit),
                        ),
                      ],
                    ),
                    onTap: () {
                      // Modal para asignar/editar propietario próximamente
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
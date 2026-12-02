import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/unit_model.dart';
import '../../widgets/status_badge.dart';
import '../../core/utils/building_context.dart';
import '../dashboard/resident_dashboard_view.dart'; // 👈 Importamos el Dashboard de Residente

class UnitsManagementView extends StatefulWidget {
  const UnitsManagementView({super.key});

  @override
  State<UnitsManagementView> createState() => _UnitsManagementViewState();
}

class _UnitsManagementViewState extends State<UnitsManagementView> {
  final supabase = Supabase.instance.client;
  late Future<List<UnitModel>> _unitsFuture;

  @override
  void initState() {
    super.initState();
    _unitsFuture = _fetchUnits();
    
    // Escuchamos si el superadmin cambia de edificio arriba para recargar automáticamente
    BuildingContext.instance.addListener(_onBuildingChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingChanged);
    super.dispose();
  }

  void _onBuildingChanged() {
    if (mounted) {
      _refreshUnits();
    }
  }

  Future<List<UnitModel>> _fetchUnits() async {
    final buildingId = BuildingContext.instance.selectedBuildingId;
    if (buildingId == null) return [];

    final response = await supabase
        .from('units')
        .select()
        .eq('building_id', buildingId)
        .order('tower', ascending: true)
        .order('unit_number', ascending: true);

    return (response as List).map((json) {
      return UnitModel(
        id: json['id'],
        towerName: json['tower'] ?? 'Única',
        unitNumber: json['unit_number'],
        ownerName: json['owner_name'] ?? 'Sin asignar',
        ownerEmail: json['owner_email'] ?? '',
        participationCoefficient:
            (double.tryParse(json['aliquot'].toString()) ?? 0.0) / 100,
        status: json['status'] ?? 'Al día',
      );
    }).toList();
  }

  void _refreshUnits() {
    setState(() {
      _unitsFuture = _fetchUnits();
    });
  }

  /// Activa el Modo Vista Previa para auditar la app como el residente de esta unidad
  void _openResidentPreview(UnitModel unit) {
    final unitLabel = (unit.towerName.isNotEmpty && unit.towerName != 'Única')
        ? '${unit.towerName} - ${unit.unitNumber}'
        : unit.unitNumber;

    // 1. Guardamos la unidad seleccionada en el contexto global
    BuildingContext.instance.startResidentPreview(
      unitId: unit.id.toString(),
      unitLabel: unitLabel,
    );

    // 2. Navegamos al panel del residente (mostrará el banner ámbar de auditoría)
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
              child: Text('Error al cargar unidades: ${snapshot.error}'),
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
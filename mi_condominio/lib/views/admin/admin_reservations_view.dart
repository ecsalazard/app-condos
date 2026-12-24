import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/reservation_model.dart';
import '../../core/utils/building_context.dart';

class AdminReservationsView extends StatefulWidget {
  const AdminReservationsView({super.key});

  @override
  State<AdminReservationsView> createState() => _AdminReservationsViewState();
}

class _AdminReservationsViewState extends State<AdminReservationsView> {
  final supabase = Supabase.instance.client;
  late Future<List<ReservationModel>> _reservationsFuture;
  String? _updatingReservationId;

  @override
  void initState() {
    super.initState();
    _reservationsFuture = _fetchReservations();
    BuildingContext.instance.addListener(_onBuildingChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingChanged);
    super.dispose();
  }

  void _onBuildingChanged() {
    if (!mounted) return;
    setState(() {
      _reservationsFuture = _fetchReservations();
    });
  }

  void _refreshReservations() {
    if (!mounted) return;
    setState(() {
      _reservationsFuture = _fetchReservations();
    });
  }

  Future<List<ReservationModel>> _fetchReservations() async {
    final buildingId = BuildingContext.instance.selectedBuildingId?.toString().trim();
    if (buildingId == null || buildingId.isEmpty) return [];

    final response = await supabase
        .from('reservations')
        .select()
        .eq('building_id', buildingId)
        .order('date', ascending: true);

    return (response as List)
        .map(
          (json) => ReservationModel.fromJson(Map<String, dynamic>.from(json)),
        )
        .toList();
  }

  Future<void> _updateReservationStatus(
    String reservationId,
    String newStatus,
  ) async {
    if (_updatingReservationId != null) return;
    setState(() => _updatingReservationId = reservationId);

    try {
      await supabase
          .from('reservations')
          .update({'status': newStatus})
          .eq('id', reservationId);

      if (!mounted) return;
      setState(() {
        _updatingReservationId = null;
        _reservationsFuture = _fetchReservations();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reserva actualizada a: $newStatus')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _updatingReservationId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al actualizar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Color _getStatusColor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'aprobada':
      case 'approved':
        return Colors.green;
      case 'rechazada':
      case 'rejected':
      case 'cancelada':
        return Colors.red;
      case 'pendiente':
      case 'pending':
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Gestión de Reservas de Áreas'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar reservas',
            onPressed: _refreshReservations,
          ),
        ],
      ),
      body: FutureBuilder<List<ReservationModel>>(
        future: _reservationsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Error: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final reservations = snapshot.data ?? [];

          if (reservations.isEmpty) {
            return const Center(
              child: Text(
                'No hay solicitudes de reserva registradas en este edificio.',
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _refreshReservations(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: reservations.length,
              itemBuilder: (context, index) {
                final r = reservations[index];
                final statusColor = _getStatusColor(r.status);
                final bool isUpdatingThis = _updatingReservationId == r.id;

                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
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
                                r.spaceName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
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
                                color: statusColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: statusColor),
                              ),
                              child: Text(
                                r.status.toUpperCase(),
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Apartamento: ${r.unitNumber}',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'Solicitado por: ${r.reservedBy}',
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                        Text(
                          'Fecha: ${r.date} | Horario: ${r.timeSlot}',
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                        if (r.fee > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Depósito / Tarifa: \$${r.fee.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.indigo,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: isUpdatingThis
                                  ? null
                                  : () => _updateReservationStatus(
                                        r.id,
                                        'Rechazada',
                                      ),
                              icon: const Icon(
                                Icons.close,
                                color: Colors.red,
                                size: 18,
                              ),
                              label: const Text(
                                'Rechazar',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: isUpdatingThis
                                  ? null
                                  : () => _updateReservationStatus(
                                        r.id,
                                        'Aprobada',
                                      ),
                              icon: const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade700,
                              ),
                              label: Text(
                                isUpdatingThis ? 'Guardando...' : 'Aprobar',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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
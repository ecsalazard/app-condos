import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/reservation_model.dart';
import '../../core/utils/building_context.dart';
import 'booking_form_view.dart';
import '../../widgets/status_badge.dart';

class SpacesListView extends StatefulWidget {
  final String unitNumber;
  final String userName;

  const SpacesListView({
    super.key,
    required this.unitNumber,
    required this.userName,
  });

  @override
  State<SpacesListView> createState() => _SpacesListViewState();
}

class _SpacesListViewState extends State<SpacesListView> {
  final supabase = Supabase.instance.client;
  late Future<List<ReservationModel>> _reservationsFuture;
  String? _cancellingId;

  @override
  void initState() {
    super.initState();
    _reservationsFuture = _fetchReservations();
    BuildingContext.instance.addListener(_onContextChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onContextChanged);
    super.dispose();
  }

  void _onContextChanged() {
    if (!mounted) return;
    _refreshReservations();
  }

  void _refreshReservations() {
    if (!mounted) return;
    setState(() {
      _reservationsFuture = _fetchReservations();
    });
  }

  Future<List<ReservationModel>> _fetchReservations() async {
    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id']?.toString();
    final unitId = contextData['unit_id']?.toString();

    if (buildingId == null ||
        buildingId.isEmpty ||
        unitId == null ||
        unitId.isEmpty) {
      return [];
    }

    final response = await supabase
        .from('reservations')
        .select()
        .eq('building_id', buildingId)
        .eq('unit_id', unitId)
        .order('date', ascending: false);

    return (response as List)
        .map(
          (json) => ReservationModel.fromJson(Map<String, dynamic>.from(json)),
        )
        .toList();
  }

  Future<void> _openBookingForm() async {
    final bool? created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => BookingFormView(
          unitNumber: widget.unitNumber,
          userName: widget.userName,
        ),
      ),
    );

    if (!mounted) return;
    if (created == true) {
      _refreshReservations();
    }
  }

  Future<void> _cancelReservation(String id) async {
    if (_cancellingId != null) return;
    setState(() => _cancellingId = id);

    try {
      await supabase
          .from('reservations')
          .update({'status': 'Cancelada'})
          .eq('id', id);

      if (!mounted) return;
      setState(() {
        _cancellingId = null;
        _reservationsFuture = _fetchReservations();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reserva cancelada con éxito.'),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _cancellingId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cancelar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  IconData _getSpaceIcon(String spaceName) {
    final normalized = spaceName.toLowerCase();
    if (normalized.contains('fiesta')) return Icons.celebration;
    if (normalized.contains('parrillera') || normalized.contains('churuata')) {
      return Icons.outdoor_grill;
    }
    if (normalized.contains('cancha')) return Icons.sports_tennis;
    if (normalized.contains('piscina') || normalized.contains('terraza')) {
      return Icons.pool;
    }
    return Icons.place;
  }

  bool _canCancelStatus(String status) {
    final normalized = status.trim().toLowerCase();
    return normalized == 'pendiente' || normalized == 'aprobada';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Reserva de Áreas Comunes'),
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
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              color: Colors.orange.shade50,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.orange.shade200),
              ),
              child: const Padding(
                padding: EdgeInsets.all(14.0),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Las reservas están sujetas a disponibilidad y aprobación de la Junta de Condominio.',
                        style: TextStyle(fontSize: 13, color: Colors.black87),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Mis Solicitudes y Reservas',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<List<ReservationModel>>(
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
                          'Error al cargar reservas: ${snapshot.error}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  final reservations = snapshot.data ?? [];

                  if (reservations.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.event_busy_outlined,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Aún no tienes reservas registradas.',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return RefreshIndicator(
                    onRefresh: () async => _refreshReservations(),
                    child: ListView.builder(
                      itemCount: reservations.length,
                      itemBuilder: (context, index) {
                        final res = reservations[index];
                        final bool isCancellingThis = _cancellingId == res.id;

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
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          _getSpaceIcon(res.spaceName),
                                          color: Colors.indigo,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          res.spaceName,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    StatusBadge(status: res.status),
                                  ],
                                ),
                                const Divider(height: 24),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Fecha: ${res.date}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      res.fee > 0
                                          ? 'Tarifa: \$${res.fee.toStringAsFixed(2)}'
                                          : 'Sin costo',
                                      style: TextStyle(
                                        color: Colors.grey[700],
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Horario: ${res.timeSlot}',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 13,
                                  ),
                                ),
                                if (_canCancelStatus(res.status)) ...[
                                  const SizedBox(height: 12),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: isCancellingThis
                                          ? null
                                          : () => _cancelReservation(res.id),
                                      icon: const Icon(
                                        Icons.cancel_outlined,
                                        size: 16,
                                        color: Colors.red,
                                      ),
                                      label: Text(
                                        isCancellingThis
                                            ? 'Cancelando...'
                                            : 'Cancelar Reserva',
                                        style: const TextStyle(
                                          color: Colors.red,
                                        ),
                                      ),
                                    ),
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
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openBookingForm,
        backgroundColor: Colors.orange.shade800,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.event_available),
        label: const Text('Nueva Reserva'),
      ),
    );
  }
}
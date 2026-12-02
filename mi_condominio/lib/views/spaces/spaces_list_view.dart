import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/reservation_model.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor de contexto global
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

  @override
  void initState() {
    super.initState();
    _reservationsFuture = _fetchReservations();
  }

  Future<List<ReservationModel>> _fetchReservations() async {
    // Obtenemos el contexto unificado (soporta residente real y vista previa de superadmin)
    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id'];
    final unitId = contextData['unit_id'];

    if (buildingId == null || unitId == null) return [];

    final response = await supabase
        .from('reservations')
        .select()
        .eq('building_id', buildingId)
        .eq('unit_id', unitId)
        .order('date', ascending: false);

    return (response as List).map((json) => ReservationModel.fromJson(json)).toList();
  }

  void _openBookingForm() async {
    final bool? created = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookingFormView(
          unitNumber: widget.unitNumber,
          userName: widget.userName,
        ),
      ),
    );

    // Si se creó con éxito, recargamos la lista desde Supabase
    if (created == true) {
      setState(() {
        _reservationsFuture = _fetchReservations();
      });
    }
  }

  Future<void> _cancelReservation(String id) async {
    try {
      await supabase.from('reservations').update({
        'status': 'Cancelada',
      }).eq('id', id);

      setState(() {
        _reservationsFuture = _fetchReservations();
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reserva cancelada con éxito.'), backgroundColor: Colors.orange),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cancelar: $e'), backgroundColor: Colors.red),
      );
    }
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
            onPressed: () => setState(() => _reservationsFuture = _fetchReservations()),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner informativo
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

            // Lista de reservas con FutureBuilder conectado a Supabase
            Expanded(
              child: FutureBuilder<List<ReservationModel>>(
                future: _reservationsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(child: Text('Error al cargar reservas: ${snapshot.error}'));
                  }

                  final reservations = snapshot.data ?? [];

                  if (reservations.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.event_busy_outlined, size: 64, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(
                            'Aún no tienes reservas registradas.',
                            style: TextStyle(color: Colors.grey[600], fontSize: 16),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: reservations.length,
                    itemBuilder: (context, index) {
                      final res = reservations[index];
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
                                  Text('Fecha: ${res.date}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w500)),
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
                                    color: Colors.grey[600], fontSize: 13),
                              ),
                              if (res.status == 'Pendiente' ||
                                  res.status == 'Aprobada') ...[
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: () =>
                                        _cancelReservation(res.id),
                                    icon: const Icon(Icons.cancel_outlined,
                                        size: 16, color: Colors.red),
                                    label: const Text(
                                      'Cancelar Reserva',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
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

  IconData _getSpaceIcon(String spaceName) {
    if (spaceName.contains('Fiestas')) return Icons.celebration;
    if (spaceName.contains('Parrillera')) return Icons.outdoor_grill;
    if (spaceName.contains('Cancha')) return Icons.sports_tennis;
    return Icons.place;
  }
}
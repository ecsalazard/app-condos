import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

class CreateReservationView extends StatefulWidget {
  const CreateReservationView({super.key});

  @override
  State<CreateReservationView> createState() => _CreateReservationViewState();
}

class _CreateReservationViewState extends State<CreateReservationView> {
  final _formKey = GlobalKey<FormState>();

  String _selectedArea = 'Salón de Fiestas';
  DateTime _selectedDate = _defaultNextDay();
  bool _isLoading = false;

  final supabase = Supabase.instance.client;

  final List<String> _availableAreas = const [
    'Salón de Fiestas',
    'Churuata',
    'Área de Parrillera',
    'Terraza / Piscina',
  ];

  static DateTime _todayDateOnly() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _defaultNextDay() {
    return _todayDateOnly().add(const Duration(days: 1));
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Future<void> _selectDate(BuildContext context) async {
    final firstDate = _todayDateOnly();
    final lastDate = firstDate.add(const Duration(days: 90));
    final initialDate = _selectedDate.isBefore(firstDate)
        ? firstDate
        : (_selectedDate.isAfter(lastDate) ? lastDate : _selectedDate);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _submitReservation() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw 'No hay sesión de usuario activa.';
      }

      final contextData =
          await BuildingContext.instance.resolveResidentContext();
      final buildingId = contextData['building_id']?.toString();
      final unitId = contextData['unit_id']?.toString();
      final unitLabel =
          (contextData['unit_label']?.toString().trim().isNotEmpty ?? false)
              ? contextData['unit_label'].toString().trim()
              : 'Mi Unidad';

      if (buildingId == null ||
          buildingId.isEmpty ||
          unitId == null ||
          unitId.isEmpty) {
        throw 'Tu cuenta no tiene un apartamento o edificio asociado.';
      }

      final formattedDate = _formatDate(_selectedDate);
      final reservedByName = (user.email != null && user.email!.contains('@'))
          ? user.email!.split('@')[0]
          : 'Residente';

      await supabase.from('reservations').insert({
        'building_id': buildingId,
        'unit_id': unitId,
        'spaceName': _selectedArea,
        'unitNumber': unitLabel,
        'reservedBy': reservedByName,
        'date': formattedDate,
        'timeSlot': '2:00 PM - 10:00 PM',
        'status': 'Pendiente',
        'fee': 0.0,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            '¡Solicitud de reserva enviada con éxito! Espera aprobación.',
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al reservar: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedDate = _formatDate(_selectedDate);
    final validSelectedArea =
        _availableAreas.contains(_selectedArea) ? _selectedArea : _availableAreas.first;

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Reservar Área Social'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.event_available_rounded,
                        size: 56,
                        color: Colors.indigo,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Apartar Espacio Común',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Selecciona el área de tu interés y la fecha deseada para tu evento.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                      const SizedBox(height: 28),
                      DropdownButtonFormField<String>(
                        value: validSelectedArea,
                        decoration: InputDecoration(
                          labelText: 'Área Social *',
                          prefixIcon: const Icon(Icons.meeting_room_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: _availableAreas.map((area) {
                          return DropdownMenuItem(value: area, child: Text(area));
                        }).toList(),
                        onChanged: _isLoading
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => _selectedArea = val);
                                }
                              },
                      ),
                      const SizedBox(height: 20),
                      InkWell(
                        onTap: _isLoading ? null : () => _selectDate(context),
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Fecha del Evento *',
                            prefixIcon: const Icon(Icons.calendar_today_rounded),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            formattedDate,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      CustomButton(
                        text: 'Enviar Solicitud de Reserva',
                        icon: Icons.send_rounded,
                        backgroundColor: Colors.indigo.shade800,
                        isLoading: _isLoading,
                        height: 48,
                        onPressed: _isLoading ? null : _submitReservation,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';

class CreateReservationView extends StatefulWidget {
  const CreateReservationView({super.key});

  @override
  State<CreateReservationView> createState() => _CreateReservationViewState();
}

class _CreateReservationViewState extends State<CreateReservationView> {
  final _formKey = GlobalKey<FormState>();
  
  String _selectedArea = 'Salón de Fiestas';
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  bool _isLoading = false;
  
  final supabase = Supabase.instance.client;

  final List<String> _availableAreas = [
    'Salón de Fiestas',
    'Churuata',
    'Área de Parrillera',
    'Terraza / Piscina',
  ];

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submitReservation() async {
    String formattedDate = "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw 'No hay sesión de usuario activa.';

      // Obtener el building_id y unit_id del perfil del residente
      final profile = await supabase
          .from('profiles')
          .select('building_id, unit_id')
          .eq('id', user.id)
          .single();

      final buildingId = profile['building_id'];
      final unitId = profile['unit_id'];

      if (buildingId == null || unitId == null) {
        throw 'Tu cuenta no tiene un apartamento o edificio asociado.';
      }

      // Insertar la solicitud de reserva en Supabase
        await supabase.from('reservations').insert({
        'building_id': buildingId,
        'unit_id': unitId,
        'spaceName': _selectedArea, // Ej: "Salón de Fiestas"
        'unitNumber': 'Torre A - 201', // O puedes consultarlo de la tabla units si ya lo tienes en el perfil
        'reservedBy': user.email?.split('@')[0] ?? 'Residente', // Nombre del usuario
        'date': formattedDate, // Ej: "2026-06-20"
        'timeSlot': '2:00 PM - 10:00 PM', // El horario seleccionado
        'status': 'Pendiente',
        'fee': 0.0, // Tarifa si aplica
        });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('¡Solicitud de reserva enviada con éxito! Espera aprobación.'),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al reservar: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String formattedDate = "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.event_available_rounded, size: 56, color: Colors.indigo),
                      const SizedBox(height: 16),
                      const Text(
                        'Apartar Espacio Común',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Selecciona el área de tu interés y la fecha deseada para tu evento.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                      const SizedBox(height: 28),

                      // Selector de Área Social
                      DropdownButtonFormField<String>(
                        initialValue: _selectedArea,
                        decoration: InputDecoration(
                          labelText: 'Área Social *',
                          prefixIcon: const Icon(Icons.meeting_room_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        items: _availableAreas.map((area) {
                          return DropdownMenuItem(value: area, child: Text(area));
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedArea = val ?? _availableAreas[0]),
                      ),
                      const SizedBox(height: 20),

                      // Selector de Fecha
                      InkWell(
                        onTap: () => _selectDate(context),
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Fecha del Evento *',
                            prefixIcon: const Icon(Icons.calendar_today_rounded),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text(formattedDate, style: const TextStyle(fontSize: 16)),
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Botón Enviar
                      CustomButton(
                        text: 'Enviar Solicitud de Reserva',
                        icon: Icons.send_rounded,
                        backgroundColor: Colors.indigo.shade800,
                        isLoading: _isLoading,
                        height: 48,
                        onPressed: _submitReservation,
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
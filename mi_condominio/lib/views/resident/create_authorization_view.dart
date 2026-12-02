import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor de contexto global

class CreateAuthorizationView extends StatefulWidget {
  const CreateAuthorizationView({super.key});

  @override
  State<CreateAuthorizationView> createState() => _CreateAuthorizationViewState();
}

class _CreateAuthorizationViewState extends State<CreateAuthorizationView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _idController = TextEditingController();
  
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  final supabase = Supabase.instance.client;

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submitAuthorization() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // 1. Obtenemos el contexto unificado (soporta residente real y vista previa de superadmin)
      final contextData = await BuildingContext.instance.resolveResidentContext();
      final buildingId = contextData['building_id'];
      final unitId = contextData['unit_id'];

      if (buildingId == null || unitId == null) {
        throw 'Tu usuario no tiene un apartamento o edificio asociado.';
      }

      // 2. Insertar autorización en Supabase vinculada al edificio y unidad resueltos
      await supabase.from('visitor_logs').insert({
        'building_id': buildingId,
        'unit_id': unitId,
        'visitor_name': _nameController.text.trim(),
        'visitor_id': _idController.text.trim(),
        'expected_date': _selectedDate.toIso8601String().split('T')[0],
        'status': 'pending',
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('¡Autorización de visita registrada con éxito!'),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _idController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String formattedDate = "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Autorizar Visita'),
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
                      const Icon(Icons.person_add_alt_1_rounded, size: 56, color: Colors.indigo),
                      const SizedBox(height: 16),
                      const Text(
                        'Preautorizar Ingreso',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Registra los datos del visitante para agilizar su acceso en la garita o recepción.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                      const SizedBox(height: 28),

                      // Nombre del Visitante
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Nombre Completo del Visitante *',
                          hintText: 'Ej: Carlos Pérez',
                          prefixIcon: const Icon(Icons.person_outline),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 16),

                      // Cédula / Identificación
                      TextFormField(
                        controller: _idController,
                        decoration: InputDecoration(
                          labelText: 'Cédula o Pasaporte *',
                          hintText: 'Ej: V-12345678',
                          prefixIcon: const Icon(Icons.badge_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 16),

                      // Selector de Fecha
                      InkWell(
                        onTap: () => _selectDate(context),
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Fecha Prevista de Visita *',
                            prefixIcon: const Icon(Icons.calendar_today_rounded),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text(formattedDate, style: const TextStyle(fontSize: 16)),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Botón Enviar
                      CustomButton(
                        text: 'Guardar Autorización',
                        icon: Icons.check_circle_outline_rounded,
                        backgroundColor: Colors.indigo.shade800,
                        isLoading: _isLoading,
                        height: 48,
                        onPressed: _submitAuthorization,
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
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

class BookingFormView extends StatefulWidget {
  final String unitNumber;
  final String userName;

  const BookingFormView({
    super.key,
    required this.unitNumber,
    required this.userName,
  });

  @override
  State<BookingFormView> createState() => _BookingFormViewState();
}

class _BookingFormViewState extends State<BookingFormView> {
  final _formKey = GlobalKey<FormState>();
  final _dateController = TextEditingController();

  String _selectedSpace = 'Salón de Fiestas';
  String _selectedTimeSlot = '2:00 PM - 10:00 PM';
  late String _displayUnitLabel;
  bool _isLoading = false;
  final supabase = Supabase.instance.client;

  final Map<String, double> _spacesCatalog = const {
    'Salón de Fiestas': 50.00,
    'Área de Parrillera': 20.00,
    'Cancha Múltiple': 0.00,
    'Área de Piscina (Evento)': 35.00,
  };

  final List<String> _timeSlots = const [
    '9:00 AM - 2:00 PM',
    '12:00 PM - 6:00 PM',
    '2:00 PM - 10:00 PM',
    'Todo el día (9:00 AM - 10:00 PM)',
  ];

  static DateTime _todayDateOnly() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  DateTime? _parseControllerDate() {
    final parts = _dateController.text.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  @override
  void initState() {
    super.initState();
    _displayUnitLabel = widget.unitNumber;
    final initialDate = _todayDateOnly().add(const Duration(days: 2));
    _dateController.text = _formatDate(initialDate);
    BuildingContext.instance.addListener(_onContextChanged);
    _syncUnitLabelFromContext();
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onContextChanged);
    _dateController.dispose();
    super.dispose();
  }

  void _onContextChanged() {
    if (!mounted) return;
    _syncUnitLabelFromContext();
  }

  Future<void> _syncUnitLabelFromContext() async {
    try {
      final contextData =
          await BuildingContext.instance.resolveResidentContext();
      final resolvedLabel = contextData['unit_label']?.toString().trim();
      if (!mounted) return;
      if (resolvedLabel != null && resolvedLabel.isNotEmpty) {
        setState(() => _displayUnitLabel = resolvedLabel);
      } else if (widget.unitNumber.trim().isNotEmpty) {
        setState(() => _displayUnitLabel = widget.unitNumber.trim());
      }
    } catch (_) {
      // Mantiene el unitNumber recibido por constructor si falla la resolución
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final firstDate = _todayDateOnly();
    final lastDate = firstDate.add(const Duration(days: 180));
    final parsedCurrent = _parseControllerDate() ??
        firstDate.add(const Duration(days: 2));
    final initialDate = parsedCurrent.isBefore(firstDate)
        ? firstDate
        : (parsedCurrent.isAfter(lastDate) ? lastDate : parsedCurrent);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked != null && mounted) {
      setState(() {
        _dateController.text = _formatDate(
          DateTime(picked.year, picked.month, picked.day),
        );
      });
    }
  }

  Future<void> _submitBooking() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final contextData =
          await BuildingContext.instance.resolveResidentContext();
      final buildingId = contextData['building_id']?.toString();
      final unitId = contextData['unit_id']?.toString();
      final rawUnitLabel = contextData['unit_label']?.toString().trim();
      final unitLabel = (rawUnitLabel != null && rawUnitLabel.isNotEmpty)
          ? rawUnitLabel
          : widget.unitNumber;

      if (buildingId == null ||
          buildingId.isEmpty ||
          unitId == null ||
          unitId.isEmpty) {
        throw 'Tu cuenta no tiene un apartamento o edificio asociado.';
      }

      final currentFee = _spacesCatalog[_selectedSpace] ?? 0.0;

      await supabase.from('reservations').insert({
        'building_id': buildingId,
        'unit_id': unitId,
        'spaceName': _selectedSpace,
        'unitNumber': unitLabel,
        'reservedBy': widget.userName,
        'date': _dateController.text.trim(),
        'timeSlot': _selectedTimeSlot,
        'status': 'Pendiente',
        'fee': currentFee,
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

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al enviar reserva: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final validSpace = _spacesCatalog.containsKey(_selectedSpace)
        ? _selectedSpace
        : _spacesCatalog.keys.first;
    final validSlot = _timeSlots.contains(_selectedTimeSlot)
        ? _selectedTimeSlot
        : _timeSlots.first;
    final currentFee = _spacesCatalog[validSpace] ?? 0.0;

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Solicitar Reserva de Espacio'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Nueva Solicitud',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Unidad: $_displayUnitLabel',
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                      const SizedBox(height: 24),
                      DropdownButtonFormField<String>(
                        value: validSpace,
                        decoration: InputDecoration(
                          labelText: 'Área Común',
                          prefixIcon: const Icon(Icons.place_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: _spacesCatalog.keys.map((String space) {
                          return DropdownMenuItem<String>(
                            value: space,
                            child: Text(space),
                          );
                        }).toList(),
                        onChanged: _isLoading
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => _selectedSpace = val);
                                }
                              },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _dateController,
                        readOnly: true,
                        enabled: !_isLoading,
                        onTap: _isLoading ? null : () => _selectDate(context),
                        decoration: InputDecoration(
                          labelText: 'Fecha del Evento',
                          prefixIcon: const Icon(Icons.calendar_today_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Selecciona una fecha'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: validSlot,
                        decoration: InputDecoration(
                          labelText: 'Bloque Horario',
                          prefixIcon: const Icon(Icons.access_time),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: _timeSlots.map((String slot) {
                          return DropdownMenuItem<String>(
                            value: slot,
                            child: Text(slot, overflow: TextOverflow.ellipsis),
                          );
                        }).toList(),
                        onChanged: _isLoading
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => _selectedTimeSlot = val);
                                }
                              },
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.indigo.shade100),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Tarifa / Depósito:',
                              style: TextStyle(fontWeight: FontWeight.w500),
                            ),
                            Text(
                              currentFee > 0
                                  ? '\$${currentFee.toStringAsFixed(2)} USD'
                                  : 'Gratuito',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.indigo,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      CustomButton(
                        text: 'Enviar Solicitud',
                        icon: Icons.event_available,
                        backgroundColor: Colors.orange.shade800,
                        isLoading: _isLoading,
                        onPressed: _isLoading ? null : _submitBooking,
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
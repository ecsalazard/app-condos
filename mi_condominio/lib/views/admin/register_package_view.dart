import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

class RegisterPackageView extends StatefulWidget {
  const RegisterPackageView({super.key});

  @override
  State<RegisterPackageView> createState() => _RegisterPackageViewState();
}

class _RegisterPackageViewState extends State<RegisterPackageView> {
  final _formKey = GlobalKey<FormState>();
  final _trackingController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _selectedCourier = 'Zoom';
  String? _selectedUnitId;
  List> _units = [];

  bool _isLoadingUnits = true;
  bool _isSaving = false;
  final supabase = Supabase.instance.client;

  final List<String> _couriers = const [
    'Zoom',
    'MRW',
    'Tealca',
    'Domesa',
    'Liberty Express',
    'Delivery / Mercado',
    'Otro',
  ];

  @override
  void initState() {
    super.initState();
    _loadUnits();
    BuildingContext.instance.addListener(_onBuildingChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingChanged);
    _trackingController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _onBuildingChanged() {
    if (!mounted) return;
    setState(() {
      _isLoadingUnits = true;
      _selectedUnitId = null;
      _units = [];
    });
    _loadUnits();
  }

  Future<void> _loadUnits() async {
    try {
      final buildingId =
          BuildingContext.instance.selectedBuildingId?.toString().trim();
      if (buildingId == null || buildingId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _units = [];
          _selectedUnitId = null;
          _isLoadingUnits = false;
        });
        return;
      }

      final response = await supabase
          .from('units')
          .select('id, tower, unit_number')
          .eq('building_id', buildingId)
          .order('unit_number', ascending: true);

      if (!mounted) return;

      final loadedUnits = (response as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      setState(() {
        _units = loadedUnits;
        _selectedUnitId =
            loadedUnits.isNotEmpty ? loadedUnits.first['id']?.toString() : null;
        _isLoadingUnits = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingUnits = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar apartamentos: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _savePackage() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate() || _selectedUnitId == null) return;

    setState(() => _isSaving = true);

    try {
      final buildingId =
          BuildingContext.instance.selectedBuildingId?.toString().trim();
      if (buildingId == null || buildingId.isEmpty) {
        throw 'No hay un edificio seleccionado.';
      }

      final unitId = _selectedUnitId!.trim();
      if (unitId.isEmpty) {
        throw 'Selecciona un apartamento válido.';
      }

      final trackingText = _trackingController.text.trim();
      final courierToSave =
          _couriers.contains(_selectedCourier) ? _selectedCourier : 'Zoom';

      await supabase.from('packages').insert({
        'building_id': buildingId,
        'unit_id': unitId,
        'courier': courierToSave,
        'tracking_code': trackingText.isEmpty ? null : trackingText,
        'description': _descriptionController.text.trim(),
        'status': 'pending',
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('¡Paquete registrado y notificado al residente!'),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al registrar: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final validCourier =
        _couriers.contains(_selectedCourier) ? _selectedCourier : 'Zoom';

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Registrar Paquete / Encomienda'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: _isLoadingUnits
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 550),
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
                              Icons.inventory_2_rounded,
                              size: 56,
                              color: Colors.indigo,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Recepción de Paquetería',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.indigo,
                              ),
                            ),
                            const SizedBox(height: 24),
                            _units.isEmpty
                                ? Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.amber.shade200,
                                      ),
                                    ),
                                    child: Text(
                                      'No hay unidades registradas en este edificio.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.amber.shade800,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  )
                                : DropdownButtonFormField<String>(
                                    initialValue: _selectedUnitId,
                                    decoration: InputDecoration(
                                      labelText: 'Apartamento Destinatario *',
                                      prefixIcon: const Icon(
                                        Icons.door_front_door_outlined,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    items: _units.map((unit) {
                                      final unitId = unit['id']?.toString() ?? '';
                                      final tower =
                                          unit['tower']?.toString().trim() ?? '';
                                      final unitNumber =
                                          unit['unit_number']?.toString().trim() ??
                                              '';
                                      final label = tower.isNotEmpty &&
                                              tower != 'Única'
                                          ? '$tower - $unitNumber'
                                          : unitNumber;
                                      return DropdownMenuItem<String>(
                                        value: unitId,
                                        child: Text(label),
                                      );
                                    }).toList(),
                                    onChanged: _isSaving
                                        ? null
                                        : (val) =>
                                            setState(() => _selectedUnitId = val),
                                    validator: (v) => (v == null || v.isEmpty)
                                        ? 'Selecciona un apartamento'
                                        : null,
                                  ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              initialValue: validCourier,
                              decoration: InputDecoration(
                                labelText: 'Empresa de Envío / Courier *',
                                prefixIcon: const Icon(
                                  Icons.local_shipping_outlined,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              items: _couriers.map((c) {
                                return DropdownMenuItem(value: c, child: Text(c));
                              }).toList(),
                              onChanged: _isSaving
                                  ? null
                                  : (val) {
                                      if (val != null) {
                                        setState(() => _selectedCourier = val);
                                      }
                                    },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _trackingController,
                              enabled: !_isSaving,
                              decoration: InputDecoration(
                                labelText: 'N° de Guía o Referencia (Opcional)',
                                hintText: 'Ej: 123456789',
                                prefixIcon: const Icon(Icons.qr_code_rounded),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _descriptionController,
                              enabled: !_isSaving,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: 'Descripción / Observaciones *',
                                hintText:
                                    'Ej: Caja pequeña, sobre sellado, bolsa de farmacia...',
                                prefixIcon: const Icon(
                                  Icons.description_outlined,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Ingresa una descripción'
                                  : null,
                            ),
                            const SizedBox(height: 28),
                            CustomButton(
                              text: 'Registrar Recepción',
                              icon: Icons.check_circle_outline_rounded,
                              backgroundColor: _units.isEmpty
                                  ? Colors.grey
                                  : Colors.indigo.shade800,
                              isLoading: _isSaving,
                              height: 48,
                              onPressed: (_units.isEmpty || _isSaving)
                                  ? null
                                  : _savePackage,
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
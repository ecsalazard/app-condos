import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';
import '../dashboard/admin_dashboard_view.dart';

class BuildingSetupView extends StatefulWidget {
  final String adminEmail;

  const BuildingSetupView({super.key, required this.adminEmail});

  @override
  State<BuildingSetupView> createState() => _BuildingSetupViewState();
}

class _BuildingSetupViewState extends State<BuildingSetupView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _taxIdController = TextEditingController();
  final _addressController = TextEditingController();
  final _towersController = TextEditingController(text: '1');

  final _floorsController = TextEditingController(text: '8');
  final _unitsPerFloorController = TextEditingController(text: '4');
  String _nomenclatureType = 'standard';

  bool _hasPenthouse = false;
  final _penthouseCountController = TextEditingController(text: '2');

  bool _hasCommercial = false;
  final _commercialCountController = TextEditingController(text: '2');
  final _commercialShareController = TextEditingController(text: '15.0');

  bool _isLoading = false;

  double? _parseDecimal(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed.isNaN || parsed.isInfinite) return null;
    return parsed;
  }

  String? _validatePositiveInt(String? v) {
    if (v == null || v.trim().isEmpty) return 'Requerido';
    final parsed = int.tryParse(v.trim());
    if (parsed == null || parsed <= 0) return 'Debe ser mayor a 0';
    return null;
  }

  String? _validateNonNegativeInt(String? v) {
    if (v == null || v.trim().isEmpty) return 'Requerido';
    final parsed = int.tryParse(v.trim());
    if (parsed == null || parsed < 0) return 'No puede ser negativo';
    return null;
  }

  String? _validateCommercialShare(String? v) {
    if (v == null || v.trim().isEmpty) return 'Requerido';
    final parsed = _parseDecimal(v);
    if (parsed == null || parsed < 0 || parsed >= 100) {
      return 'Debe estar entre 0 y 99.9';
    }
    return null;
  }

  Future<void> _saveBuilding() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw 'No hay una sesión de usuario activa.';
      }

      final int towersCount = int.tryParse(_towersController.text.trim()) ?? 1;
      final int floors = int.tryParse(_floorsController.text.trim()) ?? 1;
      final int unitsPerFloor =
          int.tryParse(_unitsPerFloorController.text.trim()) ?? 1;

      final int phCount = _hasPenthouse
          ? (int.tryParse(_penthouseCountController.text.trim()) ?? 0)
          : 0;
      final int commCount = _hasCommercial
          ? (int.tryParse(_commercialCountController.text.trim()) ?? 0)
          : 0;
      final double commShare = _hasCommercial
          ? (_parseDecimal(_commercialShareController.text) ?? 0.0)
          : 0.0;

      if (towersCount <= 0 || floors <= 0 || unitsPerFloor <= 0) {
        throw 'Las cantidades de torres, pisos y apartamentos por piso deben ser mayores a 0.';
      }

      if (_hasCommercial && commCount > 0 && (commShare < 0 || commShare >= 100)) {
        throw 'El porcentaje de gasto comercial debe ser menor a 100%.';
      }

      final double commercialPool = commCount > 0 ? commShare : 0.0;
      final double residentialPool = 100.0 - commercialPool;

      final int totalResidentialUnits =
          ((floors * unitsPerFloor) * towersCount) + phCount;
      if (totalResidentialUnits <= 0) {
        throw 'Debe existir al menos una unidad residencial.';
      }

      final double aliquotPerResidential =
          residentialPool / totalResidentialUnits;
      final double aliquotPerCommercial =
          commCount > 0 ? (commercialPool / commCount) : 0.0;

      final List> unitsToInsert = [];
      int sequentialCounter = 1;

      for (int t = 1; t <= towersCount; t++) {
        final String towerName = towersCount == 1 ? 'Única' : 'Torre $t';

        for (int floor = 1; floor <= floors; floor++) {
          for (int unitInFloor = 1; unitInFloor <= unitsPerFloor; unitInFloor++) {
            String unitNumber;

            switch (_nomenclatureType) {
              case 'dash':
                unitNumber = '$floor-$unitInFloor';
                break;
              case 'sequential':
                unitNumber = '$sequentialCounter';
                break;
              case 'standard':
              default:
                unitNumber =
                    '$floor${unitInFloor.toString().padLeft(2, '0')}';
                break;
            }

            unitsToInsert.add({
              'tower': towerName,
              'unit_number': 'Apto $unitNumber',
              'aliquot': aliquotPerResidential.toStringAsFixed(4),
              'status': 'Al día',
            });

            sequentialCounter++;
          }
        }

        if (_hasPenthouse && t == 1 && phCount > 0) {
          for (int ph = 1; ph <= phCount; ph++) {
            unitsToInsert.add({
              'tower': towerName,
              'unit_number': 'PH-$ph',
              'aliquot': aliquotPerResidential.toStringAsFixed(4),
              'status': 'Al día',
            });
          }
        }

        if (_hasCommercial && t == 1 && commCount > 0) {
          for (int comm = 1; comm <= commCount; comm++) {
            unitsToInsert.add({
              'tower': '$towerName (Comercial)',
              'unit_number': 'Local $comm',
              'aliquot': aliquotPerCommercial.toStringAsFixed(4),
              'status': 'Al día',
            });
          }
        }
      }

      final buildingResponse = await supabase
          .from('buildings')
          .insert({
            'name': _nameController.text.trim(),
            'tax_id': _taxIdController.text.trim(),
            'address': _addressController.text.trim(),
            'towers_count': towersCount,
            'total_units': unitsToInsert.length,
          })
          .select()
          .single();

      final String buildingId = buildingResponse['id'].toString();

      final defaultFullName = widget.adminEmail.contains('@')
          ? widget.adminEmail.split('@')[0]
          : widget.adminEmail;

      await supabase.from('profiles').upsert({
        'id': user.id,
        'building_id': buildingId,
        'full_name': defaultFullName,
        'email': widget.adminEmail,
        'role': 'admin',
      });

      await supabase.from('admin_buildings').upsert(
        {
          'admin_id': user.id,
          'building_id': buildingId,
        },
        onConflict: 'admin_id, building_id',
      );

      await BuildingContext.instance.loadBuildingsForUser();
      BuildingContext.instance.selectBuilding(buildingId);

      if (unitsToInsert.isNotEmpty) {
        final payloadWithBuilding = unitsToInsert
            .map((u) => {...u, 'building_id': buildingId})
            .toList();
        await supabase.from('units').insert(payloadWithBuilding);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '¡Condominio y ${unitsToInsert.length} unidades generadas correctamente!',
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => AdminDashboardView(userEmail: widget.adminEmail),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al configurar el condominio: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _taxIdController.dispose();
    _addressController.dispose();
    _towersController.dispose();
    _floorsController.dispose();
    _unitsPerFloorController.dispose();
    _penthouseCountController.dispose();
    _commercialCountController.dispose();
    _commercialShareController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Configurar Nuevo Condominio'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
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
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.indigo.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.domain_add,
                              size: 32,
                              color: Colors.indigo.shade900,
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Text(
                                'Configura la estructura física, esquema de numeración y bloques especiales de tu edificio.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _nameController,
                        enabled: !_isLoading,
                        decoration: InputDecoration(
                          labelText: 'Nombre del Edificio / Conjunto *',
                          hintText: 'Ej: Residencias Parque Ávila',
                          prefixIcon: const Icon(Icons.apartment),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (val) => (val == null || val.trim().isEmpty)
                            ? 'Requerido'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _taxIdController,
                              enabled: !_isLoading,
                              decoration: InputDecoration(
                                labelText: 'RIF / Identificación Fiscal',
                                hintText: 'Ej: J-12345678-9',
                                prefixIcon: const Icon(Icons.badge_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _towersController,
                              enabled: !_isLoading,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'N° de Torres *',
                                prefixIcon: const Icon(Icons.business),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: _validatePositiveInt,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _addressController,
                        enabled: !_isLoading,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'Dirección / Ubicación',
                          hintText: 'Ej: Av. Principal, Los Palos Grandes',
                          prefixIcon: const Icon(Icons.location_on_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 10),
                      const Text(
                        'Estructura y Nomenclatura de Unidades',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _nomenclatureType,
                        decoration: InputDecoration(
                          labelText: 'Patrón de Numeración de Apartamentos',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'standard',
                            child: Text(
                              'Estándar (Ej: 101, 204 - Piso + Apto)',
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'dash',
                            child: Text(
                              'Con Guion (Ej: 1-1, 4-2 - Piso-Apto)',
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'sequential',
                            child: Text(
                              'Secuencial Continua (Ej: 13, 24 - Num. Única)',
                            ),
                          ),
                        ],
                        onChanged: _isLoading
                            ? null
                            : (val) => setState(
                                () => _nomenclatureType = val ?? 'standard',
                              ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _floorsController,
                              enabled: !_isLoading,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Total de Pisos *',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: _validatePositiveInt,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _unitsPerFloorController,
                              enabled: !_isLoading,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Aptos por Piso *',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: _validatePositiveInt,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        title: const Text(
                          '¿Posee Penthouses?',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                        value: _hasPenthouse,
                        activeThumbColor: Colors.indigo,
                        onChanged: _isLoading
                            ? null
                            : (val) => setState(() => _hasPenthouse = val),
                      ),
                      if (_hasPenthouse) ...[
                        TextFormField(
                          controller: _penthouseCountController,
                          enabled: !_isLoading,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Cantidad de Penthouses',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: _validateNonNegativeInt,
                        ),
                        const SizedBox(height: 10),
                      ],
                      SwitchListTile(
                        title: const Text(
                          '¿Posee Locales Comerciales?',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                        value: _hasCommercial,
                        activeThumbColor: Colors.indigo,
                        onChanged: _isLoading
                            ? null
                            : (val) => setState(() => _hasCommercial = val),
                      ),
                      if (_hasCommercial) ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _commercialCountController,
                                enabled: !_isLoading,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Cant. Locales',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                validator: _validateNonNegativeInt,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _commercialShareController,
                                enabled: !_isLoading,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: InputDecoration(
                                  labelText: '% Gasto Comercial Total',
                                  hintText: 'Ej: 15.0',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                validator: _validateCommercialShare,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 28),
                      CustomButton(
                        text: 'Registrar Condominio y Unidades',
                        icon: Icons.save_outlined,
                        backgroundColor: Colors.indigo.shade900,
                        isLoading: _isLoading,
                        height: 48,
                        onPressed: _isLoading ? null : _saveBuilding,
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
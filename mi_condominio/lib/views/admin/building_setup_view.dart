import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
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
  
  // Parámetros avanzados para la estructura de unidades
  final _floorsController = TextEditingController(text: '8');
  final _unitsPerFloorController = TextEditingController(text: '4');
  String _nomenclatureType = 'standard'; // 'standard' (101), 'dash' (4-2), 'sequential' (24)

  // Opciones avanzadas opcionales
  bool _hasPenthouse = false;
  final _penthouseCountController = TextEditingController(text: '2');

  bool _hasCommercial = false;
  final _commercialCountController = TextEditingController(text: '2');
  final _commercialShareController = TextEditingController(text: '15.0'); // % del gasto total

  bool _isLoading = false;

  Future<void> _saveBuilding() async {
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
      final int unitsPerFloor = int.tryParse(_unitsPerFloorController.text.trim()) ?? 1;

      final int phCount = _hasPenthouse ? int.tryParse(_penthouseCountController.text.trim()) ?? 0 : 0;
      final int commCount = _hasCommercial ? int.tryParse(_commercialCountController.text.trim()) ?? 0 : 0;
      final double commShare = _hasCommercial ? double.tryParse(_commercialShareController.text.trim()) ?? 0.0 : 0.0;

      // 1. Insertamos el edificio en la tabla 'buildings'
      final buildingResponse = await supabase.from('buildings').insert({
        'name': _nameController.text.trim(),
        'tax_id': _taxIdController.text.trim(),
        'address': _addressController.text.trim(),
        'towers_count': towersCount,
        'total_units': (floors * unitsPerFloor * towersCount) + phCount + commCount,
      }).select().single();

      final String buildingId = buildingResponse['id'];
      // final int totalUnits = buildingResponse['total_units']; - se comenta, no tiene uso

      // 2. Actualizamos el perfil del usuario actual (Admin)
      await supabase.from('profiles').upsert({
        'id': user.id,
        'building_id': buildingId,
        'full_name': widget.adminEmail.split('@')[0],
        'email': widget.adminEmail,
        'role': 'admin',
      });

      // 3. Cálculos de alícuotas y generación inteligente de unidades
      List<Map<String, dynamic>> unitsToInsert = [];

      double commercialPool = commCount > 0 ? commShare : 0.0;
      double residentialPool = 100.0 - commercialPool;

      int totalResidentialUnits = ((floors * unitsPerFloor) * towersCount) + phCount;
      double aliquotPerResidential = residentialPool / totalResidentialUnits;
      double aliquotPerCommercial = commCount > 0 ? commercialPool / commCount : 0.0;

      int sequentialCounter = 1;

      for (int t = 1; t <= towersCount; t++) {
        String towerName = towersCount == 1 ? 'Única' : 'Torre $t';

        // A. Generar Pisos Residenciales Estándar
        for (int floor = 1; floor <= floors; floor++) {
          for (int unitInFloor = 1; unitInFloor <= unitsPerFloor; unitInFloor++) {
            String unitNumber;

            switch (_nomenclatureType) {
              case 'dash':
                unitNumber = '$floor-$unitInFloor'; // Ej: 4-2
                break;
              case 'sequential':
                unitNumber = '$sequentialCounter'; // Ej: 24
                break;
              case 'standard':
              default:
                unitNumber = '$floor${unitInFloor.toString().padLeft(2, '0')}'; // Ej: 402
                break;
            }

            unitsToInsert.add({
              'building_id': buildingId,
              'tower': towerName,
              'unit_number': 'Apto $unitNumber',
              'aliquot': aliquotPerResidential.toStringAsFixed(4),
              'status': 'Al día',
            });

            sequentialCounter++;
          }
        }

        // B. Generar Penthouses (si aplica para esta torre/edificio)
        if (_hasPenthouse && t == 1) { // Por lo general se concentran o se distribuyen en la torre principal
          for (int ph = 1; ph <= phCount; ph++) {
            unitsToInsert.add({
              'building_id': buildingId,
              'tower': towerName,
              'unit_number': 'PH-$ph',
              'aliquot': aliquotPerResidential.toStringAsFixed(4),
              'status': 'Al día',
            });
          }
        }

        // C. Generar Locales Comerciales (si aplica)
        if (_hasCommercial && t == 1) {
          for (int comm = 1; comm <= commCount; comm++) {
            unitsToInsert.add({
              'building_id': buildingId,
              'tower': '$towerName (Comercial)',
              'unit_number': 'Local $comm',
              'aliquot': aliquotPerCommercial.toStringAsFixed(4),
              'status': 'Al día',
            });
          }
        }
      }

      if (unitsToInsert.isNotEmpty) {
        await supabase.from('units').insert(unitsToInsert);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('¡Condominio y ${unitsToInsert.length} unidades generadas correctamente!'),
          backgroundColor: Colors.green.shade700,
        ),
      );

      // Redirigimos al Panel de Administración con tu misma ruta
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
                      // Encabezado
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.indigo.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.domain_add, size: 32, color: Colors.indigo.shade900),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Text(
                                'Configura la estructura física, esquema de numeración y bloques especiales de tu edificio.',
                                style: TextStyle(fontSize: 13, color: Colors.black87),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Nombre del Edificio
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Nombre del Edificio / Conjunto *',
                          hintText: 'Ej: Residencias Parque Ávila',
                          prefixIcon: const Icon(Icons.apartment),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 16),

                      // RIF y Dirección en fila
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _taxIdController,
                              decoration: InputDecoration(
                                labelText: 'RIF / Identificación Fiscal',
                                hintText: 'Ej: J-12345678-9',
                                prefixIcon: const Icon(Icons.badge_outlined),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _towersController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'N° de Torres *',
                                prefixIcon: const Icon(Icons.business),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              validator: (v) => v == null || int.tryParse(v) == null ? 'Requerido' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Dirección Física
                      TextFormField(
                        controller: _addressController,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'Dirección / Ubicación',
                          hintText: 'Ej: Av. Principal, Los Palos Grandes',
                          prefixIcon: const Icon(Icons.location_on_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 10),
                      const Text(
                        'Estructura y Nomenclatura de Unidades',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.indigo),
                      ),
                      const SizedBox(height: 16),

                      // Patrón de Nomenclatura
                      DropdownButtonFormField<String>(
                        initialValue: _nomenclatureType,
                        decoration: InputDecoration(
                          labelText: 'Patrón de Numeración de Apartamentos',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'standard', child: Text('Estándar (Ej: 101, 204 - Piso + Apto)')),
                          DropdownMenuItem(value: 'dash', child: Text('Con Guion (Ej: 1-1, 4-2 - Piso-Apto)')),
                          DropdownMenuItem(value: 'sequential', child: Text('Secuencial Continua (Ej: 13, 24 - Num. Única)')),
                        ],
                        onChanged: (val) => setState(() => _nomenclatureType = val ?? 'standard'),
                      ),
                      const SizedBox(height: 16),

                      // Pisos y Aptos por piso
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _floorsController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Total de Pisos *',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              validator: (v) => v == null || int.tryParse(v) == null ? 'Requerido' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _unitsPerFloorController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Aptos por Piso *',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              validator: (v) => v == null || int.tryParse(v) == null ? 'Requerido' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Switch Penthouses
                      SwitchListTile(
                        title: const Text('¿Posee Penthouses?', style: TextStyle(fontWeight: FontWeight.w500)),
                        value: _hasPenthouse,
                        activeThumbColor: Colors.indigo,
                        onChanged: (val) => setState(() => _hasPenthouse = val),
                      ),
                      if (_hasPenthouse) ...[
                        TextFormField(
                          controller: _penthouseCountController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Cantidad de Penthouses',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                      // Switch Locales Comerciales
                      SwitchListTile(
                        title: const Text('¿Posee Locales Comerciales?', style: TextStyle(fontWeight: FontWeight.w500)),
                        value: _hasCommercial,
                        activeThumbColor: Colors.indigo,
                        onChanged: (val) => setState(() => _hasCommercial = val),
                      ),
                      if (_hasCommercial) ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _commercialCountController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Cant. Locales',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _commercialShareController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  labelText: '% Gasto Comercial Total',
                                  hintText: 'Ej: 15.0',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 28),

                      // Botón de guardar
                      CustomButton(
                        text: 'Registrar Condominio y Unidades',
                        icon: Icons.save_outlined,
                        backgroundColor: Colors.indigo.shade900,
                        isLoading: _isLoading,
                        height: 48,
                        onPressed: _saveBuilding,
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
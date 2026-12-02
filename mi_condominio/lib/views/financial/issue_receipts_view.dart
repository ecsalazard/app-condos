import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/unit_model.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor global de edificios

class IssueReceiptsView extends StatefulWidget {
  const IssueReceiptsView({super.key});

  @override
  State<IssueReceiptsView> createState() => _IssueReceiptsViewState();
}

class _IssueReceiptsViewState extends State<IssueReceiptsView> {
  final _formKey = GlobalKey<FormState>();
  final _periodController = TextEditingController(text: 'Junio 2026');
  final _totalExpenseController = TextEditingController();
  final _dueDateController = TextEditingController(text: '2026-06-30');

  double _totalMonthlyExpense = 0.0;
  bool _isGenerating = false;
  bool _isLoadingUnits = true;

  final supabase = Supabase.instance.client;
  List<UnitModel> _units = [];

  @override
  void initState() {
    super.initState();
    _fetchUnitsFromSupabase();

    // Escuchamos si el superadmin cambia de edificio arriba para recargar automáticamente
    BuildingContext.instance.addListener(_onBuildingChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingChanged);
    _periodController.dispose();
    _totalExpenseController.dispose();
    _dueDateController.dispose();
    super.dispose();
  }

  void _onBuildingChanged() {
    if (mounted) {
      setState(() => _isLoadingUnits = true);
      _fetchUnitsFromSupabase();
    }
  }

  // 1. Consultar las unidades reales desde Supabase usando el contexto global
  Future<void> _fetchUnitsFromSupabase() async {
    try {
      final buildingId = BuildingContext.instance.selectedBuildingId;
      if (buildingId == null) {
        setState(() {
          _units = [];
          _isLoadingUnits = false;
        });
        return;
      }

      // Consultamos las unidades de este edificio específico
      final response = await supabase
          .from('units')
          .select()
          .eq('building_id', buildingId)
          .order('tower', ascending: true)
          .order('unit_number', ascending: true);

      if (!mounted) return;

      setState(() {
        _units = (response as List).map((json) {
          return UnitModel(
            id: json['id'],
            towerName: json['tower'] ?? 'Única',
            unitNumber: json['unit_number'],
            ownerName: json['owner_name'] ?? 'Propietario',
            ownerEmail: json['owner_email'] ?? '',
            participationCoefficient: double.tryParse(json['aliquot'].toString()) != null
                ? double.parse(json['aliquot'].toString()) / 100
                : 0.25,
            status: json['status'] ?? 'Al día',
          );
        }).toList();
        _isLoadingUnits = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingUnits = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cargar unidades: $e'), backgroundColor: Colors.red),
      );
    }
  }

  // 2. Generar e insertar los recibos masivamente usando el buildingId activo
  Future<void> _generateReceipts() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isGenerating = true);

      try {
        final buildingId = BuildingContext.instance.selectedBuildingId;
        if (buildingId == null) throw 'No hay un edificio seleccionado';

        final period = _periodController.text.trim();
        final dueDate = _dueDateController.text.trim();

        List<Map<String, dynamic>> receiptsToInsert = [];

        for (var unit in _units) {
          double unitQuota = _totalMonthlyExpense * unit.participationCoefficient;

          receiptsToInsert.add({
            'building_id': buildingId,
            'unit_id': unit.id,
            'period': period,
            'amount': unitQuota.toStringAsFixed(2),
            'status': 'pending',
            'due_date': dueDate,
          });
        }

        // Insertamos en la tabla 'receipts' de Supabase
        await supabase.from('receipts').insert(receiptsToInsert);

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '¡${_units.length} recibos emitidos y guardados para $period!',
            ),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pop(context);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al emitir recibos: $e'), backgroundColor: Colors.red),
        );
      } finally {
        if (mounted) setState(() => _isGenerating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Emisión de Recibos de Cobro'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: _isLoadingUnits
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Datos de Facturación Mensual',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.indigo,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _periodController,
                                        decoration: InputDecoration(
                                          labelText: 'Periodo a Facturar',
                                          hintText: 'Ej: Junio 2026',
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                        ),
                                        validator: (v) =>
                                            v!.isEmpty ? 'Requerido' : null,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _dueDateController,
                                        decoration: InputDecoration(
                                          labelText: 'Fecha Límite de Pago',
                                          hintText: 'AAAA-MM-DD',
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                        ),
                                        validator: (v) =>
                                            v!.isEmpty ? 'Requerido' : null,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _totalExpenseController,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: 'Gasto Común Total del Mes (USD)',
                                    hintText: 'Ej: 1500.00',
                                    prefixIcon: const Icon(Icons.calculate_outlined),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onChanged: (value) {
                                    setState(() {
                                      _totalMonthlyExpense =
                                          double.tryParse(value) ?? 0.0;
                                    });
                                  },
                                  validator: (v) {
                                    if (v == null || v.isEmpty) {
                                      return 'Ingresa el monto total de gastos';
                                    }
                                    if ((double.tryParse(v) ?? 0) <= 0) {
                                      return 'El monto debe ser mayor a 0';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Vista Previa por Unidad',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${_units.length} unidades',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _units.isEmpty
                              ? const Center(
                                  child: Text('No hay unidades registradas en este edificio.'),
                                )
                              : ListView.builder(
                                  itemCount: _units.length,
                                  itemBuilder: (context, index) {
                                    final unit = _units[index];
                                    final unitQuota =
                                        _totalMonthlyExpense * unit.participationCoefficient;
                                    final percentage =
                                        (unit.participationCoefficient * 100).toStringAsFixed(1);

                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: Colors.teal.shade50,
                                          child: const Icon(
                                            Icons.apartment,
                                            color: Colors.teal,
                                          ),
                                        ),
                                        title: Text(
                                          '${unit.towerName} - ${unit.unitNumber}',
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        subtitle: Text(
                                          '${unit.ownerName} • Coeficiente: $percentage%',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        trailing: Text(
                                          '\$${unitQuota.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.indigo,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                        const SizedBox(height: 16),
                        CustomButton(
                           text: 'Emitir y Publicar Recibos del Mes',
                           icon: Icons.send_rounded,
                           backgroundColor: Colors.teal,
                           isLoading: _isGenerating,
                           onPressed: _generateReceipts,
                        )
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
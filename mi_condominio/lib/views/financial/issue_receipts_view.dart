import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/unit_model.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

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
  String? _lastBuildingId;

  final supabase = Supabase.instance.client;
  List<UnitModel> _units = [];

  @override
  void initState() {
    super.initState();
    _lastBuildingId = BuildingContext.instance.selectedBuildingId;
    _fetchUnitsFromSupabase();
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
    final currentBuildingId = BuildingContext.instance.selectedBuildingId;
    if (mounted && currentBuildingId != _lastBuildingId) {
      _lastBuildingId = currentBuildingId;
      setState(() => _isLoadingUnits = true);
      _fetchUnitsFromSupabase();
    }
  }

  double? _parseDecimal(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.replaceAll(',', '.').trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  double _parseAliquotCoefficient(dynamic rawAliquot) {
    if (rawAliquot == null) return 0.25;
    final parsed = rawAliquot is num
        ? rawAliquot.toDouble()
        : double.tryParse(rawAliquot.toString().replaceAll(',', '.').trim());
    if (parsed == null) return 0.25;
    return parsed / 100;
  }

  Future<void> _fetchUnitsFromSupabase() async {
    try {
      final buildingId = BuildingContext.instance.selectedBuildingId;
      _lastBuildingId = buildingId;

      if (buildingId == null || buildingId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _units = [];
          _isLoadingUnits = false;
        });
        return;
      }

      final response = await supabase
          .from('units')
          .select()
          .eq('building_id', buildingId)
          .order('tower', ascending: true)
          .order('unit_number', ascending: true);

      if (!mounted) return;

      final loadedUnits = (response as List)
          .map((raw) => Map<String, dynamic>.from(raw))
          .map((json) {
            return UnitModel(
              id: (json['id'] ?? '').toString(),
              towerName: (json['tower'] ?? 'Única').toString(),
              unitNumber: (json['unit_number'] ?? 'N/A').toString(),
              ownerName: (json['owner_name'] ?? 'Propietario').toString(),
              ownerEmail: (json['owner_email'] ?? '').toString(),
              participationCoefficient: _parseAliquotCoefficient(json['aliquot']),
              status: (json['status'] ?? 'Al día').toString(),
            );
          })
          .where((u) => u.id.isNotEmpty)
          .toList();

      setState(() {
        _units = loadedUnits;
        _isLoadingUnits = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingUnits = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar unidades: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _generateReceipts() async {
    if (!_formKey.currentState!.validate()) return;

    final buildingId = BuildingContext.instance.selectedBuildingId;
    if (buildingId == null || buildingId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay un edificio seleccionado.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_units.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay unidades registradas para emitir recibos.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isGenerating = true);

    try {
      final period = _periodController.text.trim();
      final dueDate = _dueDateController.text.trim();
      final expenseAmount =
          _parseDecimal(_totalExpenseController.text) ?? _totalMonthlyExpense;

      final List> receiptsToInsert = _units.map((unit) {
        final unitQuota = expenseAmount * unit.participationCoefficient;
        final roundedAmount = double.parse(unitQuota.toStringAsFixed(2));

        return {
          'building_id': buildingId,
          'unit_id': unit.id,
          'period': period,
          'amount': roundedAmount,
          'status': 'pending',
          'due_date': dueDate,
        };
      }).toList();

      await supabase.from('receipts').insert(receiptsToInsert);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '¡${receiptsToInsert.length} recibos emitidos y guardados para $period!',
          ),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al emitir recibos: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isGenerating = false);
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
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        validator: (v) =>
                                            (v == null || v.trim().isEmpty)
                                                ? 'Requerido'
                                                : null,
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
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        validator: (v) =>
                                            (v == null || v.trim().isEmpty)
                                                ? 'Requerido'
                                                : null,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _totalExpenseController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: InputDecoration(
                                    labelText:
                                        'Gasto Común Total del Mes (USD)',
                                    hintText: 'Ej: 1500.00',
                                    prefixIcon:
                                        const Icon(Icons.calculate_outlined),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onChanged: (value) {
                                    setState(() {
                                      _totalMonthlyExpense =
                                          _parseDecimal(value) ?? 0.0;
                                    });
                                  },
                                  validator: (v) {
                                    final parsed = _parseDecimal(v);
                                    if (parsed == null || parsed <= 0) {
                                      return 'Ingresa un monto mayor a 0';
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
                                  child: Text(
                                    'No hay unidades registradas en este edificio.',
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: _units.length,
                                  itemBuilder: (context, index) {
                                    final unit = _units[index];
                                    final unitQuota = _totalMonthlyExpense *
                                        unit.participationCoefficient;
                                    final percentage =
                                        (unit.participationCoefficient * 100)
                                            .toStringAsFixed(1);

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
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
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
                          onPressed: _isGenerating ? null : _generateReceipts,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
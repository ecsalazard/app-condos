import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

class BuildingExpensesView extends StatefulWidget {
  const BuildingExpensesView({super.key});

  @override
  State<BuildingExpensesView> createState() => _BuildingExpensesViewState();
}

class _BuildingExpensesViewState extends State<BuildingExpensesView> {
  final supabase = Supabase.instance.client;
  late Future<List>> _expensesFuture;
  String? _lastBuildingId;

  @override
  void initState() {
    super.initState();
    _lastBuildingId = BuildingContext.instance.selectedBuildingId;
    _expensesFuture = _fetchExpenses();
    BuildingContext.instance.addListener(_onBuildingChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingChanged);
    super.dispose();
  }

  void _onBuildingChanged() {
    final currentBuildingId = BuildingContext.instance.selectedBuildingId;
    if (mounted && currentBuildingId != _lastBuildingId) {
      _lastBuildingId = currentBuildingId;
      setState(() {
        _expensesFuture = _fetchExpenses();
      });
    }
  }

  double _parseAmount(dynamic raw) {
    if (raw is num) return raw.toDouble();
    final cleaned = (raw ?? '').toString().replaceAll(',', '.').trim();
    return double.tryParse(cleaned) ?? 0.0;
  }

  Future<List>> _fetchExpenses() async {
    final buildingId = BuildingContext.instance.selectedBuildingId;
    if (buildingId == null || buildingId.isEmpty) return [];

    final response = await supabase
        .from('building_expenses')
        .select()
        .eq('building_id', buildingId)
        .order('expense_date', ascending: false);

    return (response as List)
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  void _showAddExpenseModal() {
    final providerController = TextEditingController();
    final conceptController = TextEditingController();
    final amountController = TextEditingController();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            top: 24,
            left: 24,
            right: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Registrar Gasto u Operación',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: providerController,
                decoration: InputDecoration(
                  labelText: 'Proveedor / Empresa',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: conceptController,
                decoration: InputDecoration(
                  labelText: 'Concepto del Gasto',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Monto (\$)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: 'Guardar Gasto',
                icon: Icons.save,
                backgroundColor: Colors.purple.shade800,
                height: 44,
                isLoading: isSaving,
                onPressed: isSaving
                    ? null
                    : () async {
                        final provider = providerController.text.trim();
                        final concept = conceptController.text.trim();
                        final parsedAmount = double.tryParse(
                          amountController.text.replaceAll(',', '.').trim(),
                        );

                        if (provider.isEmpty ||
                            parsedAmount == null ||
                            parsedAmount <= 0) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Ingresa un proveedor válido y un monto mayor a 0.',
                              ),
                            ),
                          );
                          return;
                        }

                        final activeBuildingId =
                            BuildingContext.instance.selectedBuildingId;
                        if (activeBuildingId == null ||
                            activeBuildingId.isEmpty) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'No hay un edificio activo seleccionado.',
                              ),
                            ),
                          );
                          return;
                        }

                        setModalState(() => isSaving = true);
                        try {
                          await supabase.from('building_expenses').insert({
                            'building_id': activeBuildingId,
                            'provider_name': provider,
                            'concept': concept,
                            'amount': parsedAmount,
                          });

                          if (!mounted) return;
                          Navigator.of(modalContext).pop();
                          _lastBuildingId = activeBuildingId;
                          setState(() {
                            _expensesFuture = _fetchExpenses();
                          });
                        } catch (e) {
                          if (!mounted) return;
                          setModalState(() => isSaving = false);
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text('Error al guardar gasto: $e'),
                              backgroundColor: Colors.red.shade700,
                            ),
                          );
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      providerController.dispose();
      conceptController.dispose();
      amountController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Proveedores y Gastos'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar gastos',
            onPressed: () {
              _lastBuildingId = BuildingContext.instance.selectedBuildingId;
              setState(() {
                _expensesFuture = _fetchExpenses();
              });
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.purple.shade800,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Registrar Gasto'),
        onPressed: _showAddExpenseModal,
      ),
      body: FutureBuilder<List>>(
        future: _expensesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Error al cargar gastos: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final expenses = snapshot.data ?? [];
          if (expenses.isEmpty) {
            return const Center(child: Text('No hay gastos registrados.'));
          }

          final double totalExpenses = expenses.fold(
            0.0,
            (sum, item) => sum + _parseAmount(item['amount']),
          );

          return Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                color: Colors.purple.shade900,
                child: Column(
                  children: [
                    const Text(
                      'Total Egresos del Mes',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '\$${totalExpenses.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: expenses.length,
                  itemBuilder: (context, index) {
                    final exp = expenses[index];
                    final providerName =
                        (exp['provider_name'] ?? 'Sin proveedor').toString();
                    final concept = (exp['concept'] ?? '').toString();
                    final amount = _parseAmount(exp['amount']);

                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.purple.shade50,
                          child: Icon(
                            Icons.receipt_long,
                            color: Colors.purple.shade800,
                          ),
                        ),
                        title: Text(
                          providerName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(concept),
                        trailing: Text(
                          '\$${amount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Colors.purple,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
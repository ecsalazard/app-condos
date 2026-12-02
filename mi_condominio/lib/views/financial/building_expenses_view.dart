import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor global de edificios

class BuildingExpensesView extends StatefulWidget {
  const BuildingExpensesView({super.key});

  @override
  State<BuildingExpensesView> createState() => _BuildingExpensesViewState();
}

class _BuildingExpensesViewState extends State<BuildingExpensesView> {
  final supabase = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _expensesFuture;

  @override
  void initState() {
    super.initState();
    _expensesFuture = _fetchExpenses();

    // Escuchamos cambios en el selector global de edificios
    BuildingContext.instance.addListener(_onBuildingChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingChanged);
    super.dispose();
  }

  void _onBuildingChanged() {
    if (mounted) {
      setState(() {
        _expensesFuture = _fetchExpenses();
      });
    }
  }

  Future<List<Map<String, dynamic>>> _fetchExpenses() async {
    // 1. Obtenemos el building_id activo directamente del contexto global
    final buildingId = BuildingContext.instance.selectedBuildingId;
    if (buildingId == null) return [];

    // 2. Consultamos los gastos del edificio seleccionado
    final response = await supabase
        .from('building_expenses')
        .select()
        .eq('building_id', buildingId)
        .order('expense_date', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  void _showAddExpenseModal() {
    final providerController = TextEditingController();
    final conceptController = TextEditingController();
    final amountController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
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
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: providerController,
              decoration: InputDecoration(
                labelText: 'Proveedor / Empresa',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: conceptController,
              decoration: InputDecoration(
                labelText: 'Concepto del Gasto',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Monto (\$)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 20),
            CustomButton(
              text: 'Guardar Gasto',
              icon: Icons.save,
              backgroundColor: Colors.purple.shade800,
              height: 44,
              onPressed: () async {
                if (providerController.text.isEmpty || amountController.text.isEmpty) return;

                // Usamos el building_id activo en el contexto global para registrar el gasto
                final activeBuildingId = BuildingContext.instance.selectedBuildingId;
                if (activeBuildingId == null) return;

                await supabase.from('building_expenses').insert({
                  'building_id': activeBuildingId,
                  'provider_name': providerController.text.trim(),
                  'concept': conceptController.text.trim(),
                  'amount': double.parse(amountController.text),
                });

                if (!context.mounted) return;
                Navigator.pop(context);
                setState(() => _expensesFuture = _fetchExpenses());
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Proveedores y Gastos'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.purple.shade800,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Registrar Gasto'),
        onPressed: _showAddExpenseModal,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _expensesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final expenses = snapshot.data ?? [];
          if (expenses.isEmpty) {
            return const Center(child: Text('No hay gastos registrados.'));
          }

          double totalExpenses = expenses.fold(
            0.0,
            (sum, item) => sum + (item['amount'] as num).toDouble(),
          );

          return Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                color: Colors.purple.shade900,
                child: Column(
                  children: [
                    const Text('Total Egresos del Mes', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(
                      '\$${totalExpenses.toStringAsFixed(2)}',
                      style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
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
                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.purple.shade50,
                          child: Icon(Icons.receipt_long, color: Colors.purple.shade800),
                        ),
                        title: Text(exp['provider_name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(exp['concept']),
                        trailing: Text(
                          '\$${(exp['amount'] as num).toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.purple),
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
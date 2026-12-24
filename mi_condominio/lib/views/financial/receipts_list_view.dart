import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/receipt_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_badge.dart';
import '../../core/utils/building_context.dart';
import 'payment_report_view.dart';

class ReceiptsListView extends StatefulWidget {
  const ReceiptsListView({super.key});

  @override
  State<ReceiptsListView> createState() => _ReceiptsListViewState();
}

class _ReceiptsListViewState extends State<ReceiptsListView> {
  final supabase = Supabase.instance.client;
  late Future<List<ReceiptModel>> _receiptsFuture;

  @override
  void initState() {
    super.initState();
    _receiptsFuture = _fetchMyReceipts();
    BuildingContext.instance.addListener(_onContextChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onContextChanged);
    super.dispose();
  }

  void _onContextChanged() {
    if (mounted) {
      _refreshReceipts();
    }
  }

  Future<List<ReceiptModel>> _fetchMyReceipts() async {
    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id']?.toString();
    final unitId = contextData['unit_id']?.toString();

    if (buildingId == null ||
        buildingId.isEmpty ||
        unitId == null ||
        unitId.isEmpty) {
      return [];
    }

    final response = await supabase
        .from('receipts')
        .select()
        .eq('building_id', buildingId)
        .eq('unit_id', unitId)
        .order('due_date', ascending: false);

    return (response as List)
        .map((json) => ReceiptModel.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }

  void _refreshReceipts() {
    if (!mounted) return;
    setState(() {
      _receiptsFuture = _fetchMyReceipts();
    });
  }

  String _mapStatusLabel(String status) {
    switch (status.trim().toLowerCase()) {
      case 'paid':
      case 'pagado':
      case 'conciliado':
        return 'Pagado';
      case 'under_review':
      case 'en revisión':
      case 'en revision':
        return 'En revisión';
      case 'pending':
      case 'pendiente':
      default:
        return 'Pendiente';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Mis Recibos de Condominio'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar recibos',
            onPressed: _refreshReceipts,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: Column(
            children: [
              Expanded(
                child: FutureBuilder<List<ReceiptModel>>(
                  future: _receiptsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            'Error al cargar recibos: ${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }

                    final receipts = snapshot.data ?? [];

                    if (receipts.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No tienes recibos emitidos aún.',
                              style: TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                          ],
                        ),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: () async => _refreshReceipts(),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: receipts.length,
                        itemBuilder: (context, index) {
                          final receipt = receipts[index];
                          final normalizedStatus =
                              receipt.status.trim().toLowerCase();
                          final isPaid = normalizedStatus == 'paid' ||
                              normalizedStatus == 'pagado' ||
                              normalizedStatus == 'conciliado';

                          return Card(
                            elevation: 1,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: isPaid
                                    ? Colors.green.shade50
                                    : Colors.indigo.shade50,
                                child: Icon(
                                  isPaid ? Icons.check_circle : Icons.receipt,
                                  color: isPaid
                                      ? Colors.green
                                      : Colors.indigo.shade900,
                                ),
                              ),
                              title: Text(
                                receipt.period,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              subtitle: Text(
                                'Vence: ${receipt.dueDate}\nMonto: \$${receipt.amount.toStringAsFixed(2)}',
                              ),
                              isThreeLine: true,
                              trailing: StatusBadge(
                                status: _mapStatusLabel(receipt.status),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: CustomButton(
                  text: 'Reportar Nuevo Pago',
                  icon: Icons.payment_rounded,
                  backgroundColor: Colors.indigo.shade800,
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PaymentReportView(),
                      ),
                    );
                    _refreshReceipts();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
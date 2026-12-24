import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/payment_model.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

class AdminLedgerView extends StatefulWidget {
  const AdminLedgerView({super.key});

  @override
  State<AdminLedgerView> createState() => _AdminLedgerViewState();
}

class _AdminLedgerViewState extends State<AdminLedgerView> {
  final supabase = Supabase.instance.client;
  late Future<List<PaymentModel>> _ledgerFuture;
  String? _lastBuildingId;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _lastBuildingId = BuildingContext.instance.selectedBuildingId;
    _ledgerFuture = _fetchLedgerPayments();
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
      _refreshLedger();
    }
  }

  Future<List<PaymentModel>> _fetchLedgerPayments() async {
    final buildingId = BuildingContext.instance.selectedBuildingId;
    if (buildingId == null || buildingId.isEmpty) return [];

    final response = await supabase
        .from('payments')
        .select('''
          *,
          units (tower, unit_number),
          receipts (period, amount)
        ''')
        .eq('building_id', buildingId)
        .eq('status', 'under_review')
        .order('created_at', ascending: true);

    return (response as List)
        .map((json) => PaymentModel.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }

  void _refreshLedger() {
    setState(() {
      _lastBuildingId = BuildingContext.instance.selectedBuildingId;
      _ledgerFuture = _fetchLedgerPayments();
    });
  }

  Future<void> _processPayment({
    required String paymentId,
    required String receiptId,
    required bool isApproved,
  }) async {
    setState(() => _isProcessing = true);

    try {
      await supabase
          .from('payments')
          .update({'status': isApproved ? 'approved' : 'rejected'})
          .eq('id', paymentId);

      if (receiptId.isNotEmpty) {
        await supabase
            .from('receipts')
            .update({'status': isApproved ? 'paid' : 'pending'})
            .eq('id', receiptId);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isApproved
                ? '¡Pago aprobado con éxito! Recibo marcado como pagado.'
                : 'Pago rechazado. El recibo regresó a estado pendiente.',
          ),
          backgroundColor:
              isApproved ? Colors.green.shade700 : Colors.orange.shade800,
        ),
      );

      _refreshLedger();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al procesar el pago: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showProofDetails(PaymentModel payment) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Comprobante - ${payment.tower} ${payment.unitNumber}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Periodo: ${payment.receiptPeriod}'),
            const SizedBox(height: 8),
            Text('Referencia: ${payment.referenceNumber}'),
            const SizedBox(height: 8),
            Text('Monto reportado: \$${payment.amount.toStringAsFixed(2)} USD'),
            const SizedBox(height: 8),
            Text('Fecha de pago: ${payment.paymentDate}'),
            const SizedBox(height: 16),
            Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade400),
              ),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.insert_drive_file, size: 48, color: Colors.indigo),
                    SizedBox(height: 8),
                    Text(
                      'Vista previa del comprobante adjunto',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(context);
              _processPayment(
                paymentId: payment.id,
                receiptId: payment.receiptId,
                isApproved: true,
              );
            },
            icon: const Icon(Icons.check),
            label: const Text('Aprobar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Conciliación y Verificación de Pagos'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar lista',
            onPressed: _refreshLedger,
          ),
        ],
      ),
      body: FutureBuilder<List<PaymentModel>>(
        future: _ledgerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Error al cargar pagos pendientes: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final payments = snapshot.data ?? [];

          if (payments.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.task_alt, size: 64, color: Colors.green[400]),
                  const SizedBox(height: 16),
                  const Text(
                    '¡No hay pagos pendientes por verificar en este edificio!',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _refreshLedger(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: payments.length,
              itemBuilder: (context, index) {
                final payment = payments[index];
                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${payment.tower} - ${payment.unitNumber}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.indigo,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.orange),
                              ),
                              child: const Text(
                                'En Verificación',
                                style: TextStyle(
                                  color: Colors.orange,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Propietario: ${payment.ownerName}',
                          style: TextStyle(
                            color: Colors.grey[700],
                            fontSize: 13,
                          ),
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Periodo: ${payment.receiptPeriod}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            Text(
                              '\$${payment.amount.toStringAsFixed(2)} USD',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Referencia: ${payment.referenceNumber}',
                              style: TextStyle(color: Colors.grey[700]),
                            ),
                            Text(
                              'Fecha: ${payment.paymentDate}',
                              style: TextStyle(
                                color: Colors.grey[700],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _showProofDetails(payment),
                                icon: const Icon(Icons.receipt_long, size: 16),
                                label: const Text('Ver Comprobante'),
                                style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: _isProcessing
                                  ? null
                                  : () => _processPayment(
                                        paymentId: payment.id,
                                        receiptId: payment.receiptId,
                                        isApproved: false,
                                      ),
                              icon: const Icon(Icons.close, color: Colors.red),
                              tooltip: 'Rechazar pago',
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: CustomButton(
                                text: 'Aprobar',
                                icon: Icons.check,
                                backgroundColor: Colors.green,
                                isLoading: _isProcessing,
                                onPressed: () => _processPayment(
                                  paymentId: payment.id,
                                  receiptId: payment.receiptId,
                                  isApproved: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/payment_model.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

class PaymentReconciliationView extends StatefulWidget {
  const PaymentReconciliationView({super.key});

  @override
  State<PaymentReconciliationView> createState() =>
      _PaymentReconciliationViewState();
}

class _PaymentReconciliationViewState extends State<PaymentReconciliationView> {
  final supabase = Supabase.instance.client;
  late Future<List<PaymentModel>> _paymentsFuture;
  String? _lastBuildingId;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _lastBuildingId = BuildingContext.instance.selectedBuildingId;
    _paymentsFuture = _fetchPendingPayments();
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
      _refreshPayments();
    }
  }

  Future<List<PaymentModel>> _fetchPendingPayments() async {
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

  void _refreshPayments() {
    setState(() {
      _lastBuildingId = BuildingContext.instance.selectedBuildingId;
      _paymentsFuture = _fetchPendingPayments();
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

      _refreshPayments();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Conciliación de Pagos'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar lista',
            onPressed: _refreshPayments,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: FutureBuilder<List<PaymentModel>>(
            future: _paymentsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      'Error al cargar pagos: ${snapshot.error}',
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
                      Icon(
                        Icons.verified_outlined,
                        size: 64,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No hay pagos pendientes por conciliar.',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async => _refreshPayments(),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: payments.length,
                  itemBuilder: (context, index) {
                    final payment = payments[index];

                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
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
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.teal.shade50,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '\$${payment.amount.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.teal.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Propietario: ${payment.ownerName} • Recibo: ${payment.receiptPeriod}',
                              style: TextStyle(
                                color: Colors.grey[700],
                                fontSize: 13,
                              ),
                            ),
                            const Divider(height: 24),
                            _buildDetailRow('Método:', payment.paymentMethod),
                            _buildDetailRow('Banco:', payment.bankName),
                            _buildDetailRow(
                              'Referencia:',
                              payment.referenceNumber,
                            ),
                            _buildDetailRow(
                              'Fecha de Pago:',
                              payment.paymentDate,
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: CustomButton(
                                    text: 'Rechazar',
                                    icon: Icons.close_rounded,
                                    backgroundColor: Colors.red.shade700,
                                    isLoading: _isProcessing,
                                    height: 42,
                                    onPressed: _isProcessing
                                        ? null
                                        : () => _processPayment(
                                              paymentId: payment.id,
                                              receiptId: payment.receiptId,
                                              isApproved: false,
                                            ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: CustomButton(
                                    text: 'Aprobar Pago',
                                    icon: Icons.check_rounded,
                                    backgroundColor: Colors.green.shade700,
                                    isLoading: _isProcessing,
                                    height: 42,
                                    onPressed: _isProcessing
                                        ? null
                                        : () => _processPayment(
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
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
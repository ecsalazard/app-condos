import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart';

class PaymentReportView extends StatefulWidget {
  const PaymentReportView({super.key});

  @override
  State<PaymentReportView> createState() => _PaymentReportViewState();
}

class _PaymentReportViewState extends State<PaymentReportView> {
  final _formKey = GlobalKey<FormState>();
  final _referenceController = TextEditingController();
  final _amountController = TextEditingController();
  final _bankController = TextEditingController();
  final _dateController = TextEditingController(
    text: DateTime.now().toIso8601String().split('T')[0],
  );

  String? _selectedReceiptId;
  String? _selectedPaymentMethod = 'Transferencia Bancaria';
  bool _isLoading = false;
  bool _isLoadingReceipts = true;
  String? _lastContextKey;

  final supabase = Supabase.instance.client;
  List> _pendingReceipts = [];

  final List<String> _paymentMethods = [
    'Transferencia Bancaria',
    'Pago Móvil',
    'Zelle',
    'Efectivo / Divisas',
    'Otro',
  ];

  @override
  void initState() {
    super.initState();
    _fetchPendingReceipts();
    BuildingContext.instance.addListener(_onBuildingContextChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingContextChanged);
    _referenceController.dispose();
    _amountController.dispose();
    _bankController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  void _onBuildingContextChanged() {
    if (!mounted) return;
    _fetchPendingReceipts();
  }

  double? _parseAmount(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.replaceAll(',', '.').trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  Future<void> _fetchPendingReceipts() async {
    if (mounted) {
      setState(() => _isLoadingReceipts = true);
    }

    try {
      final contextData =
          await BuildingContext.instance.resolveResidentContext();
      final buildingId = contextData['building_id']?.toString();
      final unitId = contextData['unit_id']?.toString();

      if (buildingId == null ||
          buildingId.isEmpty ||
          unitId == null ||
          unitId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _lastContextKey = null;
          _pendingReceipts = [];
          _selectedReceiptId = null;
          _isLoadingReceipts = false;
        });
        return;
      }

      final currentKey = '$buildingId|$unitId';
      if (currentKey != _lastContextKey) {
        _selectedReceiptId = null;
        _amountController.clear();
        _lastContextKey = currentKey;
      }

      final response = await supabase
          .from('receipts')
          .select()
          .eq('building_id', buildingId)
          .eq('unit_id', unitId)
          .eq('status', 'pending')
          .order('due_date', ascending: true);

      if (!mounted) return;

      final receipts = (response as List)
          .map((row) => Map<String, dynamic>.from(row))
          .where((r) => (r['id']?.toString() ?? '').isNotEmpty)
          .toList();

      final stillExists = _selectedReceiptId != null &&
          receipts.any((r) => r['id'].toString() == _selectedReceiptId);

      setState(() {
        _pendingReceipts = receipts;
        if (!stillExists) {
          _selectedReceiptId = null;
        }
        _isLoadingReceipts = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingReceipts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al cargar recibos: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _submitPaymentReport() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedReceiptId == null || _selectedReceiptId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, selecciona un recibo a pagar'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final parsedAmount = _parseAmount(_amountController.text);
    if (parsedAmount == null || parsedAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa un monto válido mayor a 0'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final contextData =
          await BuildingContext.instance.resolveResidentContext();
      final buildingId = contextData['building_id']?.toString();
      final unitId = contextData['unit_id']?.toString();

      if (buildingId == null ||
          buildingId.isEmpty ||
          unitId == null ||
          unitId.isEmpty) {
        throw 'No se pudo resolver el contexto del edificio o unidad.';
      }

      await supabase.from('payments').insert({
        'building_id': buildingId,
        'unit_id': unitId,
        'receipt_id': _selectedReceiptId,
        'payment_method': _selectedPaymentMethod ?? 'Transferencia Bancaria',
        'bank_name': _bankController.text.trim(),
        'reference_number': _referenceController.text.trim(),
        'amount': parsedAmount,
        'payment_date': _dateController.text.trim(),
        'status': 'under_review',
      });

      await supabase
          .from('receipts')
          .update({'status': 'under_review'})
          .eq('id', _selectedReceiptId!);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            '¡Reporte de pago enviado con éxito! Pendiente de aprobación.',
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al enviar reporte: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final validSelectedReceiptId = (_selectedReceiptId != null &&
            _pendingReceipts.any(
              (r) => r['id'].toString() == _selectedReceiptId,
            ))
        ? _selectedReceiptId
        : null;

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Reportar Pago de Condominio'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: _isLoadingReceipts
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
                              Icons.payment_rounded,
                              size: 56,
                              color: Colors.indigo,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Formulario de Notificación de Pago',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.indigo,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Ingresa los datos de tu transferencia o depósito para que el administrador lo valide.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 28),
                            _pendingReceipts.isEmpty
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
                                      'No tienes recibos pendientes por pagar en este momento.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.amber.shade800,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  )
                                : DropdownButtonFormField<String>(
                                    value: validSelectedReceiptId,
                                    decoration: InputDecoration(
                                      labelText: 'Seleccionar Recibo *',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      prefixIcon:
                                          const Icon(Icons.receipt_long),
                                    ),
                                    items: _pendingReceipts.map((receipt) {
                                      final id = receipt['id'].toString();
                                      final period =
                                          (receipt['period'] ?? 'N/A')
                                              .toString();
                                      final amount =
                                          (receipt['amount'] ?? '0').toString();
                                      return DropdownMenuItem<String>(
                                        value: id,
                                        child: Text(
                                          'Período: $period - \$$amount',
                                          style: const TextStyle(fontSize: 14),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      setState(() {
                                        _selectedReceiptId = value;
                                        if (value != null) {
                                          final receipt =
                                              _pendingReceipts.firstWhere(
                                            (r) => r['id'].toString() == value,
                                          );
                                          _amountController.text =
                                              (receipt['amount'] ?? '')
                                                  .toString();
                                        }
                                      });
                                    },
                                    validator: (v) =>
                                        (v == null || v.isEmpty)
                                            ? 'Selecciona un recibo'
                                            : null,
                                  ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              value: _selectedPaymentMethod,
                              decoration: InputDecoration(
                                labelText: 'Método de Pago *',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: const Icon(
                                  Icons.account_balance_wallet_outlined,
                                ),
                              ),
                              items: _paymentMethods.map((method) {
                                return DropdownMenuItem(
                                  value: method,
                                  child: Text(method),
                                );
                              }).toList(),
                              onChanged: (value) => setState(
                                () => _selectedPaymentMethod = value,
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _bankController,
                              decoration: InputDecoration(
                                labelText: 'Banco Emisor / Destino *',
                                hintText: 'Ej: Banco Mercantil / Zelle',
                                prefixIcon: const Icon(Icons.account_balance),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Ingresa el banco'
                                      : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _referenceController,
                              decoration: InputDecoration(
                                labelText: 'Número de Referencia *',
                                hintText:
                                    'Ej: 00123456 o último 4 dígitos',
                                prefixIcon: const Icon(
                                  Icons.confirmation_number_outlined,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? 'Ingresa la referencia'
                                      : null,
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: _amountController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: InputDecoration(
                                      labelText: 'Monto Pagado (\$)*',
                                      hintText: '0.00',
                                      prefixIcon:
                                          const Icon(Icons.attach_money),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    validator: (v) {
                                      final parsed = _parseAmount(v);
                                      if (parsed == null || parsed <= 0) {
                                        return 'Monto inválido';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: _dateController,
                                    decoration: InputDecoration(
                                      labelText: 'Fecha de Pago *',
                                      hintText: 'AAAA-MM-DD',
                                      prefixIcon:
                                          const Icon(Icons.calendar_today),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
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
                            const SizedBox(height: 28),
                            CustomButton(
                              text: 'Enviar Reporte de Pago',
                              icon: Icons.send_rounded,
                              backgroundColor: _pendingReceipts.isEmpty
                                  ? Colors.grey
                                  : Colors.indigo.shade800,
                              isLoading: _isLoading,
                              height: 48,
                              onPressed:
                                  (_isLoading || _pendingReceipts.isEmpty)
                                      ? null
                                      : _submitPaymentReport,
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
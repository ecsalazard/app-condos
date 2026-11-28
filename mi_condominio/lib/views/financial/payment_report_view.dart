import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';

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
  final _dateController = TextEditingController(text: DateTime.now().toIso8601String().split('T')[0]);

  String? _selectedReceiptId;
  String? _selectedPaymentMethod = 'Transferencia Bancaria';
  bool _isLoading = false;
  bool _isLoadingReceipts = true;

  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _pendingReceipts = [];

  final List<String> _paymentMethods = [
    'Transferencia Bancaria',
    'Pago Móvil',
    'Zelle',
    'Efectivo / Divisas',
    'Otro'
  ];

  @override
  void initState() {
    super.initState();
    _fetchPendingReceipts();
  }

  // 1. Consultar recibos pendientes del residente actual
  Future<void> _fetchPendingReceipts() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      // Obtenemos el perfil del usuario para conocer su unidad o edificio
      final profile = await supabase
          .from('profiles')
          .select('unit_id, building_id')
          .eq('id', user.id)
          .single();

      final unitId = profile['unit_id'];
      if (unitId == null) {
        setState(() => _isLoadingReceipts = false);
        return;
      }

      // Consultamos los recibos en estado 'pending' de esta unidad
      final response = await supabase
          .from('receipts')
          .select()
          .eq('unit_id', unitId)
          .eq('status', 'pending')
          .order('due_date', ascending: true);

      if (!mounted) return;

      setState(() {
        _pendingReceipts = List<Map<String, dynamic>>.from(response);
        _isLoadingReceipts = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingReceipts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cargar recibos: $e'), backgroundColor: Colors.red),
      );
    }
  }

  // 2. Registrar el reporte de pago en Supabase
  Future<void> _submitPaymentReport() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedReceiptId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, selecciona un recibo a pagar'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw 'No hay sesión activa';

      final profile = await supabase
          .from('profiles')
          .select('unit_id, building_id')
          .eq('id', user.id)
          .single();

      final unitId = profile['unit_id'];
      final buildingId = profile['building_id'];

      // Insertamos el reporte en la tabla 'payments'
      await supabase.from('payments').insert({
        'building_id': buildingId,
        'unit_id': unitId,
        'receipt_id': _selectedReceiptId,
        'payment_method': _selectedPaymentMethod,
        'bank_name': _bankController.text.trim(),
        'reference_number': _referenceController.text.trim(),
        'amount': double.parse(_amountController.text.trim()),
        'payment_date': _dateController.text.trim(),
        'status': 'under_review', // Estado inicial para revisión del administrador
      });

      // Opcional: Actualizar el estado del recibo a 'under_review' o 'reported'
      await supabase
          .from('receipts')
          .update({'status': 'under_review'})
          .eq('id', _selectedReceiptId!);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('¡Reporte de pago enviado con éxito! Pendiente de aprobación.'),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al enviar reporte: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _referenceController.dispose();
    _amountController.dispose();
    _bankController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Icon(Icons.payment_rounded, size: 56, color: Colors.indigo),
                            const SizedBox(height: 16),
                            const Text(
                              'Formulario de Notificación de Pago',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Ingresa los datos de tu transferencia o depósito para que el administrador lo valide.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey[600], fontSize: 13),
                            ),
                            const SizedBox(height: 28),

                            // Selector de Recibo Pendiente
                            _pendingReceipts.isEmpty
                                ? Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.amber.shade200),
                                    ),
                                    child: Text(
                                      'No tienes recibos pendientes por pagar en este momento.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Colors.amber.shade800, fontWeight: FontWeight.w500),
                                    ),
                                  )

                                : DropdownButtonFormField<String>(
                                    initialValue: _selectedReceiptId,
                                    decoration: InputDecoration(
                                      labelText: 'Seleccionar Recibo *',
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                      prefixIcon: const Icon(Icons.receipt_long),
                                    ),
                                    items: _pendingReceipts.map((receipt) {
                                      return DropdownMenuItem<String>(
                                        value: receipt['id'],
                                        child: Text(
                                          'Período: ${receipt['period']} - \$${receipt['amount']}',
                                          style: const TextStyle(fontSize: 14),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      setState(() {
                                        _selectedReceiptId = value;
                                        // Autocompletar el monto con el del recibo seleccionado
                                        final receipt = _pendingReceipts.firstWhere((r) => r['id'] == value);
                                        _amountController.text = receipt['amount'].toString();
                                      });
                                    },
                                    validator: (v) => v == null ? 'Selecciona un recibo' : null,
                                  ),
                            const SizedBox(height: 16),

                            // Método de Pago
                            DropdownButtonFormField<String>(
                              initialValue: _selectedPaymentMethod,
                              decoration: InputDecoration(
                                labelText: 'Método de Pago *',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                              ),
                              items: _paymentMethods.map((method) {
                                return DropdownMenuItem(value: method, child: Text(method));
                              }).toList(),
                              onChanged: (value) => setState(() => _selectedPaymentMethod = value),
                            ),
                            const SizedBox(height: 16),

                            // Banco Emisor / Receptor
                            TextFormField(
                              controller: _bankController,
                              decoration: InputDecoration(
                                labelText: 'Banco Emisor / Destino *',
                                hintText: 'Ej: Banco Mercantil / Zelle',
                                prefixIcon: const Icon(Icons.account_balance),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa el banco' : null,
                            ),
                            const SizedBox(height: 16),

                            // Número de Referencia
                            TextFormField(
                              controller: _referenceController,
                              decoration: InputDecoration(
                                labelText: 'Número de Referencia *',
                                hintText: 'Ej: 00123456 o último 4 dígitos',
                                prefixIcon: const Icon(Icons.confirmation_number_outlined),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa la referencia' : null,
                            ),
                            const SizedBox(height: 16),

                            // Monto Pagado y Fecha en fila
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: TextFormField(
                                    controller: _amountController,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: InputDecoration(
                                      labelText: 'Monto Pagado (\$)*',
                                      hintText: '0.00',
                                      prefixIcon: const Icon(Icons.attach_money),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    validator: (v) {
                                      if (v == null || v.isEmpty) return 'Ingresa el monto';
                                      if (double.tryParse(v) == null || double.parse(v) <= 0) return 'Monto inválido';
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
                                      prefixIcon: const Icon(Icons.calendar_today),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    validator: (v) => v == null || v.isEmpty ? 'Requerido' : null,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 28),

                            // Botón de Enviar usando CustomButton
                            CustomButton(
                              text: 'Enviar Reporte de Pago',
                              icon: Icons.send_rounded,
                              backgroundColor: _pendingReceipts.isEmpty ? Colors.grey : Colors.indigo.shade800,
                              isLoading: _isLoading,
                              height: 48,
                              onPressed: () {
                                if (_pendingReceipts.isNotEmpty) {
                                  _submitPaymentReport();
                                }
                              },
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
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor global de edificios

class DelinquencyReportView extends StatefulWidget {
  const DelinquencyReportView({super.key});

  @override
  State<DelinquencyReportView> createState() => _DelinquencyReportViewState();
}

class _DelinquencyReportViewState extends State<DelinquencyReportView> {
  final supabase = Supabase.instance.client;
  bool _isLoading = true;

  // Estadísticas financieras
  double _totalCollected = 0.0;
  double _totalPending = 0.0;
  int _totalUnits = 0;
  int _delinquentUnitsCount = 0;
  
  List<Map<String, dynamic>> _delinquentUnitsList = [];

  @override
  void initState() {
    super.initState();
    _fetchFinancialStats();

    // Escuchamos si el superadmin cambia de edificio arriba para recargar automáticamente
    BuildingContext.instance.addListener(_onBuildingChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingChanged);
    super.dispose();
  }

  void _onBuildingChanged() {
    if (mounted) {
      _fetchFinancialStats();
    }
  }

  Future<void> _fetchFinancialStats() async {
    setState(() => _isLoading = true);

    try {
      // 1. Obtenemos el building_id activo directamente del contexto global
      final buildingId = BuildingContext.instance.selectedBuildingId;
      if (buildingId == null) {
        setState(() {
          _totalCollected = 0.0;
          _totalPending = 0.0;
          _totalUnits = 0;
          _delinquentUnitsCount = 0;
          _delinquentUnitsList = [];
          _isLoading = false;
        });
        return;
      }

      // 2. Obtener todas las unidades de este edificio específico
      final unitsResponse = await supabase
          .from('units')
          .select()
          .eq('building_id', buildingId);

      final units = List<Map<String, dynamic>>.from(unitsResponse);
      _totalUnits = units.length;

      // 3. Obtener recibos para calcular recaudación y morosidad de este edificio
      final receiptsResponse = await supabase
          .from('receipts')
          .select()
          .eq('building_id', buildingId);

      final receipts = List<Map<String, dynamic>>.from(receiptsResponse);

      double collected = 0.0;
      double pending = 0.0;
      Set<String> delinquentUnitIds = {};

      for (var receipt in receipts) {
        final double amount = (receipt['amount'] as num?)?.toDouble() ?? 0.0;
        final String status = receipt['status'] ?? 'Pendiente';

        if (status.toLowerCase() == 'pagado' || status.toLowerCase() == 'al día') {
          collected += amount;
        } else {
          pending += amount;
          if (receipt['unit_id'] != null) {
            delinquentUnitIds.add(receipt['unit_id']);
          }
        }
      }

      // Filtrar unidades que tienen estado de morosidad o recibos pendientes
      List<Map<String, dynamic>> delinquentDetails = [];
      for (var unit in units) {
        if (unit['status'] != 'Al día' || delinquentUnitIds.contains(unit['id'])) {
          delinquentDetails.add(unit);
        }
      }

      if (!mounted) return;

      setState(() {
        _totalCollected = collected;
        _totalPending = pending;
        _delinquentUnitsCount = delinquentDetails.length;
        _delinquentUnitsList = delinquentDetails;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cargar estadísticas: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Reporte Financiero y Morosidad'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchFinancialStats,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchFinancialStats,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20.0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 700),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Tarjetas de Métricas Principales
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                title: 'Recaudado',
                                amount: '\$${_totalCollected.toStringAsFixed(2)}',
                                icon: Icons.trending_up_rounded,
                                color: Colors.green.shade700,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildMetricCard(
                                title: 'Por Cobrar',
                                amount: '\$${_totalPending.toStringAsFixed(2)}',
                                icon: Icons.warning_amber_rounded,
                                color: Colors.orange.shade800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                title: 'Total Unidades',
                                amount: '$_totalUnits',
                                icon: Icons.apartment_rounded,
                                color: Colors.indigo.shade700,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildMetricCard(
                                title: 'Unidades Morosas',
                                amount: '$_delinquentUnitsCount',
                                icon: Icons.group_off_rounded,
                                color: Colors.red.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),

                        // Sección de Listado de Morosos
                        const Text(
                          'Detalle de Unidades en Morosidad',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo),
                        ),
                        const SizedBox(height: 12),

                        _delinquentUnitsList.isEmpty
                            ? Container(
                                padding: const EdgeInsets.all(32),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(Icons.check_circle_outline, size: 48, color: Colors.green),
                                    SizedBox(height: 12),
                                    Text(
                                      '¡Excelente noticia! No hay unidades morosas registradas en este edificio.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _delinquentUnitsList.length,
                                itemBuilder: (context, index) {
                                  final unit = _delinquentUnitsList[index];
                                  return Card(
                                    elevation: 2,
                                    margin: const EdgeInsets.only(bottom: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: Colors.red.shade100,
                                        child: Icon(Icons.error_outline, color: Colors.red.shade800),
                                      ),
                                      title: Text('Unidad: ${unit['unit_number']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      subtitle: Text('Torre / Sección: ${unit['tower'] ?? 'Única'}'),
                                      trailing: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade50,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: Colors.red.shade300),
                                        ),
                                        child: Text(
                                          unit['status'] ?? 'Atrasado',
                                          style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.bold, fontSize: 12),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildMetricCard({required String title, required String amount, required IconData icon, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.grey.withValues(alpha: 0.1), blurRadius: 6, offset: const Offset(0, 3)),
        ],
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(color: Colors.grey[600], fontSize: 13, fontWeight: FontWeight.w500)),
              Icon(icon, color: color, size: 22),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            amount,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}
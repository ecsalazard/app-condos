import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/building_context.dart';

class DelinquencyReportView extends StatefulWidget {
  const DelinquencyReportView({super.key});

  @override
  State<DelinquencyReportView> createState() => _DelinquencyReportViewState();
}

class _DelinquencyReportViewState extends State<DelinquencyReportView> {
  final supabase = Supabase.instance.client;
  bool _isLoading = true;
  String? _lastBuildingId;

  // Estadísticas financieras
  double _totalCollected = 0.0;
  double _totalPending = 0.0;
  int _totalUnits = 0;
  int _delinquentUnitsCount = 0;

  List> _delinquentUnitsList = [];

  @override
  void initState() {
    super.initState();
    _lastBuildingId = BuildingContext.instance.selectedBuildingId;
    _fetchFinancialStats();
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
      _fetchFinancialStats();
    }
  }

  bool _isPaidStatus(String status) {
    final normalized = status.trim().toLowerCase();
    return normalized == 'paid' ||
        normalized == 'pagado' ||
        normalized == 'conciliado' ||
        normalized == 'al día' ||
        normalized == 'al dia';
  }

  bool _isUpToDateUnitStatus(String status) {
    final normalized = status.trim().toLowerCase();
    return normalized == 'al día' ||
        normalized == 'al dia' ||
        normalized == 'solvent' ||
        normalized == 'solvente' ||
        normalized == 'paid';
  }

  Future<void> _fetchFinancialStats() async {
    final buildingId = BuildingContext.instance.selectedBuildingId;
    _lastBuildingId = buildingId;

    if (!mounted) return;
    setState(() {
      _isLoading = true;
      if (buildingId == null || buildingId.isEmpty) {
        _totalCollected = 0.0;
        _totalPending = 0.0;
        _totalUnits = 0;
        _delinquentUnitsCount = 0;
        _delinquentUnitsList = [];
      }
    });

    if (buildingId == null || buildingId.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      // 1. Obtener todas las unidades de este edificio específico
      final unitsResponse = await supabase
          .from('units')
          .select()
          .eq('building_id', buildingId);

      final units = (unitsResponse as List)
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      // 2. Obtener recibos para calcular recaudación y morosidad de este edificio
      final receiptsResponse = await supabase
          .from('receipts')
          .select()
          .eq('building_id', buildingId);

      final receipts = (receiptsResponse as List)
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      double collected = 0.0;
      double pending = 0.0;
      final Set<String> delinquentUnitIds = {};

      for (final receipt in receipts) {
        final double amount = (receipt['amount'] as num?)?.toDouble() ?? 0.0;
        final String status = (receipt['status'] ?? 'pendiente').toString();

        if (_isPaidStatus(status)) {
          collected += amount;
        } else {
          pending += amount;
          final unitId = receipt['unit_id']?.toString();
          if (unitId != null && unitId.isNotEmpty) {
            delinquentUnitIds.add(unitId);
          }
        }
      }

      // Filtrar unidades con estado no solvente o con recibos pendientes
      final List> delinquentDetails = [];
      for (final unit in units) {
        final unitId = unit['id']?.toString() ?? '';
        final unitStatus = (unit['status'] ?? '').toString();
        if (!_isUpToDateUnitStatus(unitStatus) ||
            (unitId.isNotEmpty && delinquentUnitIds.contains(unitId))) {
          delinquentDetails.add(unit);
        }
      }

      if (!mounted) return;

      setState(() {
        _totalUnits = units.length;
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
        SnackBar(
          content: Text('Error al cargar estadísticas: $e'),
          backgroundColor: Colors.red,
        ),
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
                        const Text(
                          'Detalle de Unidades en Morosidad',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _delinquentUnitsList.isEmpty
                            ? Container(
                                padding: const EdgeInsets.all(32),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border:
                                      Border.all(color: Colors.grey.shade300),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(
                                      Icons.check_circle_outline,
                                      size: 48,
                                      color: Colors.green,
                                    ),
                                    SizedBox(height: 12),
                                    Text(
                                      '¡Excelente noticia! No hay unidades morosas registradas en este edificio.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                      ),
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
                                  final unitNumber =
                                      (unit['unit_number'] ?? 'N/A').toString();
                                  final tower =
                                      (unit['tower'] ?? 'Única').toString();
                                  final status =
                                      (unit['status'] ?? 'Atrasado').toString();

                                  return Card(
                                    elevation: 2,
                                    margin: const EdgeInsets.only(bottom: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: Colors.red.shade100,
                                        child: Icon(
                                          Icons.error_outline,
                                          color: Colors.red.shade800,
                                        ),
                                      ),
                                      title: Text(
                                        'Unidad: $unitNumber',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      subtitle: Text('Torre / Sección: $tower'),
                                      trailing: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade50,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: Colors.red.shade300,
                                          ),
                                        ),
                                        child: Text(
                                          status,
                                          style: TextStyle(
                                            color: Colors.red.shade800,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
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

  Widget _buildMetricCard({
    required String title,
    required String amount,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.1),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Icon(icon, color: color, size: 22),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            amount,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
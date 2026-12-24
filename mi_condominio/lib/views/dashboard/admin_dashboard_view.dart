import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth/login_view.dart';
import '../../views/financial/admin_ledger_view.dart';
import '../financial/building_expenses_view.dart';
import '../financial/issue_receipts_view.dart';
import '../financial/units_management_view.dart';
import '../financial/delinquency_report_view.dart';
import '../admin/visitor_log_view.dart';
import '../admin/create_announcement_view.dart';
import '../admin/admin_reservations_view.dart';
import '../community/maintenance_view.dart';
import '../community/polls_view.dart';
import '../community/packages_view.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/building_selector_dropdown.dart';
import '../../core/utils/building_context.dart';

class AdminDashboardView extends StatefulWidget {
  final String userEmail;

  const AdminDashboardView({super.key, required this.userEmail});

  @override
  State<AdminDashboardView> createState() => _AdminDashboardViewState();
}

class _AdminDashboardViewState extends State<AdminDashboardView> {
  String? _lastLoadedBuildingId;
  bool _loadingKpis = false;

  String _collectionRateText = '0%';
  String _collectionSubtitle = '\$0 / \$0';
  String _delinquencyAmountText = '\$0';
  String _delinquencySubtitle = '0 unidades vencidas';

  @override
  void initState() {
    super.initState();
    BuildingContext.instance.addListener(_onBuildingContextChanged);
    _initContextAndKpis();
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onBuildingContextChanged);
    super.dispose();
  }

  Future<void> _initContextAndKpis() async {
    if (BuildingContext.instance.buildings.isEmpty) {
      await BuildingContext.instance.loadBuildingsForUser();
    }
    final currentId = BuildingContext.instance.selectedBuildingId;
    if (currentId != null) {
      await _loadKpisForBuilding(currentId);
    }
  }

  void _onBuildingContextChanged() {
    final currentId = BuildingContext.instance.selectedBuildingId;
    if (currentId != null && currentId != _lastLoadedBuildingId) {
      _loadKpisForBuilding(currentId);
    } else if (currentId == null) {
      if (!mounted) return;
      setState(() {
        _lastLoadedBuildingId = null;
        _collectionRateText = '0%';
        _collectionSubtitle = '\$0 / \$0';
        _delinquencyAmountText = '\$0';
        _delinquencySubtitle = '0 unidades vencidas';
      });
    }
  }

  Future<void> _loadKpisForBuilding(String buildingId) async {
    if (!mounted) return;
    setState(() {
      _loadingKpis = true;
      _lastLoadedBuildingId = buildingId;
    });

    try {
      final supabase = Supabase.instance.client;

      final List<dynamic> receipts = await supabase
          .from('receipts')
          .select('amount, status, unit_id')
          .eq('building_id', buildingId);

      double totalBilled = 0;
      double totalCollected = 0;
      double totalPending = 0;
      final Set<String> delinquentUnits = {};

      for (final row in receipts) {
        final amount = (row['amount'] as num?)?.toDouble() ?? 0.0;
        final status = (row['status'] ?? '').toString().toLowerCase();
        totalBilled += amount;

        if (status == 'paid' || status == 'pagado' || status == 'conciliado') {
          totalCollected += amount;
        } else if (status == 'pending' ||
            status == 'pendiente' ||
            status == 'overdue' ||
            status == 'vencido') {
          totalPending += amount;
          final unitId = row['unit_id']?.toString();
          if (unitId != null && unitId.isNotEmpty) {
            delinquentUnits.add(unitId);
          }
        }
      }

      final rate = totalBilled > 0
          ? ((totalCollected / totalBilled) * 100).round()
          : 0;

      if (!mounted) return;
      setState(() {
        _collectionRateText = '$rate%';
        _collectionSubtitle =
            '\$${totalCollected.toStringAsFixed(0)} / \$${totalBilled.toStringAsFixed(0)}';
        _delinquencyAmountText = '\$${totalPending.toStringAsFixed(0)}';
        _delinquencySubtitle =
            '${delinquentUnits.length} ${delinquentUnits.length == 1 ? 'unidad vencida' : 'unidades vencidas'}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _collectionRateText = '0%';
        _collectionSubtitle = '\$0 / \$0';
        _delinquencyAmountText = '\$0';
        _delinquencySubtitle = '0 unidades vencidas';
      });
    } finally {
      if (mounted) {
        setState(() => _loadingKpis = false);
      }
    }
  }

  Future<void> _openModule(Widget view) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => view),
    );
    final currentId = BuildingContext.instance.selectedBuildingId;
    if (currentId != null) {
      await _loadKpisForBuilding(currentId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: BuildingContext.instance,
      builder: (context, child) {
        final buildingContext = BuildingContext.instance;
        final buildings = buildingContext.buildings;
        final currentBuildingId = buildingContext.selectedBuildingId;

        // Evita pasar un currentBuildingId huérfano si aún no está en la lista cargada
        final String? validCurrentBuildingId = (currentBuildingId != null &&
                buildings.any((b) => b['id']?.toString() == currentBuildingId))
            ? currentBuildingId
            : null;

        final bool isMultiBuilding = buildings.length > 1;

        return Scaffold(
          backgroundColor: Colors.grey[100],
          appBar: AppBar(
            title: Row(
              children: [
                const Text('Panel', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: buildings.isEmpty
                      ? const SizedBox.shrink()
                      : BuildingSelectorDropdown(
                          isSuperAdmin: isMultiBuilding,
                          currentBuildingId: validCurrentBuildingId,
                          buildings: buildings,
                          onBuildingChanged: (newBuildingId) {
                            if (newBuildingId != null) {
                              buildingContext.setSelectedBuilding(newBuildingId);
                            }
                          },
                        ),
                ),
              ],
            ),
            backgroundColor: Colors.indigo.shade900,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                tooltip: 'Cerrar sesión',
                onPressed: () async {
                  BuildingContext.instance.clear();
                  await Supabase.instance.client.auth.signOut();
                  if (!context.mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const LoginView()),
                    (route) => false,
                  );
                },
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tarjeta de Perfil del Administrador compacta
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.indigo.shade900, Colors.indigo.shade600],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.white24,
                        child: Icon(
                          Icons.admin_panel_settings,
                          size: 28,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Administración / Junta de Condominio',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.userEmail,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Resumen de Indicadores Financieros (KPIs) reales por edificio
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        title: 'Recaudación Mes',
                        value: _loadingKpis ? '...' : _collectionRateText,
                        subtitle: _loadingKpis ? 'Cargando...' : _collectionSubtitle,
                        color: Colors.green.shade700,
                        icon: Icons.trending_up,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _KpiCard(
                        title: 'Morosidad Total',
                        value: _loadingKpis ? '...' : _delinquencyAmountText,
                        subtitle: _loadingKpis ? 'Cargando...' : _delinquencySubtitle,
                        color: Colors.red.shade700,
                        icon: Icons.warning_amber_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                const Text(
                  'Gestión del Condominio',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.indigo,
                  ),
                ),
                const SizedBox(height: 12),

                // Cuadrícula compacta usando CustomButton y conectando todos los módulos
                GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 2.3,
                  children: [
                    CustomButton(
                      text: 'Control Unidades',
                      icon: Icons.apartment,
                      backgroundColor: Colors.blueGrey,
                      height: 44,
                      onPressed: () => _openModule(
                        UnitsManagementView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Emitir Recibos',
                      icon: Icons.request_quote,
                      backgroundColor: Colors.teal,
                      height: 44,
                      onPressed: () => _openModule(
                        IssueReceiptsView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Conciliación',
                      icon: Icons.fact_check,
                      backgroundColor: Colors.deepOrange,
                      height: 44,
                      onPressed: () => _openModule(
                        AdminLedgerView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Unidades Morosas',
                      icon: Icons.money_off,
                      backgroundColor: Colors.redAccent,
                      height: 44,
                      onPressed: () => _openModule(
                        DelinquencyReportView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Proveedores y Gastos',
                      icon: Icons.receipt_long,
                      backgroundColor: Colors.purple.shade700,
                      height: 44,
                      onPressed: () => _openModule(
                        BuildingExpensesView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Votaciones',
                      icon: Icons.how_to_vote_outlined,
                      backgroundColor: Colors.cyan.shade800,
                      height: 44,
                      onPressed: () => _openModule(
                        PollsView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Aprobar Reservas',
                      icon: Icons.event_available,
                      backgroundColor: Colors.amber.shade800,
                      height: 44,
                      onPressed: () => _openModule(
                        AdminReservationsView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Publicar Avisos',
                      icon: Icons.announcement,
                      backgroundColor: Colors.indigo,
                      height: 44,
                      onPressed: () => _openModule(
                        CreateAnnouncementView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Portería y Accesos',
                      icon: Icons.security,
                      backgroundColor: Colors.brown,
                      height: 44,
                      onPressed: () => _openModule(
                        VisitorLogView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Paquetería',
                      icon: Icons.local_shipping_outlined,
                      backgroundColor: Colors.deepPurple,
                      height: 44,
                      onPressed: () => _openModule(
                        PackagesView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                    CustomButton(
                      text: 'Reportar Avería',
                      icon: Icons.build_outlined,
                      backgroundColor: Colors.blueGrey,
                      height: 44,
                      onPressed: () => _openModule(
                        MaintenanceView(key: ValueKey(currentBuildingId)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Widget auxiliar para los KPIs Financieros superiores
class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final Color color;
  final IconData icon;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
                Icon(icon, size: 16, color: color),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}
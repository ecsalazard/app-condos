import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/utils/building_context.dart';
import '../auth/login_view.dart';
import '../financial/receipts_list_view.dart';
import '../financial/payment_report_view.dart';
import '../resident/announcements_list_view.dart';
import '../spaces/spaces_list_view.dart';
import '../resident/create_authorization_view.dart';
import '../community/maintenance_view.dart';
import '../community/packages_view.dart';
import '../community/polls_view.dart';
import '../../widgets/custom_button.dart';

class ResidentDashboardView extends StatefulWidget {
  final String userEmail;

  const ResidentDashboardView({super.key, required this.userEmail});

  @override
  State<ResidentDashboardView> createState() => _ResidentDashboardViewState();
}

class _ResidentDashboardViewState extends State<ResidentDashboardView> {
  bool _isLoading = true;
  String? _buildingId;
  String? _unitId;
  String? _unitLabel;
  bool _isPreview = false;
  bool _isExitingPreview = false;

  @override
  void initState() {
    super.initState();
    _loadResidentContext();
    BuildingContext.instance.addListener(_onContextChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onContextChanged);
    super.dispose();
  }

  void _onContextChanged() {
    if (!mounted) return;
    _loadResidentContext();
  }

  Future<void> _loadResidentContext() async {
    final contextData = await BuildingContext.instance.resolveResidentContext();
    if (!mounted) return;

    final rawBuildingId = contextData['building_id']?.toString().trim();
    final rawUnitId = contextData['unit_id']?.toString().trim();
    final rawUnitLabel = contextData['unit_label']?.toString().trim();

    setState(() {
      _buildingId = (rawBuildingId != null && rawBuildingId.isNotEmpty)
          ? rawBuildingId
          : null;
      _unitId = (rawUnitId != null && rawUnitId.isNotEmpty) ? rawUnitId : null;
      _unitLabel = (rawUnitLabel != null && rawUnitLabel.isNotEmpty)
          ? rawUnitLabel
          : 'Unidad No Asignada';
      _isPreview = contextData['is_preview']?.toString() == 'true';
      _isLoading = false;
    });
  }

  Future<void> _handleExitPreview() async {
    if (_isExitingPreview) return;
    setState(() => _isExitingPreview = true);
    try {
      await BuildingContext.instance.stopResidentPreview();
      if (!mounted) return;
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        await _loadResidentContext();
      }
    } finally {
      if (mounted) {
        setState(() => _isExitingPreview = false);
      }
    }
  }

  Future<void> _openRoute(Widget destination) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => destination),
    );
    if (!mounted) return;
    await _loadResidentContext();
  }

  @override
  Widget build(BuildContext context) {
    final bool hasAssignedUnit = _unitId != null && _buildingId != null;
    final String activeUnitLabel = _unitLabel ?? 'Mi Unidad';

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text(
          _isPreview ? 'Vista Previa: Residente' : 'Panel de Residente',
        ),
        backgroundColor:
            _isPreview ? Colors.orange.shade800 : Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          if (!_isPreview)
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Cerrar sesión',
              onPressed: () async {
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_isPreview)
                  Container(
                    width: double.infinity,
                    color: Colors.orange.shade100,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.visibility_rounded,
                              color: Colors.orange.shade900,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Modo Auditoría: $activeUnitLabel',
                              style: TextStyle(
                                color: Colors.orange.shade900,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: _isExitingPreview ? null : _handleExitPreview,
                          icon: const Icon(Icons.exit_to_app, size: 16),
                          label: Text(
                            _isExitingPreview
                                ? 'Saliendo...'
                                : 'Salir de Vista Previa',
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.orange.shade900,
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!hasAssignedUnit)
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.amber.shade200),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 48,
                                  color: Colors.amber.shade800,
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Apartamento Pendiente por Asignar',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Tu cuenta ha sido creada, pero la administración aún no te ha asignado un apartamento. Comunícate con la junta de condominio.',
                                  style: TextStyle(
                                    color: Colors.grey[700],
                                    fontSize: 14,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          )
                        else ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.indigo.shade900,
                                  Colors.indigo.shade600,
                                ],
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
                                    Icons.home,
                                    size: 28,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        activeUnitLabel,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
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
                          const Text(
                            'Gestión y Servicios',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.indigo,
                            ),
                          ),
                          const SizedBox(height: 12),
                          GridView.count(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            childAspectRatio: 2.3,
                            children: [
                              CustomButton(
                                text: 'Mis Recibos',
                                icon: Icons.receipt_long_outlined,
                                backgroundColor: Colors.indigo,
                                height: 44,
                                onPressed: () =>
                                    _openRoute(const ReceiptsListView()),
                              ),
                              CustomButton(
                                text: 'Reportar Pago',
                                icon: Icons.payment_outlined,
                                backgroundColor: Colors.green.shade700,
                                height: 44,
                                onPressed: () =>
                                    _openRoute(const PaymentReportView()),
                              ),
                              CustomButton(
                                text: 'Reservar Áreas',
                                icon: Icons.event_available_outlined,
                                backgroundColor: Colors.orange.shade800,
                                height: 44,
                                onPressed: () => _openRoute(
                                  SpacesListView(
                                    unitNumber: activeUnitLabel,
                                    userName: widget.userEmail,
                                  ),
                                ),
                              ),
                              CustomButton(
                                text: 'Autorizar Visita',
                                icon: Icons.qr_code_scanner_rounded,
                                backgroundColor: Colors.teal.shade700,
                                height: 44,
                                onPressed: () => _openRoute(
                                  const CreateAuthorizationView(),
                                ),
                              ),
                              CustomButton(
                                text: 'Avisos Edificio',
                                icon: Icons.campaign_outlined,
                                backgroundColor: Colors.purple.shade700,
                                height: 44,
                                onPressed: () => _openRoute(
                                  const AnnouncementsListView(),
                                ),
                              ),
                              CustomButton(
                                text: 'Reportar Avería',
                                icon: Icons.build_outlined,
                                backgroundColor: Colors.blueGrey,
                                height: 44,
                                onPressed: () =>
                                    _openRoute(const MaintenanceView()),
                              ),
                              CustomButton(
                                text: 'Paquetería',
                                icon: Icons.local_shipping_outlined,
                                backgroundColor: Colors.deepPurple,
                                height: 44,
                                onPressed: () =>
                                    _openRoute(const PackagesView()),
                              ),
                              CustomButton(
                                text: 'Votaciones',
                                icon: Icons.how_to_vote_outlined,
                                backgroundColor: Colors.teal.shade800,
                                height: 44,
                                onPressed: () => _openRoute(const PollsView()),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
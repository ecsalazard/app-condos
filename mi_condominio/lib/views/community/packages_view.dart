import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/package_model.dart';
import '../../core/utils/building_context.dart';
import '../admin/register_package_view.dart';

class PackagesView extends StatefulWidget {
  const PackagesView({super.key});

  @override
  State<PackagesView> createState() => _PackagesViewState();
}

class _PackagesViewState extends State<PackagesView> {
  final supabase = Supabase.instance.client;
  bool _isAdmin = false;
  bool _isPreviewMode = false;
  late Future<List<PackageModel>> _packagesFuture;

  @override
  void initState() {
    super.initState();
    _packagesFuture = _fetchPackages();
    BuildingContext.instance.addListener(_onContextChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onContextChanged);
    super.dispose();
  }

  void _onContextChanged() {
    if (!mounted) return;
    setState(() {
      _packagesFuture = _fetchPackages();
    });
  }

  Future<List<PackageModel>> _fetchPackages() async {
    final user = supabase.auth.currentUser;
    if (user == null) return [];

    final profile = await supabase
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();

    final userRole = profile?['role']?.toString();
    final isAdminRole = (userRole == 'admin' || userRole == 'superadmin');

    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id']?.toString();
    final unitId = contextData['unit_id']?.toString();
    final isPreview = contextData['is_preview']?.toString() == 'true';

    if (mounted) {
      setState(() {
        _isAdmin = isAdminRole;
        _isPreviewMode = isPreview;
      });
    } else {
      _isAdmin = isAdminRole;
      _isPreviewMode = isPreview;
    }

    if (buildingId == null || buildingId.isEmpty) return [];

    var query = supabase
        .from('packages')
        .select('*, units(tower, unit_number)')
        .eq('building_id', buildingId);

    if (!(isAdminRole && !isPreview) &&
        unitId != null &&
        unitId.isNotEmpty) {
      query = query.eq('unit_id', unitId);
    }

    final response = await query.order('received_at', ascending: false);

    return (response as List)
        .map((json) => PackageModel.fromJson(Map<String, dynamic>.from(json)))
        .toList();
  }

  Future<void> _markAsDelivered(String packageId) async {
    try {
      await supabase.from('packages').update({
        'status': 'delivered',
        'delivered_at': DateTime.now().toIso8601String(),
      }).eq('id', packageId);

      if (!mounted) return;
      setState(() {
        _packagesFuture = _fetchPackages();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paquete marcado como entregado'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al actualizar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManagePackages = _isAdmin && !_isPreviewMode;

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Control de Paquetería'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar paquetes',
            onPressed: () {
              if (!mounted) return;
              setState(() => _packagesFuture = _fetchPackages());
            },
          ),
        ],
      ),
      floatingActionButton: canManagePackages
          ? FloatingActionButton.extended(
              backgroundColor: Colors.indigo.shade800,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_box_rounded),
              label: const Text('Registrar Paquete'),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RegisterPackageView()),
                );
                if (!mounted) return;
                setState(() => _packagesFuture = _fetchPackages());
              },
            )
          : null,
      body: FutureBuilder<List<PackageModel>>(
        future: _packagesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Error: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final packages = snapshot.data ?? [];

          if (packages.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'No hay paquetes registrados.',
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: packages.length,
            itemBuilder: (context, index) {
              final pkg = packages[index];
              final isPending = pkg.status.trim().toLowerCase() == 'pending';

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.local_shipping_rounded,
                                color: isPending
                                    ? Colors.orange.shade800
                                    : Colors.green.shade700,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                pkg.courier,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isPending
                                  ? Colors.orange.shade50
                                  : Colors.green.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isPending ? Colors.orange : Colors.green,
                              ),
                            ),
                            child: Text(
                              isPending ? 'EN CONSERJERÍA' : 'ENTREGADO',
                              style: TextStyle(
                                color: isPending
                                    ? Colors.orange.shade900
                                    : Colors.green.shade800,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_isAdmin && pkg.unitNumber != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            'Destinatario: ${pkg.unitNumber}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.indigo,
                            ),
                          ),
                        ),
                      Text(
                        'Descripción: ${pkg.description}',
                        style: const TextStyle(fontSize: 14),
                      ),
                      if (pkg.trackingCode != null &&
                          pkg.trackingCode!.isNotEmpty)
                        Text(
                          'Guía: ${pkg.trackingCode}',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 13,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Recibido: ${pkg.receivedAt.split('T')[0]}',
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 12,
                            ),
                          ),
                          if (canManagePackages && isPending)
                            ElevatedButton.icon(
                              onPressed: () => _markAsDelivered(pkg.id),
                              icon: const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.white,
                              ),
                              label: const Text(
                                'Entregar',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade700,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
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
          );
        },
      ),
    );
  }
}
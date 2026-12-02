import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'; // 👈 Importante para consultar Supabase
import '../dashboard/resident_dashboard_view.dart';
import '../dashboard/admin_dashboard_view.dart';
import '../admin/visitor_log_view.dart';
import 'login_view.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor global de edificios

class RoleSelectorView extends StatelessWidget {
  final String userEmail;
  final List<String> availableRoles; // Ej: ['Residente', 'Administrador / Junta', 'superadmin']

  const RoleSelectorView({
    super.key,
    required this.userEmail,
    required this.availableRoles,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Seleccionar Perfil de Acceso'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginView()),
              );
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.supervised_user_circle_rounded,
                  size: 64,
                  color: Colors.indigo,
                ),
                const SizedBox(height: 16),
                const Text(
                  '¿Cómo deseas ingresar hoy?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.indigo,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  userEmail,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
                const SizedBox(height: 32),

                // Generamos dinámicamente las opciones según los roles que tenga el usuario
                ...availableRoles.map((role) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: _RoleCard(
                      roleName: role,
                      onTap: () => _navigateToRole(context, role),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ✨ ACTUALIZADO: Cargamos los edificios en el BuildingContext antes de entrar al panel admin
  Future<void> _navigateToRole(BuildContext context, String role) async {
    final supabase = Supabase.instance.client;
    
    // Detectamos si el rol seleccionado es Superadmin o Administrador
    final bool isSuperAdmin = role.toLowerCase().contains('superadmin');
    final bool isAdmin = role.contains('Administrador') || role.contains('Junta') || isSuperAdmin;
    final bool isSecurity = role.contains('Vigilancia') || role.contains('Garita');

    if (isAdmin) {
      try {
        if (isSuperAdmin) {
          // Si es Superadmin, cargamos TODOS los edificios del sistema
          final allBuildings = await supabase.from('buildings').select('id, name');
          BuildingContext.instance.setBuildings(
            List<Map<String, dynamic>>.from(allBuildings),
          );
        } else {
          // Si es Admin normal, buscamos su edificio asignado en 'profiles'
          final userId = supabase.auth.currentUser?.id;
          if (userId != null) {
            final profile = await supabase
                .from('profiles')
                .select('building_id')
                .eq('id', userId)
                .maybeSingle();

            final buildingId = profile?['building_id'];
            if (buildingId != null) {
              final singleBuilding = await supabase
                  .from('buildings')
                  .select('id, name')
                  .eq('id', buildingId)
                  .single();
              BuildingContext.instance.setBuildings([singleBuilding]);
            }
          }
        }
      } catch (e) {
        debugPrint('Error cargando edificios para el rol admin: $e');
      }

      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AdminDashboardView(userEmail: userEmail),
        ),
      );
    } else if (isSecurity) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const VisitorLogView(),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ResidentDashboardView(userEmail: userEmail),
        ),
      );
    }
  }
}

class _RoleCard extends StatelessWidget {
  final String roleName;
  final VoidCallback onTap;

  const _RoleCard({required this.roleName, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final bool isSuperAdmin = roleName.toLowerCase().contains('superadmin');
    final bool isAdmin = roleName.contains('Administrador') || roleName.contains('Junta') || isSuperAdmin;
    final bool isSecurity = roleName.contains('Vigilancia') || roleName.contains('Garita');

    Color bgColor = Colors.indigo.shade50;
    Color iconColor = Colors.indigo;
    IconData iconData = Icons.person;
    String subtitle = 'Acceso a tus pagos, reservas y avisos';

    if (isAdmin) {
      bgColor = Colors.indigo.shade900;
      iconColor = Colors.white;
      iconData = isSuperAdmin ? Icons.admin_panel_settings_rounded : Icons.admin_panel_settings;
      subtitle = isSuperAdmin ? 'Control global de múltiples condominios' : 'Acceso a finanzas, recibos y gestión';
    } else if (isSecurity) {
      bgColor = Colors.blueGrey.shade800;
      iconColor = Colors.white;
      iconData = Icons.security;
      subtitle = 'Control de acceso, visitas y garita';
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: bgColor,
                child: Icon(iconData, color: iconColor),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      roleName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
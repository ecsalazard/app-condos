import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../admin/building_setup_view.dart';
import '../dashboard/admin_dashboard_view.dart';
import '../dashboard/resident_dashboard_view.dart';
import '../admin/visitor_log_view.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor global de edificios

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  // Controladores para capturar lo que escribe el usuario
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // Variables de estado
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    // Liberar memoria al cerrar la pantalla
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    // Validar que los campos cumplan las reglas del formulario
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final supabase = Supabase.instance.client;
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      // 1. Autenticación real con Supabase Auth
      final authResponse = await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = authResponse.user;
      if (user == null) {
        throw 'No se pudo obtener la sesión del usuario.';
      }

      // 2. Consultar el perfil del usuario en la tabla 'profiles'
      final profile = await supabase
          .from('profiles')
          .select('role, building_id')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;

      // 3. Manejar primer ingreso o ausencia de perfil (Admin configurando por primera vez)
      if (profile == null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => BuildingSetupView(adminEmail: email),
          ),
        );
        return;
      }

      final String role = profile['role'] ?? 'resident';
      final buildingId = profile['building_id'];

      // 4. CARGAR CONTEXTO DE EDIFICIOS ANTES DE REDIRIGIR
      if (role == 'superadmin') {
        // El Superadmin carga TODOS los edificios del sistema
        final allBuildings = await supabase.from('buildings').select('id, name');
        BuildingContext.instance.setBuildings(
          List<Map<String, dynamic>>.from(allBuildings),
        );
      } else if (role == 'admin' && buildingId != null) {
        // El Administrador normal carga únicamente su edificio asignado
        final singleBuilding = await supabase
            .from('buildings')
            .select('id, name')
            .eq('id', buildingId)
            .single();
        BuildingContext.instance.setBuildings([singleBuilding]);
      }

      // 5. Redirección inteligente según el rol y si ya configuró su edificio
      if (role == 'superadmin' || role == 'admin') {
        if (buildingId == null && role != 'superadmin') {
          // Administrador nuevo que aún no registra su edificio
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => BuildingSetupView(adminEmail: email),
            ),
          );
        } else {
          // Administrador (o Superadmin) con acceso al panel
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => AdminDashboardView(userEmail: email),
            ),
          );
        }
      } else if (role == 'security') {
        // Personal de vigilancia / portería
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const VisitorLogView(),
          ),
        );
      } else {
        // Residente por defecto
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => ResidentDashboardView(userEmail: email),
          ),
        );
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error de acceso: ${e.message}'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ocurrió un error: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // El método build se mantiene exactamente igual a tu diseño original
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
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
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.apartment_rounded,
                        size: 64,
                        color: Colors.indigo,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Mi Condominio',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Ingresa tus credenciales para continuar',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 32),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Correo electrónico',
                          hintText: 'ejemplo@correo.com',
                          prefixIcon: const Icon(Icons.email_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Por favor ingresa tu correo';
                          }
                          if (!value.contains('@')) {
                            return 'Ingresa un correo válido';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Por favor ingresa tu contraseña';
                          }
                          if (value.length < 6) {
                            return 'Debe tener al menos 6 caracteres';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      CustomButton(
                        text: 'Iniciar Sesión',
                        icon: Icons.login_rounded,
                        backgroundColor: Colors.indigo.shade900,
                        isLoading: _isLoading,
                        height: 48,
                        onPressed: _handleLogin,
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
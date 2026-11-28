import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'views/auth/login_view.dart';
import 'views/dashboard/admin_dashboard_view.dart';
import 'views/dashboard/resident_dashboard_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ⚠️ Corregida la URL raíz (sin /rest/v1/) para que Auth y Database funcionen correctamente
  await Supabase.initialize(
    url: 'https://lnnqiodkzoiawvlbztda.supabase.co',
    anonKey: 'sb_publishable_HPeBeCVotB4mP6sKhaoa0g_DrxyhU7L',
  );

  // 1. Aquí arranca todo
  runApp(const MiCondominioApp());
}

class MiCondominioApp extends StatelessWidget {
  const MiCondominioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gestión de Condominios',
      debugShowCheckedModeBanner: false, // Oculta la etiqueta roja de "DEBUG"
      
      // 2. Definimos el tema visual general de la app (colores, diseño Material 3)
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      
      // 3. Evaluamos si existe sesión activa antes de mostrar el LoginView
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isLoading = true;
  Widget _defaultHome = const LoginView();

  @override
  void initState() {
    super.initState();
    _checkSessionAndRole();
  }

  Future<void> _checkSessionAndRole() async {
    try {
      final supabase = Supabase.instance.client;
      final session = supabase.auth.currentSession;

      if (session != null) {
        final user = session.user;
        final profileResponse = await supabase
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .maybeSingle();

        if (profileResponse != null) {
          final role = profileResponse['role'] ?? 'resident';
          final email = user.email ?? '';

          if (role == 'admin') {
            _defaultHome = AdminDashboardView(userEmail: email);
          } else {
            _defaultHome = ResidentDashboardView(userEmail: email);
          }
        }
      }
    } catch (e) {
      debugPrint('Error al verificar sesión: $e');
      _defaultHome = const LoginView();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.indigo.shade900,
        body: const Center(
          child: CircularProgressIndicator(
            color: Colors.white,
          ),
        ),
      );
    }

    return _defaultHome;
  }
}
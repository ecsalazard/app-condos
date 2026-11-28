import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/visitor_model.dart';

class VisitorLogView extends StatefulWidget {
  const VisitorLogView({super.key});

  @override
  State<VisitorLogView> createState() => _VisitorLogViewState();
}

class _VisitorLogViewState extends State<VisitorLogView> {
  final supabase = Supabase.instance.client;
  late Future<List<VisitorModel>> _visitorsFuture;

  @override
  void initState() {
    super.initState();
    _visitorsFuture = _fetchVisitors();
  }

  Future<List<VisitorModel>> _fetchVisitors() async {
    final user = supabase.auth.currentUser;
    if (user == null) return [];

    final profile = await supabase
        .from('profiles')
        .select('building_id')
        .eq('id', user.id)
        .single();

    final buildingId = profile['building_id'];
    if (buildingId == null) return [];

    final response = await supabase
        .from('visitor_logs')
        .select()
        .eq('building_id', buildingId)
        .order('expected_date', ascending: false);

    return (response as List).map((json) => VisitorModel.fromJson(json)).toList();
  }

  Future<void> _updateStatus(String visitorId, String newStatus) async {
    try {
      await supabase
          .from('visitor_logs')
          .update({'status': newStatus})
          .eq('id', visitorId);

      setState(() {
        _visitorsFuture = _fetchVisitors();
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Estado de acceso actualizado con éxito')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al actualizar: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Control de Acceso y Visitantes'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<List<VisitorModel>>(
        future: _visitorsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final visitors = snapshot.data ?? [];

          if (visitors.isEmpty) {
            return const Center(
              child: Text('No hay registros de visitas pendientes.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: visitors.length,
            itemBuilder: (context, index) {
              final v = visitors[index];
              bool isCheckedIn = v.status == 'checked_in';

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: isCheckedIn ? Colors.green.shade100 : Colors.indigo.shade100,
                    child: Icon(
                      isCheckedIn ? Icons.how_to_reg : Icons.person,
                      color: isCheckedIn ? Colors.green.shade800 : Colors.indigo.shade800,
                    ),
                  ),
                  title: Text(v.visitorName, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Cédula: ${v.visitorId}\nFecha: ${v.expectedDate}'),
                  isThreeLine: true,
                  trailing: Switch(
                    value: isCheckedIn,
                    activeThumbColor: Colors.green,
                    onChanged: (val) {
                      _updateStatus(v.id, val ? 'checked_in' : 'pending');
                    },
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
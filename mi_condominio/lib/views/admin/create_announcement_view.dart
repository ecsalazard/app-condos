import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';

class CreateAnnouncementView extends StatefulWidget {
  const CreateAnnouncementView({super.key});

  @override
  State<CreateAnnouncementView> createState() => _CreateAnnouncementViewState();
}

class _CreateAnnouncementViewState extends State<CreateAnnouncementView> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  
  String _selectedPriority = 'normal'; // 'normal', 'important', 'urgent'
  bool _isLoading = false;
  final supabase = Supabase.instance.client;

  final Map<String, String> _priorities = {
    'normal': 'Informativo',
    'important': 'Importante',
    'urgent': 'Urgente / Alerta',
  };

  Future<void> _publishAnnouncement() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw 'No hay sesión activa';

      // 1. Obtenemos el building_id del admin logueado
      final profile = await supabase
          .from('profiles')
          .select('building_id')
          .eq('id', user.id)
          .single();

      final buildingId = profile['building_id'];
      if (buildingId == null) throw 'El administrador no tiene edificio asignado.';

      // 2. Insertamos el comunicado en Supabase
      await supabase.from('announcements').insert({
        'building_id': buildingId,
        'title': _titleController.text.trim(),
        'content': _contentController.text.trim(),
        'priority': _selectedPriority,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('¡Comunicado publicado con éxito para todo el edificio!'),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al publicar: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Publicar Anuncio o Comunicado'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: Center(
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
                      const Icon(Icons.campaign_rounded, size: 56, color: Colors.indigo),
                      const SizedBox(height: 16),
                      const Text(
                        'Nuevo Comunicado',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Este aviso será visible de inmediato para todos los residentes del edificio.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                      const SizedBox(height: 28),

                      // Título del Anuncio
                      TextFormField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          labelText: 'Título del Comunicado *',
                          hintText: 'Ej: Mantenimiento de Ascensores',
                          prefixIcon: const Icon(Icons.title),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa el título' : null,
                      ),
                      const SizedBox(height: 16),

                      // Selector de Prioridad
                      DropdownButtonFormField<String>(
                        initialValue: _selectedPriority,
                        decoration: InputDecoration(
                          labelText: 'Nivel de Prioridad',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.flag_outlined),
                        ),
                        items: _priorities.entries.map((entry) {
                          return DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedPriority = val ?? 'normal'),
                      ),
                      const SizedBox(height: 16),

                      // Contenido / Mensaje
                      TextFormField(
                        controller: _contentController,
                        maxLines: 5,
                        decoration: InputDecoration(
                          labelText: 'Contenido del Mensaje *',
                          hintText: 'Escribe aquí los detalles del comunicado...',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa el contenido' : null,
                      ),
                      const SizedBox(height: 28),

                      // Botón Publicar usando CustomButton
                      CustomButton(
                        text: 'Publicar Comunicado',
                        icon: Icons.send_rounded,
                        backgroundColor: Colors.indigo.shade800,
                        isLoading: _isLoading,
                        height: 48,
                        onPressed: _publishAnnouncement,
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
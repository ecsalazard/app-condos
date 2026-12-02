import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/custom_button.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor global de edificios

class CreatePollView extends StatefulWidget {
  const CreatePollView({super.key});

  @override
  State<CreatePollView> createState() => _CreatePollViewState();
}

class _CreatePollViewState extends State<CreatePollView> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  // Opciones por defecto para una asamblea típica
  final List<TextEditingController> _optionControllers = [
    TextEditingController(text: 'A favor'),
    TextEditingController(text: 'En contra'),
    TextEditingController(text: 'Abstención'),
  ];

  bool _isLoading = false;
  final supabase = Supabase.instance.client;

  void _addOptionField() {
    setState(() {
      _optionControllers.add(TextEditingController());
    });
  }

  void _removeOptionField(int index) {
    if (_optionControllers.length > 2) {
      setState(() {
        _optionControllers[index].dispose();
        _optionControllers.removeAt(index);
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debe mantener al menos 2 opciones de votación.')),
      );
    }
  }

  Future<void> _submitPoll() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // 1. Obtenemos el building_id activo directamente del contexto global
      final buildingId = BuildingContext.instance.selectedBuildingId;
      if (buildingId == null) throw 'No hay un edificio seleccionado.';

      List<String> optionsList = _optionControllers
          .map((c) => c.text.trim())
          .where((text) => text.isNotEmpty)
          .toList();

      if (optionsList.length < 2) {
        throw 'Debe ingresar al menos 2 opciones válidas.';
      }

      // 2. Insertamos la votación en Supabase ligada al edificio activo
      await supabase.from('polls').insert({
        'building_id': buildingId,
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'options': optionsList,
        'is_active': true,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('¡Asamblea o votación creada con éxito!'),
          backgroundColor: Colors.green.shade700,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    for (var c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Crear Votación o Asamblea'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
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
                      const Icon(Icons.how_to_vote_rounded, size: 56, color: Colors.indigo),
                      const SizedBox(height: 16),
                      const Text(
                        'Nueva Consulta Vecinal',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.indigo),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Plantee el tema de discusión y las opciones habilitadas para la votación de los propietarios.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                      const SizedBox(height: 28),

                      TextFormField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          labelText: 'Título del Punto a Tratar *',
                          hintText: 'Ej: Aprobación de presupuesto para impermeabilización',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: 'Descripción / Contexto de la Asamblea *',
                          hintText: 'Detalles técnicos o financieros que los vecinos deben conocer...',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 24),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Opciones de Respuesta', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          TextButton.icon(
                            onPressed: _addOptionField,
                            icon: const Icon(Icons.add),
                            label: const Text('Añadir Opción'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      ..._optionControllers.asMap().entries.map((entry) {
                        int index = entry.key;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: entry.value,
                                  decoration: InputDecoration(
                                    labelText: 'Opción ${index + 1}',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () => _removeOptionField(index),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 24),

                      CustomButton(
                        text: 'Publicar Votación',
                        icon: Icons.send_rounded,
                        backgroundColor: Colors.indigo.shade800,
                        isLoading: _isLoading,
                        height: 48,
                        onPressed: _submitPoll,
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
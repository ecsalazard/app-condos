import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/poll_model.dart';
import '../../core/utils/building_context.dart'; // 👈 Importamos nuestro gestor de contexto global

class PollsView extends StatefulWidget {
  const PollsView({super.key});

  @override
  State<PollsView> createState() => _PollsViewState();
}

class _PollsViewState extends State<PollsView> {
  final supabase = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _pollsDataFuture;

  @override
  void initState() {
    super.initState();
    _pollsDataFuture = _fetchPollsAndVotes();
  }

  Future<List<Map<String, dynamic>>> _fetchPollsAndVotes() async {
    // Obtenemos el contexto unificado (soporta residente real y vista previa de superadmin)
    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id'];
    final unitId = contextData['unit_id'];

    if (buildingId == null) return [];

    // 1. Obtener encuestas del edificio
    final pollsResponse = await supabase
        .from('polls')
        .select()
        .eq('building_id', buildingId)
        .order('created_at', ascending: false);

    final pollsList = pollsResponse as List;
    if (pollsList.isEmpty) return [];

    // 2. Obtener votos emitidos por este edificio para calcular totales y ver si la unidad ya votó
    final votesResponse = await supabase
        .from('poll_votes')
        .select()
        .inFilter('poll_id', pollsList.map((p) => p['id']).toList());

    final votesList = votesResponse as List;
    List<Map<String, dynamic>> combinedList = [];

    for (var pollJson in pollsList) {
      final poll = PollModel.fromJson(pollJson);
      final pollVotes = votesList.where((v) => v['poll_id'] == poll.id).toList();
      
      // Verificar si la unidad actual (o en modo preview) ya votó en esta encuesta
      final userVoteRecord = pollVotes.firstWhere(
        (v) => v['unit_id'] == unitId,
        orElse: () => {},
      );

      bool hasVoted = userVoteRecord.isNotEmpty;
      String? selectedOption = hasVoted ? userVoteRecord['selected_option'] : null;

      // Calcular conteo por opción
      Map<String, int> counts = {};
      for (var opt in poll.options) {
        counts[opt] = pollVotes.where((v) => v['selected_option'] == opt).length;
      }

      combinedList.add({
        'poll': poll,
        'hasVoted': hasVoted,
        'selectedOption': selectedOption,
        'totalVotes': pollVotes.length,
        'counts': counts,
      });
    }

    return combinedList;
  }

  Future<void> _castVote(String pollId, String option) async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      // Obtenemos el contexto unificado para garantizar que vota la unidad activa (residente o preview)
      final contextData = await BuildingContext.instance.resolveResidentContext();
      final unitId = contextData['unit_id'];

      if (unitId == null) {
        throw 'Tu cuenta no tiene una unidad (apartamento) asociada para emitir voto.';
      }

      await supabase.from('poll_votes').insert({
        'poll_id': pollId,
        'unit_id': unitId,
        'user_id': user.id,
        'selected_option': option,
      });

      setState(() {
        _pollsDataFuture = _fetchPollsAndVotes();
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('¡Voto registrado con éxito!'), backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al emitir voto: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Asambleas y Votaciones'),
        backgroundColor: Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _pollsDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final data = snapshot.data ?? [];

          if (data.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.poll_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  const Text('No hay asambleas o votaciones activas.', style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: data.length,
            itemBuilder: (context, index) {
              final item = data[index];
              final PollModel poll = item['poll'];
              final bool hasVoted = item['hasVoted'];
              final String? selectedOption = item['selectedOption'];
              final int totalVotes = item['totalVotes'];
              final Map<String, int> counts = item['counts'];

              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              poll.title,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: poll.isActive ? Colors.green.shade50 : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: poll.isActive ? Colors.green : Colors.grey),
                            ),
                            child: Text(
                              poll.isActive ? 'ACTIVA' : 'FINALIZADA',
                              style: TextStyle(
                                color: poll.isActive ? Colors.green.shade800 : Colors.grey.shade700,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(poll.description, style: TextStyle(color: Colors.grey[700], height: 1.3)),
                      const Divider(height: 24),

                      // Si ya votó o ve resultados, mostrar barras de progreso
                      if (hasVoted) ...[
                        Text(
                          'Tu voto registrado: "$selectedOption"',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo),
                        ),
                        const SizedBox(height: 12),
                        ...poll.options.map((opt) {
                          int count = counts[opt] ?? 0;
                          double percent = totalVotes > 0 ? count / totalVotes : 0.0;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(opt, style: const TextStyle(fontWeight: FontWeight.w500)),
                                    Text('$count votos (${(percent * 100).toStringAsFixed(1)}%)', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: percent,
                                  backgroundColor: Colors.grey[200],
                                  color: Colors.indigo,
                                  minHeight: 8,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                        Text('Total participación: $totalVotes unidades', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                      ] else ...[
                        // Si aún no vota, mostrar opciones como botones interactivos
                        const Text('Selecciona una opción para emitir tu voto (Un solo voto por apartamento):', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 12),
                        ...poll.options.map((opt) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  side: BorderSide(color: Colors.indigo.shade300),
                                ),
                                onPressed: poll.isActive ? () => _castVote(poll.id, opt) : null,
                                child: Text(opt, style: TextStyle(color: Colors.indigo.shade900, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          );
                        }),
                      ],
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
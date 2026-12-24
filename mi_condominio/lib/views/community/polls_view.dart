import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/poll_model.dart';
import '../../core/utils/building_context.dart';

class PollsView extends StatefulWidget {
  const PollsView({super.key});

  @override
  State<PollsView> createState() => _PollsViewState();
}

class _PollsViewState extends State<PollsView> {
  final supabase = Supabase.instance.client;
  late Future<List>> _pollsDataFuture;
  String? _votingPollId;

  @override
  void initState() {
    super.initState();
    _pollsDataFuture = _fetchPollsAndVotes();
    BuildingContext.instance.addListener(_onContextChanged);
  }

  @override
  void dispose() {
    BuildingContext.instance.removeListener(_onContextChanged);
    super.dispose();
  }

  void _onContextChanged() {
    if (!mounted) return;
    _refreshPolls();
  }

  void _refreshPolls() {
    if (!mounted) return;
    setState(() {
      _pollsDataFuture = _fetchPollsAndVotes();
    });
  }

  Future<List>> _fetchPollsAndVotes() async {
    final contextData = await BuildingContext.instance.resolveResidentContext();
    final buildingId = contextData['building_id']?.toString();
    final unitId = contextData['unit_id']?.toString();

    if (buildingId == null || buildingId.isEmpty) return [];

    final pollsResponse = await supabase
        .from('polls')
        .select()
        .eq('building_id', buildingId)
        .order('created_at', ascending: false);

    final pollsList = (pollsResponse as List)
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

    if (pollsList.isEmpty) return [];

    final pollIds = pollsList
        .map((p) => p['id']?.toString())
        .where((id) => id != null && id.isNotEmpty)
        .cast<String>()
        .toList();

    if (pollIds.isEmpty) return [];

    final votesResponse = await supabase
        .from('poll_votes')
        .select()
        .inFilter('poll_id', pollIds);

    final votesList = (votesResponse as List)
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

    final List> combinedList = [];

    for (final pollJson in pollsList) {
      final poll = PollModel.fromJson(pollJson);
      final pollVotes = votesList
          .where((v) => v['poll_id']?.toString() == poll.id)
          .toList();

      Map<String, dynamic>? userVoteRecord;
      if (unitId != null && unitId.isNotEmpty) {
        for (final v in pollVotes) {
          if (v['unit_id']?.toString() == unitId) {
            userVoteRecord = v;
            break;
          }
        }
      }

      final bool hasVoted = userVoteRecord != null;
      final String? selectedOption =
          hasVoted ? userVoteRecord['selected_option']?.toString() : null;

      final Map<String, int> counts = {};
      for (final opt in poll.options) {
        counts[opt] = pollVotes
            .where((v) => v['selected_option']?.toString() == opt)
            .length;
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
    if (_votingPollId != null) return;

    final user = supabase.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debes iniciar sesión para emitir un voto.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _votingPollId = pollId);

    try {
      final contextData =
          await BuildingContext.instance.resolveResidentContext();
      final unitId = contextData['unit_id']?.toString();

      if (unitId == null || unitId.isEmpty) {
        throw 'Tu cuenta no tiene una unidad (apartamento) asociada para emitir voto.';
      }

      await supabase.from('poll_votes').insert({
        'poll_id': pollId,
        'unit_id': unitId,
        'user_id': user.id,
        'selected_option': option,
      });

      if (!mounted) return;
      setState(() {
        _votingPollId = null;
        _pollsDataFuture = _fetchPollsAndVotes();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Voto registrado con éxito!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _votingPollId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al emitir voto: $e'),
          backgroundColor: Colors.red,
        ),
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
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar votaciones',
            onPressed: _refreshPolls,
          ),
        ],
      ),
      body: FutureBuilder<List>>(
        future: _pollsDataFuture,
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

          final data = snapshot.data ?? [];

          if (data.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.poll_outlined,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'No hay asambleas o votaciones activas.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _refreshPolls(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: data.length,
              itemBuilder: (context, index) {
                final item = data[index];
                final PollModel poll = item['poll'];
                final bool hasVoted = item['hasVoted'] == true;
                final String? selectedOption = item['selectedOption']?.toString();
                final int totalVotes = (item['totalVotes'] as int?) ?? 0;
                final Map<String, int> counts =
                    Map<String, int>.from(item['counts'] ?? {});
                final bool isThisPollVoting = _votingPollId == poll.id;

                return Card(
                  elevation: 3,
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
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
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: poll.isActive
                                    ? Colors.green.shade50
                                    : Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      poll.isActive ? Colors.green : Colors.grey,
                                ),
                              ),
                              child: Text(
                                poll.isActive ? 'ACTIVA' : 'FINALIZADA',
                                style: TextStyle(
                                  color: poll.isActive
                                      ? Colors.green.shade800
                                      : Colors.grey.shade700,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          poll.description,
                          style: TextStyle(
                            color: Colors.grey[700],
                            height: 1.3,
                          ),
                        ),
                        const Divider(height: 24),
                        if (hasVoted) ...[
                          Text(
                            'Tu voto registrado: "${selectedOption ?? ''}"',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.indigo,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...poll.options.map((opt) {
                            final int count = counts[opt] ?? 0;
                            final double percent =
                                totalVotes > 0 ? count / totalVotes : 0.0;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        opt,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        '$count votos (${(percent * 100).toStringAsFixed(1)}%)',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 12,
                                        ),
                                      ),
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
                          Text(
                            'Total participación: $totalVotes unidades',
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 12,
                            ),
                          ),
                        ] else ...[
                          const Text(
                            'Selecciona una opción para emitir tu voto (Un solo voto por apartamento):',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...poll.options.map((opt) {
                            final bool canVote =
                                poll.isActive && !isThisPollVoting;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    side: BorderSide(
                                      color: Colors.indigo.shade300,
                                    ),
                                  ),
                                  onPressed: canVote
                                      ? () => _castVote(poll.id, opt)
                                      : null,
                                  child: Text(
                                    isThisPollVoting
                                        ? 'Registrando voto...'
                                        : opt,
                                    style: TextStyle(
                                      color: Colors.indigo.shade900,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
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
            ),
          );
        },
      ),
    );
  }
}
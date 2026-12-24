import 'package:flutter/material.dart';

class BuildingSelectorDropdown extends StatelessWidget {
  final bool isSuperAdmin;
  final String? currentBuildingId;
  final List> buildings;
  final ValueChanged<String?> onBuildingChanged;

  const BuildingSelectorDropdown({
    super.key,
    required this.isSuperAdmin,
    required this.currentBuildingId,
    required this.buildings,
    required this.onBuildingChanged,
  });

  @override
  Widget build(BuildContext context) {
    // Si no aplica selector múltiple o aún no hay edificios cargados, no renderiza nada
    if (!isSuperAdmin || buildings.isEmpty) {
      return const SizedBox.shrink();
    }

    // 1. Deduplicar por id normalizado a String para evitar excepciones de valores repetidos
    final Map<String, Map<String, dynamic>> uniqueById = {};
    for (final building in buildings) {
      final id = building['id']?.toString().trim();
      if (id != null && id.isNotEmpty) {
        uniqueById[id] = building;
      }
    }

    final uniqueBuildings = uniqueById.values.toList();
    if (uniqueBuildings.isEmpty) {
      return const SizedBox.shrink();
    }

    // 2. Construir ítems garantizando valores únicos tipo String
    final items = uniqueBuildings.map<DropdownMenuItem<String>>((building) {
      final id = building['id'].toString().trim();
      final name = (building['name'] ?? 'Condominio sin nombre').toString();
      return DropdownMenuItem<String>(
        value: id,
        child: Text(
          name,
          style: const TextStyle(color: Colors.white),
          overflow: TextOverflow.ellipsis,
        ),
      );
    }).toList();

    // 3. Calcular un valor seguro que exista exactamente una vez en items
    final normalizedCurrent = currentBuildingId?.toString().trim();
    final String? safeValue;
    if (normalizedCurrent != null &&
        items.where((item) => item.value == normalizedCurrent).length == 1) {
      safeValue = normalizedCurrent;
    } else {
      safeValue = items.first.value;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 2.0),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: safeValue,
          isExpanded: true,
          dropdownColor: Colors.indigo.shade900,
          icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
          items: items,
          onChanged: onBuildingChanged,
        ),
      ),
    );
  }
}
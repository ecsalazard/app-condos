import 'package:flutter/material.dart';

class BuildingSelectorDropdown extends StatelessWidget {
  final bool isSuperAdmin;
  final String? currentBuildingId;
  final List<Map<String, dynamic>> buildings;
  final ValueChanged<String?> onBuildingChanged;

  const BuildingSelectorDropdown({
    Key? key,
    required this.isSuperAdmin,
    required this.currentBuildingId,
    required this.buildings,
    required this.onBuildingChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Si no es superadmin o la lista está vacía, no muestra el desplegable de cambio múltiple
    if (!isSuperAdmin || buildings.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 2.0),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: currentBuildingId != null && buildings.any((b) => b['id'].toString() == currentBuildingId)
              ? currentBuildingId
              : (buildings.isNotEmpty ? buildings.first['id'].toString() : null),
          dropdownColor: Colors.indigo.shade900,
          icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
          items: buildings.map((building) {
            return DropdownMenuItem<String>(
              value: building['id'].toString(),
              child: Text(
                building['name'] ?? 'Condominio sin nombre',
                style: const TextStyle(color: Colors.white),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: onBuildingChanged,
        ),
      ),
    );
  }
}
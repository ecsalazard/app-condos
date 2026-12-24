import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BuildingContext extends ChangeNotifier {
  // Instancia única (Singleton) para acceder globalmente
  static final BuildingContext instance = BuildingContext._internal();
  BuildingContext._internal();

  String? _selectedBuildingId;
  List> _buildings = [];

  // Propiedades para el Modo Vista Previa de Residente (Superadmin)
  String? _impersonatedUnitId;
  String? _impersonatedUnitLabel;

  String? get selectedBuildingId => _selectedBuildingId;
  List> get buildings => _buildings;

  Map<String, dynamic>? get currentBuilding {
    if (_selectedBuildingId == null) return null;
    for (final b in _buildings) {
      if (b['id']?.toString() == _selectedBuildingId) {
        return b;
      }
    }
    return null;
  }

  String? get impersonatedUnitId => _impersonatedUnitId;
  String? get impersonatedUnitLabel => _impersonatedUnitLabel;
  bool get isImpersonating => _impersonatedUnitId != null;

  // Actualiza la lista de edificios disponibles y selecciona el primero por defecto si no hay uno activo
  void setBuildings(List> newBuildings) {
    final Map<String, Map<String, dynamic>> uniqueById = {};
    for (final b in newBuildings) {
      final id = b['id']?.toString();
      if (id != null && id.isNotEmpty) {
        uniqueById[id] = b;
      }
    }
    _buildings = uniqueById.values.toList();

    if (_buildings.isNotEmpty &&
        (_selectedBuildingId == null ||
            !_buildings.any((b) => b['id'].toString() == _selectedBuildingId))) {
      _selectedBuildingId = _buildings.first['id'].toString();
    } else if (_buildings.isEmpty) {
      _selectedBuildingId = null;
    }
    notifyListeners();
  }

  // Cambia manualmente el edificio activo (usado por el selector del Admin / Superadmin)
  void setSelectedBuilding(String? buildingId) {
    if (buildingId != null && _selectedBuildingId != buildingId) {
      _selectedBuildingId = buildingId;
      // Al cambiar de edificio, limpiamos cualquier vista previa de unidad del edificio anterior
      _impersonatedUnitId = null;
      _impersonatedUnitLabel = null;
      notifyListeners();
    }
  }

  // Alias de compatibilidad en caso de ser llamado como selectBuilding
  void selectBuilding(String? buildingId) => setSelectedBuilding(buildingId);

  // Recarga la lista de edificios del usuario desde Supabase
  Future<void> loadBuildingsForUser() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;
    if (user == null) return;

    final profile = await supabase
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();

    final role = profile?['role']?.toString();

    if (role == 'superadmin') {
      final response = await supabase
          .from('buildings')
          .select('id, name')
          .order('name', ascending: true);
      setBuildings(List>.from(response));
    } else {
      final response = await supabase
          .from('admin_buildings')
          .select('buildings(id, name)')
          .eq('admin_id', user.id);

      final List> userBuildings = [];
      for (final row in response) {
        final buildingData = row['buildings'];
        if (buildingData is Map) {
          userBuildings.add(Map<String, dynamic>.from(buildingData));
        }
      }
      setBuildings(userBuildings);
    }
  }

  /// Activa el modo vista previa de un apartamento específico (para auditoría del Superadmin)
  void startResidentPreview({required String unitId, required String unitLabel}) {
    _impersonatedUnitId = unitId;
    _impersonatedUnitLabel = unitLabel;
    notifyListeners();
  }

  /// Sale del modo vista previa y vuelve a la vista normal
  void stopResidentPreview() {
    _impersonatedUnitId = null;
    _impersonatedUnitLabel = null;
    notifyListeners();
  }

  /// Resuelve de forma segura el building_id y unit_id para cualquier vista de residente.
  /// Prioriza el modo vista previa del Superadmin; si no está activo, lee el perfil real.
  Future> resolveResidentContext() async {
    // 1. Si el superadmin está auditando una unidad específica en el edificio seleccionado
    if (_impersonatedUnitId != null && _selectedBuildingId != null) {
      return {
        'building_id': _selectedBuildingId,
        'unit_id': _impersonatedUnitId,
        'unit_label': _impersonatedUnitLabel ?? 'Unidad en Vista Previa',
        'is_preview': 'true',
      };
    }

    // 2. Flujo normal: residente real logueado
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;
    if (user == null) {
      return {'building_id': null, 'unit_id': null, 'is_preview': 'false'};
    }

    final profile = await supabase
        .from('profiles')
        .select('building_id, unit_id, units(tower, unit_number)')
        .eq('id', user.id)
        .maybeSingle();

    if (profile == null) {
      return {'building_id': null, 'unit_id': null, 'is_preview': 'false'};
    }

    String? unitLabel;
    if (profile['units'] is Map) {
      final tower = profile['units']['tower']?.toString() ?? '';
      final num = profile['units']['unit_number']?.toString() ?? '';
      unitLabel = (tower.isNotEmpty && tower != 'Única') ? '$tower - $num' : num;
    }

    return {
      'building_id': profile['building_id']?.toString(),
      'unit_id': profile['unit_id']?.toString(),
      'unit_label': unitLabel,
      'is_preview': 'false',
    };
  }

  // Limpia el contexto completo al cerrar sesión
  void clear() {
    _selectedBuildingId = null;
    _buildings = [];
    _impersonatedUnitId = null;
    _impersonatedUnitLabel = null;
    notifyListeners();
  }
}
import 'package:hive_flutter/hive_flutter.dart';
import 'package:latlong2/latlong.dart';
import 'poi_service.dart';

class PersistenceService {
  static const String boxName = 'explored_cells';
  static const String streetBoxName = 'street_mastery';
  late Box _box;
  late Box _streetBox;

  Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox(boxName);
    _streetBox = await Hive.openBox(streetBoxName);
  }

  // Grid System: Rounding to 4 decimal places (~11 meters at equator)
  // This groups nearby points into a single "Cell"
  String _getGridKey(double lat, double lng) {
    final latStr = lat.toStringAsFixed(4);
    final lngStr = lng.toStringAsFixed(4);
    return "$latStr,$lngStr";
  }

  // Convert key back to LatLng (Center of the cell)
  LatLng _keyToLatLng(String key) {
    final parts = key.split(',');
    return LatLng(double.parse(parts[0]), double.parse(parts[1]));
  }

  Future<bool> storeVisited(LatLng position) async {
    final key = _getGridKey(position.latitude, position.longitude);
    if (!_box.containsKey(key)) {
      // We store 'true' or timestamp. Value doesn't matter much yet.
      await _box.put(key, DateTime.now().toIso8601String());
      return true; // New discovery
    }
    return false; // Already visited
  }

  List<LatLng> getVisitedCells() {
    final keys = _box.keys.cast<String>();
    return keys.map((k) => _keyToLatLng(k)).toList();
  }

  Future<void> setInt(String key, int value) async {
    var box = await Hive.openBox('settings');
    await box.put(key, value);
  }

  Future<int> getInt(String key, {int defaultValue = 0}) async {
    var box = await Hive.openBox('settings');
    return box.get(key, defaultValue: defaultValue);
  }

  Future<void> setBool(String key, bool value) async {
    var box = await Hive.openBox('settings');
    await box.put(key, value);
  }

  Future<bool> getBool(String key, {bool defaultValue = false}) async {
    var box = await Hive.openBox('settings');
    return box.get(key, defaultValue: defaultValue);
  }

  // User POIs (Beacons, etc.)
  Future<void> saveUserPois(List<Poi> pois) async {
    var box = await Hive.openBox('user_data');
    final List<Map<String, dynamic>> jsonList = pois
        .map((p) => p.toJson())
        .toList();
    await box.put('user_pois', jsonList);
  }

  Future<List<Poi>> getUserPois() async {
    var box = await Hive.openBox('user_data');
    final List<dynamic>? data = box.get('user_pois');
    if (data == null) return [];

    return data.map((e) => Poi.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  // Street Mastery Logic
  // Returns total unique cells visited for this street
  int addStreetProgress(String streetName, double lat, double lng) {
    final key = _getGridKey(lat, lng);

    // Get existing list of cells for this street
    List<String> visitedCells = _streetBox
        .get(streetName, defaultValue: <String>[])
        .cast<String>();

    if (!visitedCells.contains(key)) {
      visitedCells.add(key);
      _streetBox.put(streetName, visitedCells);
    }

    return visitedCells.length;
  }

  int getStreetProgress(String streetName) {
    List<String> visitedCells = _streetBox
        .get(streetName, defaultValue: <String>[])
        .cast<String>();
    return visitedCells.length;
  }

  Future<void> clearAll() async {
    await _box.clear();
    await _streetBox.clear();
  }
}

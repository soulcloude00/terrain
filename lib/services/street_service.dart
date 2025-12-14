import 'persistence_service.dart';

class StreetService {
  final PersistenceService _persistence;

  StreetService(this._persistence);

  // Constants
  static const int _cellsPerLevel = 10; // ~100m approx
  static const double _metersPerCell = 11.0;

  StreetMasteryInfo getProgress(String streetName, double lat, double lng) {
    // Add current location to progress
    final totalCells = _persistence.addStreetProgress(streetName, lat, lng);

    // Calculate Level
    final level = (totalCells / _cellsPerLevel).floor() + 1;

    // Calculate Distance (Approx)
    final distanceMeters = totalCells * _metersPerCell;

    // Calculate progress to next level (0.0 to 1.0)
    final progressToNext = (totalCells % _cellsPerLevel) / _cellsPerLevel;

    return StreetMasteryInfo(
      streetName: streetName,
      level: level,
      totalDistanceMeters: distanceMeters.toInt(),
      progressToNextLevel: progressToNext,
    );
  }

  // Just get info without updating (for initial load etc)
  StreetMasteryInfo getInfo(String streetName) {
    final totalCells = _persistence.getStreetProgress(streetName);
    final level = (totalCells / _cellsPerLevel).floor() + 1;
    final distanceMeters = totalCells * _metersPerCell;
    final progressToNext = (totalCells % _cellsPerLevel) / _cellsPerLevel;

    return StreetMasteryInfo(
      streetName: streetName,
      level: level,
      totalDistanceMeters: distanceMeters.toInt(),
      progressToNextLevel: progressToNext,
    );
  }
}

class StreetMasteryInfo {
  final String streetName;
  final int level;
  final int totalDistanceMeters;
  final double progressToNextLevel; // 0.0 - 1.0

  StreetMasteryInfo({
    required this.streetName,
    required this.level,
    required this.totalDistanceMeters,
    required this.progressToNextLevel,
  });
}

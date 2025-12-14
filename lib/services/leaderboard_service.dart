import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // Added
import 'geocoding_service.dart';
import 'persistence_service.dart';

class LeaderboardEntry {
  final String name;
  final int xp;
  final int level;
  final String color;

  LeaderboardEntry({
    required this.name,
    required this.xp,
    required this.level,
    required this.color,
  });
}

class LeaderboardService extends ChangeNotifier {
  final PersistenceService _persistence;

  List<LeaderboardEntry> _globalRankings = [];
  List<LeaderboardEntry> get globalRankings => _globalRankings;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  LeaderboardService(this._persistence);

  List<LeaderboardEntry> _localRankings = [];
  List<LeaderboardEntry> get localRankings => _localRankings;

  String _currentDistrict = "Unknown";
  String get currentDistrict => _currentDistrict;

  // Fetch Logic
  Future<void> fetchGlobalLeaderboard() async {
    _isLoading = true;
    notifyListeners();

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .orderBy('xp', descending: true)
          .limit(50)
          .get();

      _globalRankings = _mapSnapshotToEntries(snapshot);
    } catch (e) {
      debugPrint("Global Leaderboard Error: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchLocalLeaderboard(String district) async {
    _isLoading = true;
    _currentDistrict = district;
    notifyListeners();

    try {
      // Composite Index Required: district ASC, xp DESC
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('district', isEqualTo: district)
          .orderBy('xp', descending: true)
          .limit(50)
          .get();

      _localRankings = _mapSnapshotToEntries(snapshot);
    } catch (e) {
      debugPrint("Local Leaderboard Error: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  List<LeaderboardEntry> _mapSnapshotToEntries(QuerySnapshot snapshot) {
    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return LeaderboardEntry(
        name: data['username'] ?? 'Unknown Explorer',
        xp: data['xp'] ?? 0,
        level: data['level'] ?? 1,
        color: data['playerColor'] ?? 'BLUE',
      );
    }).toList();
  }

  String getLeagueBadge(int rank, int total) {
    // Top 1% -> Legend
    // Top 5% -> Platinum
    // Top 20% -> Gold
    // Top 50% -> Silver
    // Else -> Bronze
    if (total == 0) return "BRONZE";
    double percentile = rank / total;

    if (percentile <= 0.01) return "LEGEND";
    if (percentile <= 0.05) return "PLATINUM";
    if (percentile <= 0.20) return "GOLD";
    if (percentile <= 0.50) return "SILVER";
    return "BRONZE";
  }

  // Sync Player Location for Local Leaderboards
  Future<void> updatePlayerLocation(String uid, double lat, double lng) async {
    // 1. Get Administrative Area
    // We instantiate GeocodingService here or inject it. Since it's stateless, new is fine.
    // Ideally use dependency injection, but 'new' is safe here.
    final geo = GeocodingService(); // Requires import
    final metadata = await geo.getAdministrativeArea(lat, lng);

    if (metadata != null) {
      // 2. Update User Profile
      try {
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'district': metadata['district'],
          'city': metadata['city'],
          'state': metadata['state'],
          'country': metadata['country'],
          'lastLocationUpdate': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        _currentDistrict = metadata['district'] ?? "Unknown";
        notifyListeners();

        debugPrint("Location Synced: ${metadata['district']}");
      } catch (e) {
        debugPrint("Location Sync Error: $e");
      }
    }
  }

  Future<void> syncScore(int xp, int level, String color) async {
    // TODO: Push to Firestore
    debugPrint("Syncing Score: $xp XP, Level $level");
  }
}

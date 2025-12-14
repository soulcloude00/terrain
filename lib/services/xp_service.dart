import 'dart:async'; // Added
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // Added
import 'package:firebase_auth/firebase_auth.dart'; // Added
import 'persistence_service.dart';
import 'audio_service.dart'; // Added

class XPService extends ChangeNotifier {
  final PersistenceService _persistence;
  final _xpEarnedController = StreamController<int>.broadcast();
  Stream<int> get xpEarnedStream => _xpEarnedController.stream;

  // TODO: Inject AuthService or handle sync in a separate user_service
  // For now we keep XPService local-primary but ready for sync

  int _currentXP = 0;
  int _currentLevel = 1;
  int _radarRadius = 200; // Base radius in meters
  int _fogBits = 0;
  double _totalDistanceMeters = 0.0;
  double _distanceAccumulator = 0.0;
  String _playerColor = "BLUE";

  Map<String, int> _inventory = {}; // itemId -> count

  XPService(this._persistence);

  int get currentXP => _currentXP;
  int get currentLevel => _currentLevel;
  int get radarRadius => _radarRadius;
  int get fogBits => _fogBits;
  double get totalDistanceMeters => _totalDistanceMeters;
  String get playerColor => _playerColor;
  Map<String, int> get inventory => Map.unmodifiable(_inventory);

  // XP to next level: Level * 1000 (Linear-ish scaling)
  int get xpToNextLevel => _currentLevel * 1000;

  // Cloud Sync
  Future<void> syncToFirestore(String uid) async {
    try {
      final userDoc = FirebaseFirestore.instance.collection('users').doc(uid);
      final snapshot = await userDoc.get();

      if (snapshot.exists) {
        // Cloud Wins
        final data = snapshot.data()!;
        _currentXP = data['xp'] ?? _currentXP;
        _currentLevel = data['level'] ?? _currentLevel;
        _fogBits = data['fogBits'] ?? _fogBits;
        _totalDistanceMeters = (data['totalDistance'] ?? _totalDistanceMeters)
            .toDouble();
        _playerColor = data['playerColor'] ?? _playerColor;

        // Load Inventory
        if (data['inventory'] != null) {
          _inventory = Map<String, int>.from(data['inventory']);
        }

        _updateStats();
        notifyListeners();
      } else {
        // First time online, push local data
        await _pushToFirestore(uid);
      }
    } catch (e) {
      debugPrint("Sync Error: $e");
    }
  }

  Future<void> _pushToFirestore(String uid) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'username': user?.displayName ?? "Unknown Explorer", // Added
        'xp': _currentXP,
        'level': _currentLevel,
        'fogBits': _fogBits,
        'totalDistance': _totalDistanceMeters,
        'playerColor': _playerColor,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("Push Error: $e");
    }
  }

  Future<void> init() async {
    _currentXP = await _persistence.getInt('player_xp') ?? 0;
    _currentLevel = await _persistence.getInt('player_level') ?? 1;
    _fogBits = await _persistence.getInt('player_bits') ?? 0;
    _totalDistanceMeters = (await _persistence.getInt('player_distance') ?? 0)
        .toDouble();
    _updateStats();
    notifyListeners();

    // Listen to Auth for Auto-Sync
    // Note: This requires XPService to have access to Auth Stream or be controlled by Main
    // For now, we rely on AuthWrapper or ProfileScreen triggering sync manually if needed
    // OR we check FirebaseAuth instance directly here
    FirebaseAuth.instance.userChanges().listen((user) {
      if (user != null) {
        syncToFirestore(user.uid);
      }
    });
  }

  void _updateStats() {
    // Level 1 = 200m, Level 10 = 1100m (+100m per level)
    _radarRadius = 200 + ((_currentLevel - 1) * 100);
  }

  Future<bool> addXP(int amount) async {
    _xpEarnedController.add(amount); // Emit event for UI

    _currentXP += amount;
    bool leveledUp = false;

    // Check for Level Up
    while (_currentXP >= xpToNextLevel) {
      _currentXP -= xpToNextLevel;
      _currentLevel++;
      leveledUp = true;
    }

    _updateStats();

    // Persist
    await _persistence.setInt('player_xp', _currentXP);
    await _persistence.setInt('player_level', _currentLevel);

    // Cloud Sync (Fire & Forget)
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) _pushToFirestore(uid);

    if (leveledUp) {
      AudioService().playLevelUp();
    }

    notifyListeners();
    return leveledUp;
  }

  Future<void> addDistanceWalked(double meters) async {
    _totalDistanceMeters += meters;
    _distanceAccumulator += meters;

    int earned = 0;
    while (_distanceAccumulator >= 100) {
      _distanceAccumulator -= 100;
      earned++;
    }

    if (earned > 0) {
      _fogBits += earned;
      // Also award 1 XP per 100m to encourage walking and trigger floater
      addXP(earned * 1);
      await _persistence.setInt('player_bits', _fogBits);
      AudioService().playFootstep(); // Sound effect for earning a bit/step
      notifyListeners();
    }

    await _persistence.setInt('player_distance', _totalDistanceMeters.toInt());
  }

  Future<bool> spendBits(int amount) async {
    if (_fogBits >= amount) {
      _fogBits -= amount;
      await _persistence.setInt('player_bits', _fogBits);
      // Removed notifyListeners here as it's often called by buyItem which will notify
      return true;
    }
    return false;
  }

  // Buy Item (Consumable or Persistent)
  Future<bool> buyItem(String itemId, int cost) async {
    if (await spendBits(cost)) {
      _inventory.update(itemId, (val) => val + 1, ifAbsent: () => 1);

      // Persist Inventory
      // (Simplified: In a real app we'd need a specific store or JSON string)
      // For now, let's sync to cloud immediately if online,
      // or we could add local persistence for inventory if needed later.
      // We will rely on _pushToFirestore for now as we don't have a complex Hive schema yet.
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        _pushToFirestore(uid);
      }

      notifyListeners();
      return true;
    }
    return false;
  }

  // Consume Item (Returns true if successful)
  Future<bool> consumeItem(String itemId) async {
    if (_inventory.containsKey(itemId) && _inventory[itemId]! > 0) {
      _inventory.update(itemId, (val) => val - 1);
      if (_inventory[itemId] == 0) {
        _inventory.remove(itemId);
      }

      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) _pushToFirestore(uid);

      notifyListeners();
      return true;
    }
    return false;
  }

  void setPlayerColor(String color) {
    _playerColor = color;
    notifyListeners();
    // In a real app, persist this string too
  }
}

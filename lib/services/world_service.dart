import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';
import 'poi_service.dart';

class WorldService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'world_items';

  // Stream of all world items (could filter by geohash later)
  Stream<List<Poi>> getWorldItems() {
    return _firestore
        .collection(_collection)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            return Poi.fromJson(data)..id = doc.id;
          }).toList();
        })
        .handleError((e) {
          // Graceful fallback for offline/missing DB
          print("WorldService Error (Offline Mode): $e");
          return <Poi>[]; // Return empty list so stream doesn't die
        });
  }

  // Drop an item into the world
  Future<void> dropItem(Poi item) async {
    try {
      await _firestore.collection(_collection).add(item.toJson());
    } catch (e) {
      print("Drop Failed (Offline): $e");
      // Optional: Store locally if we wanted true offline sync
    }
  }

  // Pickup an item (Transaction to ensure one person gets it)
  Future<bool> pickupItem(String itemId) async {
    final docRef = _firestore.collection(_collection).doc(itemId);

    try {
      return await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) {
          return false; // Already taken
        }

        transaction.delete(docRef);
        return true;
      });
    } catch (e) {
      print("Error picking up item: $e");
      // Fallback: If we are offline/mocking, just say true so UI removes it
      // But for now, returning false prevents "ghost" pickups.
      return false;
    }
  }
}

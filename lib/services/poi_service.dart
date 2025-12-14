import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:flutter/foundation.dart';

class Poi {
  String id;
  final String name;
  final String type; // amenity, leisure, tourism
  final LatLng location;
  bool collected;

  Poi({
    required this.id,
    required this.name,
    required this.type,
    required this.location,
    this.collected = false,
  });

  @override
  String toString() => '$name ($type)';

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type,
    'lat': location.latitude,
    'lng': location.longitude,
    'collected': collected,
  };

  factory Poi.fromJson(Map<String, dynamic> json) {
    return Poi(
      id: json['id'],
      name: json['name'],
      type: json['type'],
      location: LatLng(json['lat'], json['lng']),
      collected: json['collected'] ?? false,
    );
  }
}

class PoiService {
  // Overpass Turbo API endpoint
  static const String _overpassUrl = 'https://overpass-api.de/api/interpreter';

  Future<List<Poi>> scanForPois(
    double lat,
    double lng, {
    double radius = 500,
  }) async {
    // Query for amenities, leisure spots, tourism, and historic places
    // [out:json];
    // (
    //   node["amenity"](around:500, lat, lon);
    //   node["leisure"](around:500, lat, lon);
    //   node["tourism"](around:500, lat, lon);
    //   node["historic"](around:500, lat, lon);
    // );
    // out;

    final query =
        '''
      [out:json][timeout:25];
      (
        node["amenity"~"cafe|restaurant|pub|library|school|place_of_worship"](around:$radius,$lat,$lng);
        node["leisure"~"park|playground|fitness_centre"](around:$radius,$lat,$lng);
        node["tourism"~"attraction|artwork|museum"](around:$radius,$lat,$lng);
        node["historic"](around:$radius,$lat,$lng);
      );
      out body;
    ''';

    try {
      final response = await http.post(
        Uri.parse(_overpassUrl),
        body: {'data': query},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final elements = data['elements'] as List;

        return elements
            .map((e) {
              final tags = e['tags'] ?? {};
              final name = tags['name'] ?? _getGenericName(tags);
              final type =
                  tags['amenity'] ??
                  tags['leisure'] ??
                  tags['tourism'] ??
                  'point';

              return Poi(
                id: e['id'].toString(),
                name: name,
                type: type,
                location: LatLng(e['lat'], e['lon']),
              );
            })
            .where((p) => p.name.isNotEmpty && p.name != 'Unknown')
            .toList();
      } else {
        debugPrint('Overpass API Error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching POIs: $e');
    }
    return [];
  }

  String _getGenericName(Map<String, dynamic> tags) {
    if (tags.containsKey('amenity'))
      return tags['amenity'].toString().toUpperCase();
    if (tags.containsKey('leisure')) return "Recreation Spot";
    return "Unknown Mystery"; // Filtered out later usually
  }
}

class PoiType {
  static const String chest = 'chest';
  static const String beacon = 'beacon';
  static const String amenity = 'amenity';
}

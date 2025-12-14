import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class GeocodingService {
  // Free OSM API. Requires User-Agent.
  // Rate Limit: 1 request per second.
  static const String _baseUrl = 'https://nominatim.openstreetmap.org/reverse';

  // Simple in-memory cache to reduce API calls: "lat,lng" (rounded) -> "Street Name"
  final Map<String, String> _cache = {};

  Future<String?> getStreetName(double lat, double lng) async {
    // Round to ~11 meters (4 decimal places) for caching
    final key = "${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}";

    if (_cache.containsKey(key)) {
      return _cache[key];
    }

    try {
      final url = Uri.parse(
        '$_baseUrl?format=json&lat=$lat&lon=$lng&zoom=18&addressdetails=1',
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent':
              'TerraIncognitaGame/1.0 (com.soulcloude.terra_incognita)',
          'Accept-Language': 'en', // Force English results
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final address = data['address'];

        if (address != null) {
          // Prioritize Road -> Pedestrian -> Path -> Suburb -> Generic Name
          String? street =
              address['road'] ??
              address['pedestrian'] ??
              address['path'] ??
              address['cycleway'] ??
              address['footway'] ??
              address['suburb'] ?? // Fallback to district if no road
              data['name']; // Fallback to generic name (e.g. "Eiffel Tower")

          if (street != null && street.isNotEmpty) {
            _cache[key] = street;
            return street;
          }
        }
      }
    } catch (e) {
      debugPrint("Geocoding Error: $e");
    }

    return null; // Stick with previous or "Unknown"
  }

  // Fetch Administrative Area (District/City) for Leaderboards
  Future<Map<String, String>?> getAdministrativeArea(
    double lat,
    double lng,
  ) async {
    try {
      final url = Uri.parse(
        '$_baseUrl?format=json&lat=$lat&lon=$lng&zoom=10&addressdetails=1', // Zoom 10 for city/district level
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent':
              'TerraIncognitaGame/1.0 (com.soulcloude.terra_incognita)',
          'Accept-Language': 'en',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final address = data['address'];

        if (address != null) {
          final district =
              address['city_district'] ??
              address['suburb'] ??
              address['neighbourhood'] ??
              address['county'] ?? // US/UK often use county as district equivalent
              "Unknown District";

          final city =
              address['city'] ??
              address['town'] ??
              address['village'] ??
              address['municipality'] ??
              "Unknown City";

          final state = address['state'] ?? "Unknown State";
          final country = address['country_code']?.toUpperCase() ?? "UNKNOWN";

          return {
            'district': district,
            'city': city,
            'state': state,
            'country': country,
          };
        }
      }
    } catch (e) {
      debugPrint("Geocoding Admin Error: $e");
    }
    return null;
  }
}

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui; // Alias for explicit usage
import 'package:confetti/confetti.dart'; // Added
import 'package:animate_do/animate_do.dart'; // Added
import '../services/audio_service.dart'; // Added
import '../services/auth_service.dart'; // Added for Leaderboard Sync
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:haptic_feedback/haptic_feedback.dart';
import 'package:provider/provider.dart';
import 'package:simple_ripple_animation/simple_ripple_animation.dart';
import '../services/location_service.dart';
import '../services/persistence_service.dart';
import '../services/geocoding_service.dart';
import '../services/street_service.dart';
import '../services/poi_service.dart';
import '../services/xp_service.dart';
import '../widgets/fog_layer.dart';
import 'shop_screen.dart';
import 'leaderboard_screen.dart';
import 'profile_screen.dart';
import '../services/leaderboard_service.dart';
import '../widgets/tutorial_overlay.dart';
import '../services/world_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  final MapController _blurController = MapController();
  final LocationService _locationService = LocationService();
  final PersistenceService _persistenceService = PersistenceService();
  final GeocodingService _geocodingService = GeocodingService();
  final PoiService _poiService = PoiService();
  final WorldService _worldService = WorldService();
  late final StreetService _streetService;

  // Access Global Services via Getters
  XPService get _xpService => Provider.of<XPService>(context, listen: false);
  LeaderboardService get _leaderboardService =>
      Provider.of<LeaderboardService>(context, listen: false);

  // Store cleared locations
  final List<LatLng> _clearedPositions = [];

  // Store Nearby POIs
  List<Poi> _nearbyPois = [];
  List<Poi> _userPois = []; // Beacons, persistent items
  List<Poi> _cloudPois = []; // World drops

  // Screen offsets for the fog layer
  List<Offset> _clearedScreenOffsets = [];

  StreamSubscription<Position>? _positionStream;
  LatLng _currentCenter = const LatLng(51.5, -0.09); // Default: London
  String _currentStreet = "UNKNOWN TERRITORY";
  StreetMasteryInfo? _streetInfo; // To hold progress data
  DateTime _lastGeocodeTime = DateTime.fromMillisecondsSinceEpoch(0);

  Position? _lastRecordedPosition;
  double _currentZoom = 15.0;
  bool _showToast = false; // State for Discovery Toast
  String _lastCollectedPoiName = "";

  // Level Up State
  bool _showLevelUp = false;
  int _newLevel = 1;

  // Game Feel State
  late ConfettiController _confettiController;
  final List<XPFloater> _xpFloaters = [];
  StreamSubscription<int>? _xpSubscription;
  StreamSubscription? _worldSubscription;

  // Inventory State
  final List<LatLng> _deployedFlares = []; // Stores center of flares
  List<Offset> _flareScreenOffsets = []; // For rendering

  bool _isDarkMode = false; // Default to Light Mode as requested

  // Light/Dark Theme Colors
  Color get _bgColor => _isDarkMode
      ? const Color(0xFF0B1026)
      : const Color(0xFFF0F0F0); // Off-White for Light Mode
  Color get _accentColor => _isDarkMode
      ? const Color(0xFF00F0FF)
      : const Color(0xFF0044FF); // Deep Blue for Light Mode
  Color get _textColor => _isDarkMode ? Colors.white : Colors.black87;
  String get _tileUrl => _isDarkMode
      ? 'https://cartodb-basemaps-{s}.global.ssl.fastly.net/dark_all/{z}/{x}/{y}.png'
      : 'https://cartodb-basemaps-{s}.global.ssl.fastly.net/light_all/{z}/{x}/{y}.png';

  static const double _baseRadius = 40.0;
  static const double _baseZoom = 15.0;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 5),
    );

    _streetService = StreetService(_persistenceService);
    // XP and Leaderboard services are now global (Provider)
    _initPersistence();
    _initLocation();

    // Listen for XP Events
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _xpSubscription = Provider.of<XPService>(context, listen: false)
          .xpEarnedStream
          .listen((amount) {
            _spawnXPFloater(amount);
          });
    });
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _positionStream?.cancel();
    _xpSubscription?.cancel();
    _worldSubscription?.cancel();
    _confettiController.dispose();
    super.dispose();
  }

  void _spawnXPFloater(int amount) {
    if (!mounted) return;

    // Position roughly near the player arrow (center of screen)
    // Add random jitter
    final jitterX = (math.Random().nextDouble() * 100) - 50;
    final jitterY = (math.Random().nextDouble() * 100) - 50;
    final size = MediaQuery.of(context).size;

    final floater = XPFloater(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      amount: amount,
      position: Offset((size.width / 2) + jitterX, (size.height / 2) + jitterY),
    );

    setState(() {
      _xpFloaters.add(floater);
    });

    // Remove after animation
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted) {
        setState(() {
          _xpFloaters.removeWhere((f) => f.id == floater.id);
        });
      }
    });
  }

  Future<void> _initPersistence() async {
    // Ensure service is initialized (even if main did it, safe to check box open)
    await _persistenceService.init();

    // Load User POIs
    final savedPois = await _persistenceService.getUserPois();
    if (savedPois.isNotEmpty) {
      if (mounted) setState(() => _userPois = savedPois);
    }

    // Subscribe to World Drops
    _worldSubscription = _worldService.getWorldItems().listen((items) {
      if (mounted) setState(() => _cloudPois = items);
    });

    // Check First Launch
    final seenTutorial = await _persistenceService.getBool('seen_tutorial');
    if (!seenTutorial) {
      if (mounted) {
        // Delay slightly to let map load behind
        print("FIRST LAUNCH: Showing Tutorial");
        Future.delayed(const Duration(seconds: 1), () {
          _showTutorial();
        });
      }
    }

    final saved = _persistenceService.getVisitedCells();
    if (saved.isNotEmpty) {
      if (mounted) {
        setState(() {
          _clearedPositions.addAll(saved);

          // If we have saved data, center on the last known point?
          if (saved.isNotEmpty) {
            _currentCenter = saved.last;
          }
          // Force update of fog holes now that we have data
          // (Catch error in case mapController is not yet ready, onMapReady will handle it otherwise)
          try {
            _updateFog();
          } catch (e) {
            // Map likely not ready, onMapReady will handle it.
          }
        });
      }
    }
  }

  DateTime _lastAlertTime = DateTime.fromMillisecondsSinceEpoch(0);

  void _showProximityAlert(String poiName) {
    if (DateTime.now().difference(_lastAlertTime).inSeconds < 10)
      return; // Debounce

    _lastAlertTime = DateTime.now();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Nearby: $poiName"),
        behavior: SnackBarBehavior.floating,
        width: 250,
        duration: const Duration(seconds: 4),
        backgroundColor: Colors.amber[800],
      ),
    );
    AudioService().playUiBlip();
  }

  void _showTutorial() {
    showDialog(
      context: context,
      barrierDismissible: false,
      useSafeArea: false,
      builder: (context) => TutorialOverlay(
        onFinish: () async {
          Navigator.pop(context); // Close overlay
          await _persistenceService.setBool('seen_tutorial', true);
          _spawnStarterChest();
        },
      ),
    );
  }

  void _spawnStarterChest() {
    // Spawn a chest close to the user (e.g. 50m North)
    // 0.00045 degrees is roughly 50m
    final chestPos = LatLng(
      _currentCenter.latitude + 0.00045,
      _currentCenter.longitude,
    );

    // Add to POIs manually or via service
    final chest = Poi(
      id: "starter_chest",
      location: chestPos,
      name: "Starter Supply Crate",
      type: PoiType.chest,
    );

    setState(() {
      _userPois.add(chest); // Add to User POIs so it persists
      _persistenceService.saveUserPois(_userPois);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("A Supply Crate has appeared nearby! Go find it."),
        duration: Duration(seconds: 5),
        backgroundColor: Colors.amber,
      ),
    );
  }

  Future<void> _initLocation() async {
    final hasPermission = await _locationService.requestPermission();
    if (!hasPermission) {
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text("Location Required"),
            content: const Text(
              "Terra Incognita requires GPS to uncover the fog. Please enable location access in settings.",
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Geolocator.openAppSettings();
                },
                child: const Text("Open Settings"),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _initLocation(); // Retry
                },
                child: const Text("Retry"),
              ),
            ],
          ),
        );
      }
      return;
    }

    // Get initial position
    try {
      final position = await _locationService.getCurrentPosition();
      setState(() {
        _currentCenter = LatLng(position.latitude, position.longitude);
      });

      // Sync Location for Leaderboard
      if (mounted) {
        final auth = Provider.of<AuthService>(context, listen: false);
        if (auth.currentUser != null) {
          Provider.of<LeaderboardService>(
            context,
            listen: false,
          ).updatePlayerLocation(
            auth.currentUser!.uid,
            position.latitude,
            position.longitude,
          );
        }
      }
    } catch (e) {
      debugPrint("Error getting initial location: $e");
    }

    _positionStream = _locationService.getPositionStream().listen((
      Position position,
    ) {
      if (!mounted) return;

      final latLng = LatLng(position.latitude, position.longitude);

      // Save to persistence
      _persistenceService.storeVisited(latLng).then((isNew) {
        // Update UI
        if (!_clearedPositions.contains(latLng)) {
          if (isNew) {
            Haptics.vibrate(HapticsType.light); // Vibrate on new discovery
            _xpService.addXP(10); // Reward 10 XP for NEW area
          }

          setState(() {
            _clearedPositions.add(latLng);
            _currentCenter = latLng;
            _updateFog();
          });

          if (isNew && mounted) {
            // Check level up after state update
            if (_xpService.currentXP == 0) {
              // Rough check if just leveled up wrapped
              setState(() {
                _showLevelUp = true;
                _newLevel = _xpService.currentLevel;
              });
            }
          }
        } else {
          // Just update camera if needed
          _currentCenter = latLng;
          // Also update fog because map moved
          _updateFog();
        }
      });

      _mapController.move(latLng, _mapController.camera.zoom);

      // Track Distance & FogBits
      if (_lastRecordedPosition != null) {
        final dist = Geolocator.distanceBetween(
          _lastRecordedPosition!.latitude,
          _lastRecordedPosition!.longitude,
          position.latitude,
          position.longitude,
        );

        if (dist > 2 && dist < 100) {
          // Filter jitter & teleport
          _xpService.addDistanceWalked(dist);
        }
      }

      // Proximity Alert (Notify if < 20m from uncollected POI)
      for (var poi in [..._nearbyPois, ..._userPois]) {
        if (!poi.collected && poi.type == PoiType.chest) {
          final dist = Geolocator.distanceBetween(
            position.latitude,
            position.longitude,
            poi.location.latitude,
            poi.location.longitude,
          );
          if (dist < 20) {
            // Make this stickier or one-shot? one-shot usually better
            // For now just console log or toast?
            // Toast might spam. Let's show HUD indicator in future?
            // Just show toast if we haven't shown toast recently?
            // Simpler: Just rely on visual map marker for now, user requested "small box notification".
            // Let's modify the HUD to show "NEARBY" text?
            // Let's invoke a callback to show small alert
            _showProximityAlert(poi.name);
            break; // Only start with one
          }
        }
      }

      _lastRecordedPosition = position;

      // Throttled Reverse Geocoding (Every 5 seconds)
      if (DateTime.now().difference(_lastGeocodeTime).inSeconds > 5) {
        _lastGeocodeTime = DateTime.now();
        _geocodingService.getStreetName(latLng.latitude, latLng.longitude).then(
          (street) {
            if (mounted && street != null) {
              // Update Mastery Logic
              final info = _streetService.getProgress(
                street,
                latLng.latitude,
                latLng.longitude,
              );

              setState(() {
                _currentStreet = street;
                _streetInfo = info;
              });
              // Optional: Vibrate on new street discovery?
              // Haptics.vibrate(HapticsType.selection);
            }
          },
        );
      }
    });
  }

  // Update Fog holes based on current map camera
  void _updateFog() {
    final newOffsets = <Offset>[];
    final camera = _mapController.camera;

    // Update zoom verification
    if (_currentZoom != camera.zoom) {
      _currentZoom = camera.zoom;
    }

    for (var pos in _clearedPositions) {
      final offset = camera.latLngToScreenOffset(pos);
      newOffsets.add(offset);
    }

    // Update Flare Offsets
    final flareOffsets = <Offset>[];
    for (var pos in _deployedFlares) {
      flareOffsets.add(camera.latLngToScreenOffset(pos));
    }

    setState(() {
      _clearedScreenOffsets = newOffsets;
      _flareScreenOffsets = flareOffsets;
    });
  }

  // Helper to calculate radius in pixels based on zoom
  double _getResponsiveRadius() {
    // Standard map projection: Scale doubles every zoom level
    // If we want fixed geographic size (meters), pixel size must scale.
    // radius = base * 2 ^ (current - base)
    // We clamp it to decent minimum so it doesn't vanish completely at very low zoom (optional)
    var scale = math.pow(2, _currentZoom - _baseZoom);
    return _baseRadius * scale.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      // Fix Layout Bug: Force full screen size
      body: SizedBox.expand(
        child: Stack(
          children: [
            // LAYER 1: The "Fog" (Blurred Map)
            // This is the BASE layer. It is fully blurred.
            // It sits behind everything.
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0),
                child: FlutterMap(
                  mapController: _blurController,
                  options: MapOptions(
                    initialCenter: _currentCenter,
                    initialZoom: _currentZoom,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag
                          .none, // Disable interaction for blur layer
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: _tileUrl,
                      subdomains: const ['a', 'b', 'c', 'd'],
                      userAgentPackageName: 'com.soulcloude.terra_incognita',
                    ),
                    RichAttributionWidget(
                      attributions: [
                        TextSourceAttribution(
                          'OpenStreetMap contributors',
                          onTap: () {}, // Can open URL if needed
                        ),
                      ],
                    ),
                    // POI Markers (Blurred Layer - Ghostly)
                    MarkerLayer(
                      markers: _nearbyPois.map((poi) {
                        return Marker(
                          point: poi.location,
                          width: 60,
                          height: 60,
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.cyanAccent,
                            size: 50,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),

            // LAYER 2: The "Clear Path" (Unblurred Lens)
            // This map is CLIPPED to the visited path holes.
            // It is INTERACTIVE.
            Positioned.fill(
              child: ClipPath(
                clipper: HolesClipper(
                  clearedPoints: _clearedScreenOffsets,
                  radius: _getResponsiveRadius(),
                  flares: _flareScreenOffsets, // Pass flared offsets
                ),
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _currentCenter,
                    initialZoom: 15.0,
                    minZoom: 3.0,
                    maxZoom: 18,
                    backgroundColor: Colors.transparent, // Important!
                    onMapReady: () {
                      _updateFog();
                    },
                    onPositionChanged: (camera, hasGesture) {
                      // SYNC the blur map to follow
                      _blurController.move(camera.center, camera.zoom);

                      // Also recalculate Fog holes
                      _updateFog();
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: _tileUrl,
                      userAgentPackageName: 'com.soulcloude.terra_incognita',
                    ),

                    // POI Markers (Clear Layer - Interactive)
                    MarkerLayer(
                      markers: [..._nearbyPois, ..._userPois, ..._cloudPois]
                          .map((poi) {
                            if (poi.collected)
                              return null; // Hide if collected (or change icon)
                            return Marker(
                              point: poi.location,
                              width: 50,
                              height: 50,
                              child: GestureDetector(
                                onTap: () {
                                  if (poi.type == PoiType.beacon) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          "Beacon: ${poi.name} (Fast Travel Coming Soon)",
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  // Proximity Check
                                  final distance = const Distance().as(
                                    LengthUnit.Meter,
                                    _currentCenter,
                                    poi.location,
                                  );
                                  if (distance > 30) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          "Too far! Get closer to interact (30m).",
                                        ),
                                        duration: Duration(seconds: 1),
                                        backgroundColor: Colors.redAccent,
                                      ),
                                    );
                                    return;
                                  }

                                  if (distance > 30) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          "Too far! Get closer to interact (30m).",
                                        ),
                                        duration: Duration(seconds: 1),
                                        backgroundColor: Colors.redAccent,
                                      ),
                                    );
                                    return;
                                  }

                                  // Cloud Pickup Logic
                                  if (_cloudPois.contains(poi)) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text("Attempting pickup..."),
                                      ),
                                    );
                                    _worldService.pickupItem(poi.id).then((
                                      success,
                                    ) {
                                      if (success) {
                                        AudioService().playUiBlip();
                                        _xpService.addXP(
                                          100,
                                        ); // 100 XP for cloud item
                                        setState(() {
                                          _lastCollectedPoiName =
                                              "Recovered: ${poi.name}";
                                          _showToast = true;
                                        });
                                        Future.delayed(
                                          const Duration(seconds: 3),
                                          () {
                                            if (mounted)
                                              setState(
                                                () => _showToast = false,
                                              );
                                          },
                                        );
                                      } else {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              "Too late! Someone else grabbed it.",
                                            ),
                                          ),
                                        );
                                      }
                                    });
                                    return;
                                  }

                                  // Loot Logic
                                  Haptics.vibrate(HapticsType.heavy);
                                  // Random XP 50-200
                                  // Random XP 50-200
                                  final xpReward =
                                      50 + (DateTime.now().millisecond % 151);
                                  _xpService.addXP(xpReward).then((leveledUp) {
                                    if (leveledUp && mounted) {
                                      setState(() {
                                        _showLevelUp = true;
                                        _newLevel = _xpService.currentLevel;
                                      });
                                    }
                                  });

                                  setState(() {
                                    poi.collected = true;
                                    _lastCollectedPoiName =
                                        "FOUND: ${poi.name} (+$xpReward XP)";
                                    _showToast = true;

                                    // Save if it was a user POI (e.g. starter chest)
                                    if (_userPois.contains(poi)) {
                                      _persistenceService.saveUserPois(
                                        _userPois,
                                      );
                                    }
                                  });
                                  // Hide toast after 3s
                                  Future.delayed(
                                    const Duration(seconds: 3),
                                    () {
                                      if (mounted)
                                        setState(() => _showToast = false);
                                    },
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: _accentColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: _accentColor,
                                        blurRadius: 10,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.inventory_2,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                              ),
                            );
                          })
                          .whereType<Marker>()
                          .toList(),
                    ),

                    // Path & Marker visible ONLY on the clear map
                    // Path & Marker visible ONLY on the clear map
                    ListenableBuilder(
                      listenable: _xpService,
                      builder: (context, child) {
                        return MarkerLayer(
                          markers: [
                            Marker(
                              point: _currentCenter,
                              width: 60,
                              height: 60,
                              child: RippleAnimation(
                                color: _getPlayerColor(),
                                delay: const Duration(milliseconds: 0),
                                repeat: true,
                                minRadius: 15,
                                ripplesCount: 2,
                                duration: const Duration(milliseconds: 2000),
                                child: Center(
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _getPlayerColor(),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _getPlayerColor().withOpacity(
                                            0.8,
                                          ),
                                          blurRadius: 10,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      Icons.navigation,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            // LAYER 3: HUD and Controls (Unchanged)
            // Top Bar
            Positioned(
              top: 50,
              left: 20,
              right: 20,
              child: ListenableBuilder(
                listenable: _xpService,
                builder: (context, child) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _isDarkMode
                              ? Colors.black.withOpacity(0.7)
                              : Colors.white.withOpacity(0.85),
                          border: Border(
                            bottom: BorderSide(
                              color: _accentColor.withOpacity(0.3),
                              width: 1.0,
                            ),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _currentStreet.toUpperCase(),
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.robotoMono(
                                          color: _accentColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (_streetInfo != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          "LVL ${_streetInfo!.level} • ${_streetInfo!.totalDistanceMeters}m EXPLORED",
                                          style: GoogleFonts.robotoMono(
                                            color: _textColor.withOpacity(0.6),
                                            fontSize: 9,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        // Mastery Progress Bar
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            2,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: _streetInfo!
                                                .progressToNextLevel,
                                            backgroundColor: _accentColor
                                                .withOpacity(0.1),
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  _accentColor,
                                                ),
                                            minHeight: 3,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                const ProfileScreen(),
                                          ),
                                        );
                                      },
                                      child: CircleAvatar(
                                        radius: 14,
                                        backgroundColor: _accentColor,
                                        child: const Icon(
                                          Icons.person,
                                          size: 18,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          "LVL ${_xpService.currentLevel}",
                                          style: GoogleFonts.robotoMono(
                                            color: _textColor,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          "${_xpService.currentXP} XP",
                                          style: GoogleFonts.robotoMono(
                                            color: _textColor.withOpacity(0.5),
                                            fontSize: 8,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            // XP Bar (Player Level)
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: (_xpService.xpToNextLevel > 0)
                                    ? (_xpService.currentXP /
                                              _xpService.xpToNextLevel)
                                          .clamp(0.0, 1.0)
                                    : 0.0,
                                backgroundColor: _textColor.withOpacity(0.1),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  _isDarkMode
                                      ? Colors.purpleAccent
                                      : Colors.orangeAccent,
                                ),
                                minHeight: 2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Discovery Toast
            AnimatedPositioned(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              top: _showToast ? 110 : -100, // Slide in from top
              left: 20,
              right: 20,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _isDarkMode
                            ? Colors.black.withOpacity(0.8)
                            : Colors.white.withOpacity(0.9),
                        border: Border.all(color: Colors.greenAccent, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.greenAccent.withOpacity(0.2),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.auto_awesome,
                            color: Colors.greenAccent,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _lastCollectedPoiName.toUpperCase(),
                            style: GoogleFonts.robotoMono(
                              color: Colors.greenAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Shop Button
            Positioned(
              top: 120,
              left: 20,
              child: FloatingActionButton(
                heroTag: "shop_btn",
                backgroundColor: _isDarkMode
                    ? Colors.amberAccent.withOpacity(0.8)
                    : Colors.amber.shade700,
                mini: true,
                onPressed: () {
                  AudioService().playUiBlip(); // Added Audio
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ShopScreen(xpService: _xpService),
                    ),
                  );
                },
                child: const Icon(
                  Icons.shopping_bag,
                  size: 20,
                  color: Colors.black,
                ),
              ),
            ),

            // Leaderboard Button
            Positioned(
              top: 180,
              left: 20,
              child: FloatingActionButton(
                heroTag: "rank_btn",
                backgroundColor: _isDarkMode
                    ? Colors.indigoAccent.withOpacity(0.8)
                    : Colors.indigo.shade700,
                mini: true,
                onPressed: () {
                  AudioService().playUiBlip(); // Added Audio
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => LeaderboardScreen(
                        leaderboardService: _leaderboardService,
                        xpService: _xpService,
                      ),
                    ),
                  );
                },
                child: const Icon(
                  Icons.emoji_events,
                  size: 20,
                  color: Colors.white,
                ),
              ),
            ),

            // Redundant "Bag" button removed

            // Profile button moved to HUD

            // LAYER 3: HUD and Controls (Unchanged)
            // Radar / Scan Button (Shifted up to avoid FAB)
            Positioned(
              bottom: 100,
              right: 20,
              child: GestureDetector(
                onTap: () async {
                  Haptics.vibrate(HapticsType.medium);
                  AudioService().playRadarPing(); // Added Audio
                  // Trigger Scan
                  final pois = await _poiService.scanForPois(
                    _currentCenter.latitude,
                    _currentCenter.longitude,
                  );

                  if (mounted) {
                    setState(() {
                      _nearbyPois = pois;
                      if (pois.isNotEmpty) {
                        // Show subtle feedback
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              "Radar found ${pois.length} signals!",
                            ),
                            backgroundColor: _accentColor.withOpacity(0.8),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    });
                  }
                },
                child: RippleAnimation(
                  color: _accentColor,
                  delay: const Duration(milliseconds: 3000),
                  repeat: true,
                  minRadius: 30,
                  ripplesCount: 3,
                  duration: const Duration(milliseconds: 1800),
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isDarkMode
                          ? Colors.black.withOpacity(0.8)
                          : Colors.white,
                      border: Border.all(color: _accentColor, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: _accentColor.withOpacity(0.5),
                          blurRadius: 15,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Icon(Icons.radar, color: _accentColor, size: 30),
                  ),
                ),
              ),
            ),

            // LAYER 6: Level Up Overlay
            if (_showLevelUp)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _showLevelUp = false;
                    });
                  },
                  child: Container(
                    color: Colors.black.withOpacity(0.9),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.bolt,
                          color: Colors.yellowAccent,
                          size: 80,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          "LEVEL UP!",
                          style: GoogleFonts.blackOpsOne(
                            fontSize: 40,
                            color: Colors.white,
                            letterSpacing: 2,
                            shadows: [
                              const BoxShadow(
                                color: Colors.yellow,
                                blurRadius: 20,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          "LEVEL $_newLevel REACHED",
                          style: GoogleFonts.robotoMono(
                            fontSize: 18,
                            color: Colors.yellowAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 40),
                        // Reward Box
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: Colors.yellowAccent.withOpacity(0.5),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                "RADAR UPGRADED",
                                style: GoogleFonts.robotoMono(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                "${_xpService.radarRadius - 100}m  ➜  ${_xpService.radarRadius}m",
                                style: GoogleFonts.robotoMono(
                                  color: Colors.cyanAccent,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                "SCAN RADIUS",
                                style: GoogleFonts.robotoMono(
                                  color: Colors.cyanAccent.withOpacity(0.7),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 60),
                        Text(
                          "TAP TO CONTINUE",
                          style: GoogleFonts.robotoMono(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // LAYER 4: Game Feel (Visuals)
            // Confetti (Top Center)
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                colors: const [
                  Colors.green,
                  Colors.blue,
                  Colors.pink,
                  Colors.orange,
                  Colors.purple,
                  Colors.amber,
                ],
              ),
            ),

            // Floating XP Text
            ..._xpFloaters.map(
              (f) => Positioned(
                left: f.position.dx,
                top: f.position.dy,
                child: FadeInUp(
                  // Uses animate_do
                  duration: const Duration(milliseconds: 800),
                  child: Text(
                    "+${f.amount} XP",
                    style: GoogleFonts.robotoMono(
                      color: Colors.amberAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                      shadows: [
                        const Shadow(
                          color: Colors.black,
                          blurRadius: 2,
                          offset: Offset(1, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: "main_fab",
        onPressed: _showInventoryModal,
        backgroundColor: _accentColor,
        child: const Icon(Icons.backpack, color: Colors.white),
      ),
    );
  }

  void _showInventoryModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: _bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(top: BorderSide(color: _accentColor, width: 2)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "INVENTORY",
              style: GoogleFonts.blackOpsOne(fontSize: 24, color: _textColor),
            ),
            const SizedBox(height: 20),
            Consumer<XPService>(
              builder: (context, xp, child) {
                final items = xp.inventory;
                if (items.isEmpty) return const Text("Your bag is empty.");

                return SizedBox(
                  height: 200,
                  child: ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final key = items.keys.elementAt(index);
                      final count = items[key];
                      return ListTile(
                        leading: Icon(Icons.work, color: _getPlayerColor()),
                        title: Text(
                          key.toUpperCase(),
                          style: GoogleFonts.robotoMono(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              "x$count",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 10),
                            // USE BUTTON
                            IconButton(
                              icon: const Icon(
                                Icons.play_circle_fill,
                                color: Colors.green,
                              ),
                              onPressed: () {
                                if (key == 'flare') {
                                  _fireFlare();
                                } else if (key == 'beacon') {
                                  _dropBeacon();
                                }
                                Navigator.pop(context); // Close for now
                              },
                            ),
                            // DROP BUTTON
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_downward,
                                color: Colors.red,
                              ),
                              onPressed: () {
                                // Drop Logic
                                xp.consumeItem(key);

                                // Push to Cloud
                                final item = Poi(
                                  id: DateTime.now().millisecondsSinceEpoch
                                      .toString(), // Temp ID, will be replaced by Firestore ID
                                  name: key == 'flare'
                                      ? "Dropped Flare"
                                      : "Supply Crate",
                                  type: key == 'flare'
                                      ? PoiType.amenity
                                      : PoiType.chest, // Map items to types
                                  location: _currentCenter,
                                  collected: false,
                                );
                                _worldService.dropItem(item);

                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      "Item dropped into the world!",
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Color _getPlayerColor() {
    switch (_xpService.playerColor) {
      case "RED":
        return Colors.redAccent;
      case "GOLD":
        return Colors.amber;
      case "MATRIX":
        return Colors.greenAccent;
      default:
        return Colors.cyanAccent;
    }
  }

  void _fireFlare() {
    setState(() {
      _deployedFlares.add(_currentCenter);
      _updateFog();
    });

    // Remove after 60 seconds
    Future.delayed(const Duration(seconds: 60), () {
      if (mounted) {
        setState(() {
          _deployedFlares.removeWhere((p) => p == _currentCenter);
          _updateFog();
        });
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Flare deployed! Fog cleared for 60s.")),
    );
  }

  void _dropBeacon() {
    // Create a persistent beacon
    final beacon = Poi(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: "Beacon ${DateTime.now().minute}",
      type: PoiType.beacon,
      location: _currentCenter,
      collected: false,
    );

    setState(() {
      _userPois.add(beacon);
      _persistenceService.saveUserPois(_userPois);
    });

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Beacon placed!")));
  }
}

class XPFloater {
  final String id;
  final int amount;
  final Offset position;

  XPFloater({required this.id, required this.amount, required this.position});
}

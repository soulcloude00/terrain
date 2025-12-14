import 'package:flutter/material.dart';

// Clipper to cut out the "Holes" (Visited Areas) for the Clear Map Layer
// Uses PathFillType.nonZero (Winding) to correctly UNION overlapping circles without artifacts.
class HolesClipper extends CustomClipper<Path> {
  final List<Offset> clearedPoints;
  final double radius;
  final List<Offset> flares; // New

  HolesClipper({
    required this.clearedPoints,
    required this.radius,
    this.flares = const [], // New
  });

  @override
  Path getClip(Size size) {
    final path = Path();
    path.fillType = PathFillType.nonZero;

    // Standard Clear Points
    if (clearedPoints.isNotEmpty) {
      // Add first
      path.addOval(Rect.fromCircle(center: clearedPoints[0], radius: radius));

      // Interpolate and add rest
      for (int i = 0; i < clearedPoints.length - 1; i++) {
        final p1 = clearedPoints[i];
        final p2 = clearedPoints[i + 1];
        final dist = (p1 - p2).distance;

        if (dist < radius / 5) continue;

        final steps = (dist / (radius / 3)).ceil();
        for (int j = 1; j <= steps; j++) {
          final t = j / steps;
          final interp = Offset.lerp(p1, p2, t)!;
          path.addOval(Rect.fromCircle(center: interp, radius: radius));
        }
      }
    }

    // Flares (Large Radius)
    for (final flare in flares) {
      // 500m roughly equals X pixels depending on zoom.
      // Assuming zoom 15, ~2 meters per pixel? NO.
      // At zoom 15, 1 pixel is approx 4.7 meters (at equator).
      // So 500m is roughly 100 pixels.
      // Let's use a fixed visual radius for "Game Feel" rather than precise geography for now.
      // 150.0 is a good "Large Blast".
      path.addOval(Rect.fromCircle(center: flare, radius: 150.0));
    }

    return path;
  }

  @override
  bool shouldReclip(HolesClipper oldClipper) {
    return oldClipper.clearedPoints != clearedPoints ||
        oldClipper.radius != radius ||
        oldClipper.flares != flares;
  }
}

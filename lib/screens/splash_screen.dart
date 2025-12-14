import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:async';
import 'dart:math';

import 'package:terra_incognita/auth_wrapper.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    // Navigate to AuthWrapper after 3.5 seconds
    Timer(const Duration(milliseconds: 3500), () {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 1000),
          pageBuilder: (_, __, ___) => AuthWrapper(),
          transitionsBuilder: (_, animation, __, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        alignment: Alignment.center,
        children: [
          // Background Gradient
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF0F2027),
                  Color(0xFF203A43),
                  Color(0xFF2C5364),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),

          // Radar Pulse Animation
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return CustomPaint(
                painter: RadarPainter(_controller.value),
                size: Size(
                  MediaQuery.of(context).size.width,
                  MediaQuery.of(context).size.height,
                ),
              );
            },
          ),

          // Center Content
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icon
              TweenAnimationBuilder(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(seconds: 1),
                curve: Curves.elasticOut,
                builder: (context, double val, child) {
                  return Transform.scale(
                    scale: val,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.cyanAccent.withOpacity(0.1),
                        border: Border.all(color: Colors.cyanAccent, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.cyanAccent.withOpacity(0.5),
                            blurRadius: 20 * val,
                            spreadRadius: 5 * val,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.public,
                        size: 80,
                        color: Colors.cyanAccent,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 40),

              // Text Title
              TweenAnimationBuilder(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1500),
                curve: Curves.easeOutExpo,
                builder: (context, double val, child) {
                  return Opacity(
                    opacity: val,
                    child: Transform.translate(
                      offset: Offset(0, 50 * (1 - val)),
                      child: child,
                    ),
                  );
                },
                child: Column(
                  children: [
                    Text(
                      "TERRA",
                      style: GoogleFonts.blackOpsOne(
                        fontSize: 42,
                        color: Colors.white,
                        letterSpacing: 8,
                        shadows: [
                          Shadow(
                            color: Colors.blueAccent,
                            blurRadius: 10,
                            offset: Offset(0, 0),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      "INCOGNITA",
                      style: GoogleFonts.blackOpsOne(
                        fontSize: 42,
                        color: Colors.white, // Hollow effect?
                        letterSpacing: 4,
                        shadows: [
                          Shadow(
                            color: Colors.cyanAccent,
                            blurRadius: 10,
                            offset: Offset(0, 0),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              // Loading Text
              const SizedBox(height: 50),
              TweenAnimationBuilder(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 2000),
                builder: (context, double val, child) {
                  return Opacity(
                    opacity: (sin(val * pi * 4).abs()), // Blinking
                    child: Text(
                      "INITIALIZING WORLD...",
                      style: GoogleFonts.robotoMono(
                        color: Colors.cyanAccent.withOpacity(0.7),
                        fontSize: 14,
                        letterSpacing: 2,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class RadarPainter extends CustomPainter {
  final double progress;
  RadarPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = hypot(size.width, size.height) / 2;
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.cyanAccent.withOpacity(0.0)
      ..strokeWidth = 1.5;

    // Draw 3 waves
    for (int i = 0; i < 3; i++) {
      double waveProgress = (progress + i / 3.0) % 1.0;
      double radius = maxRadius * waveProgress;
      double opacity = 1.0 - waveProgress;

      paint.color = Colors.cyanAccent.withOpacity(opacity * 0.3);
      paint.strokeWidth = 20 * (1 - waveProgress); // Thicker at center

      canvas.drawCircle(center, radius, paint);
    }

    // Grid lines
    paint.color = Colors.white.withOpacity(0.03);
    paint.strokeWidth = 1;
    double gridSize = 40;

    // Draw cool background grid moving slightly? (Too complex for simple code, keeping static)
    for (double x = 0; x < size.width; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  double hypot(double x, double y) => sqrt(x * x + y * y);

  @override
  bool shouldRepaint(covariant RadarPainter oldDelegate) => true;
}

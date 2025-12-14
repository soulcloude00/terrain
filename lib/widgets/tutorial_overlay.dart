import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TutorialOverlay extends StatefulWidget {
  final VoidCallback onFinish;

  const TutorialOverlay({super.key, required this.onFinish});

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay> {
  int _currentStep = 0;

  final List<Map<String, String>> _steps = [
    {
      "title": "WELCOME TO THE FOG",
      "body":
          "The world is shrouded in mystery. You are an explorer in a land of the unknown.\n\nYour goal: Clear the fog by walking.",
    },
    {
      "title": "FIND THE SIGNALS",
      "body":
          "Your Radar detects hidden caches nearby.\n\nWalk to them to discover loot, XP, and items.",
    },
    {
      "title": "SURVIVE & THRIVE",
      "body":
          "Earn bits to buy Flares and clear massive areas.\n\nWatch out: The fog is dense, but you are the light.",
    },
  ];

  void _nextStep() {
    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
      });
    } else {
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_currentStep];

    return Container(
      color: Colors.black.withOpacity(0.85), // Dark overlay
      width: double.infinity,
      height: double.infinity,
      child: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            // Graphic Placeholder (Icon)
            Icon(
              _getIconForStep(_currentStep),
              size: 80,
              color: Colors.cyanAccent,
            ),
            const SizedBox(height: 40),

            // Title
            Text(
              step["title"]!,
              style: GoogleFonts.blackOpsOne(
                color: Colors.white,
                fontSize: 28,
                letterSpacing: 2.0,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),

            // Body
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                step["body"]!,
                style: GoogleFonts.robotoMono(
                  color: Colors.white70,
                  fontSize: 16,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ),

            const Spacer(),

            // Step Indicator
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_steps.length, (index) {
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _currentStep == index
                        ? Colors.cyanAccent
                        : Colors.white24,
                  ),
                );
              }),
            ),

            const SizedBox(height: 40),

            // Button
            SizedBox(
              width: 200,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.cyanAccent,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                onPressed: _nextStep,
                child: Text(
                  _currentStep == _steps.length - 1 ? "ENTER WORLD" : "NEXT",
                  style: GoogleFonts.blackOpsOne(fontSize: 18),
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  IconData _getIconForStep(int step) {
    switch (step) {
      case 0:
        return Icons.cloud;
      case 1:
        return Icons.radar;
      case 2:
        return Icons.wb_sunny;
      default:
        return Icons.help;
    }
  }
}

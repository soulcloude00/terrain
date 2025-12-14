import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/xp_service.dart';
import 'package:share_plus/share_plus.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final xpService = Provider.of<XPService>(
      context,
    ); // Listen to XP/Bits changes

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : Colors.black87;
    final bgColor = isDarkMode ? const Color(0xFF0B1026) : Colors.grey[100];

    // Helper for Player Color
    Color getPlayerColor() {
      switch (xpService.playerColor) {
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

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          "EXPLORER PROFILE",
          style: GoogleFonts.blackOpsOne(letterSpacing: 2, color: textColor),
        ),
        centerTitle: true,
        iconTheme: IconThemeData(color: textColor),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => authService.signOut(),
            tooltip: "Logout",
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Avatar
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: getPlayerColor().withOpacity(0.2),
                border: Border.all(color: getPlayerColor(), width: 3),
                boxShadow: [
                  BoxShadow(
                    color: getPlayerColor().withOpacity(0.4),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: Icon(
                Icons.account_circle,
                size: 80,
                color: getPlayerColor(),
              ),
            ),
            const SizedBox(height: 20),

            // User Info
            Text(
              authService.currentUser?.email ?? "Unknown Explorer",
              style: GoogleFonts.robotoMono(
                fontSize: 16,
                color: textColor.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 30),

            // Stats Grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.5,
              children: [
                _buildStatCard(
                  "LEVEL",
                  "${xpService.currentLevel}",
                  Icons.bolt,
                  Colors.yellow,
                  isDarkMode,
                ),
                _buildStatCard(
                  "XP",
                  "${xpService.currentXP}",
                  Icons.auto_awesome,
                  Colors.purpleAccent,
                  isDarkMode,
                ),
                _buildStatCard(
                  "FOG BITS",
                  "${xpService.fogBits}",
                  Icons.diamond,
                  Colors.blueAccent,
                  isDarkMode,
                ),
                _buildStatCard(
                  "DISTANCE",
                  "${(xpService.totalDistanceMeters / 1000).toStringAsFixed(2)} km",
                  Icons.directions_walk,
                  Colors.greenAccent,
                  isDarkMode,
                ),
              ],
            ),

            const SizedBox(height: 30),
            // Share Button
            ElevatedButton.icon(
              onPressed: () {
                Share.share(
                  "I am Level ${xpService.currentLevel} in Terra Incognita! I've cleared ${xpService.currentXP} XP of fog. Can you beat me? #TerraIncognita",
                );
              },
              icon: const Icon(Icons.share, color: Colors.white),
              label: Text(
                "SHARE STATS",
                style: GoogleFonts.blackOpsOne(color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent,
                padding: const EdgeInsets.symmetric(
                  horizontal: 30,
                  vertical: 15,
                ),
              ),
            ),

            const SizedBox(height: 40),
            // Privacy Footer
            Text(
              "Privacy: Location data is used only for gameplay mechanics and is stored locally or securely in the cloud. We do not sell your data.",
              textAlign: TextAlign.center,
              style: GoogleFonts.roboto(
                fontSize: 10,
                color: textColor.withOpacity(0.4),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              "© OpenStreetMap contributors",
              style: GoogleFonts.roboto(
                fontSize: 10,
                color: textColor.withOpacity(0.4),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
    bool isDark,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.blackOpsOne(
              fontSize: 24,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          Text(
            label,
            style: GoogleFonts.robotoMono(
              fontSize: 12,
              color: isDark ? Colors.white54 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}

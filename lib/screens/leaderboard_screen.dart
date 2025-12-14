import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/leaderboard_service.dart';
import '../services/xp_service.dart';

class LeaderboardScreen extends StatefulWidget {
  final LeaderboardService leaderboardService;
  final XPService xpService;

  const LeaderboardScreen({
    super.key,
    required this.leaderboardService,
    required this.xpService,
  });

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // Refresh Global on open
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.leaderboardService.fetchGlobalLeaderboard();
      // TODO: Fetch Local based on user's stored district.
      // For now we fetch a sample or wait for location sync.
      widget.leaderboardService.fetchLocalLeaderboard("Bellandur");
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDarkMode ? const Color(0xFF0B1026) : Colors.grey[100];
    final textColor = isDarkMode ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          "LEADERBOARDS",
          style: GoogleFonts.blackOpsOne(letterSpacing: 2, color: textColor),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.amber,
          labelColor: Colors.amber,
          unselectedLabelColor: textColor.withOpacity(0.5),
          tabs: const [
            Tab(text: "LOCAL DISTRICT"),
            Tab(text: "GLOBAL ELITE"),
          ],
        ),
        iconTheme: IconThemeData(color: textColor),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLeaderboardList(isLocal: true, textColor: textColor),
          _buildLeaderboardList(isLocal: false, textColor: textColor),
        ],
      ),
    );
  }

  Widget _buildLeaderboardList({
    required bool isLocal,
    required Color textColor,
  }) {
    return ListenableBuilder(
      listenable: widget.leaderboardService,
      builder: (context, child) {
        if (widget.leaderboardService.isLoading) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.amber),
          );
        }

        final rankings = isLocal
            ? widget.leaderboardService.localRankings
            : widget.leaderboardService.globalRankings;

        if (rankings.isEmpty) {
          return Center(
            child: Text(
              isLocal
                  ? "No players in your district yet!"
                  : "No rankings available.",
              style: GoogleFonts.robotoMono(color: textColor.withOpacity(0.5)),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: rankings.length,
          itemBuilder: (context, index) {
            final entry = rankings[index];
            final rank = index + 1;
            final isTop3 = rank <= 3;
            final league = widget.leaderboardService.getLeagueBadge(
              rank,
              rankings.length,
            );

            Color rankColor;
            if (league == "LEGEND")
              rankColor = Colors.amber; // Gold
            else if (league == "PLATINUM")
              rankColor = Colors.cyanAccent;
            else if (league == "GOLD")
              rankColor = Colors.yellowAccent;
            else if (league == "SILVER")
              rankColor = Colors.grey;
            else
              rankColor = Colors.brown[300]!;

            return Container(
              height: 80, // Asphalt Style Tall Row
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white.withOpacity(0.05)
                    : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isTop3 ? rankColor : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  // Rank & Badge
                  Container(
                    width: 70,
                    decoration: BoxDecoration(
                      color: rankColor.withOpacity(0.2),
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(12),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "#$rank",
                          style: GoogleFonts.blackOpsOne(
                            fontSize: 20,
                            color: rankColor,
                          ),
                        ),
                        Text(
                          league,
                          style: GoogleFonts.robotoMono(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: rankColor.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 15),

                  // Avatar Circle
                  CircleAvatar(
                    backgroundColor: Colors.grey[800],
                    child: Text(
                      entry.name[0].toUpperCase(),
                      style: GoogleFonts.blackOpsOne(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 15),

                  // Name & Level
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          entry.name,
                          style: GoogleFonts.roboto(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: textColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          "LEVEL ${entry.level}",
                          style: GoogleFonts.robotoMono(
                            fontSize: 12,
                            color: textColor.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // XP Score
                  Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Text(
                      "${entry.xp}",
                      style: GoogleFonts.blackOpsOne(
                        fontSize: 22,
                        color: Colors.amberAccent,
                        shadows: [
                          BoxShadow(
                            color: Colors.amber.withOpacity(0.5),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

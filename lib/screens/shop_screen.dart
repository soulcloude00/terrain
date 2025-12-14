import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/xp_service.dart';

class ShopScreen extends StatefulWidget {
  final XPService xpService;

  const ShopScreen({super.key, required this.xpService});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  // Mock Items
  final List<Map<String, dynamic>> _items = [
    {
      "id": "flare",
      "name": "FOG FLARE",
      "desc": "Reveal 500m radius instantly for 1 hour.",
      "cost": 50,
      "icon": Icons.wb_sunny,
      "color": Colors.orangeAccent,
      "type": "consumable",
    },
    {
      "id": "beacon",
      "name": "TELEPORT BEACON",
      "desc": "Set a fast-travel point (View Only).",
      "cost": 500,
      "icon": Icons.radar,
      "color": Colors.purpleAccent,
      "type": "permanent",
    },
    {
      "id": "color_red",
      "name": "NEON RED",
      "desc": "Change player arrow color.",
      "cost": 200,
      "icon": Icons.palette,
      "color": Colors.redAccent,
      "type": "cosmetic",
      "value": "RED",
    },
    {
      "id": "color_gold",
      "name": "ROYAL GOLD",
      "desc": "Change player arrow color.",
      "cost": 200,
      "icon": Icons.palette,
      "color": Colors.amberAccent,
      "type": "cosmetic",
      "value": "GOLD",
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent, // For modal feel
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.9),
              const Color(0xFF1a1a2e).withOpacity(0.95),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "BLACK MARKET",
                      style: GoogleFonts.blackOpsOne(
                        color: Colors.white,
                        fontSize: 24,
                        letterSpacing: 1.5,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // Currency
              ListenableBuilder(
                listenable: widget.xpService,
                builder: (context, child) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: Colors.cyanAccent.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.diamond, color: Colors.cyanAccent),
                        const SizedBox(width: 10),
                        Text(
                          "${widget.xpService.fogBits} FOGBITS",
                          style: GoogleFonts.robotoMono(
                            color: Colors.cyanAccent,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 20),

              // Grid
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(20),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.8,
                    crossAxisSpacing: 15,
                    mainAxisSpacing: 15,
                  ),
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return _buildShopCard(item);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShopCard(Map<String, dynamic> item) {
    bool canAfford = widget.xpService.fogBits >= item['cost'];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: canAfford
              ? item['color'].withOpacity(0.5)
              : Colors.grey.withOpacity(0.2),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(item['icon'], color: item['color'], size: 40),
          const SizedBox(height: 10),
          Text(
            item['name'],
            style: GoogleFonts.robotoMono(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Text(
              item['desc'],
              style: GoogleFonts.roboto(color: Colors.white54, fontSize: 10),
              textAlign: TextAlign.center,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () {
              if (canAfford) {
                _purchaseItem(item);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Not enough FogBits!"),
                    duration: Duration(seconds: 1),
                  ),
                );
              }
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: canAfford
                    ? item['color'].withOpacity(0.2)
                    : Colors.grey.withOpacity(0.1),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(15),
                ),
              ),
              child: Center(
                child: Text(
                  "${item['cost']} BITS",
                  style: GoogleFonts.robotoMono(
                    color: canAfford ? item['color'] : Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _purchaseItem(Map<String, dynamic> item) {
    // Check if cosmetic (one-time unlock or immediate effect)
    if (item['type'] == 'cosmetic') {
      widget.xpService.spendBits(item['cost']).then((success) {
        if (success) {
          widget.xpService.setPlayerColor(item['value']);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text("Equipped ${item['name']}!")));
          setState(() {});
        }
      });
    } else {
      // Consumable / Item
      widget.xpService.buyItem(item['id'], item['cost']).then((success) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Bought ${item['name']}! (In Inventory)")),
          );
          setState(() {});
        }
      });
    }
  }
}

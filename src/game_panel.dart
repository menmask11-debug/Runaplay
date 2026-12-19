import 'package:flutter/material.dart';

/// گیم آئیکن پر کلک کرنے پر یہ فنکشن بلائیں:
///   showGamePanel(context);
void showGamePanel(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const GamePanel(),
  );
}

const List<String> _gameNames = [
  'Pyramid Slots', 'Bounty Racing', 'Bounty Football', 'Greedy Pro',
  'Greedy Lion', 'Fruit 77', 'Mahjong Slots', 'Cleopatra',
  'Slots 777', 'Greedy', 'Crash', 'Greedy Fruit',
  'Lava Link', 'Lucky Chest', 'Lava Slot', 'Crash Rocket',
  'Treasure Chest', 'Lucky 77', 'Teen Patti', 'Car Racing',
  'Lucky 77 Pro', 'Greedy Star', 'Roulette', 'Magic Slot',
  'Teen Patti Pro', 'Greedy Plus', 'Greedy Elephant', 'Teen Patti Classic',
  'Bounty Racing 2', 'Greedy Forest', 'Space Fruit', 'Fruit 777',
  'Dragon Tiger', 'Fruit Party', 'Mole Star', 'Plinko',
  'Baccarat', 'Roulette Pro', 'Space Fruit 2', 'Crazy Fruit',
  'Dragon & Tiger', 'Fruit Slot', 'Plinko Pro', 'Yummy',
  'Fruit Loops', 'Dragon vs Tiger', 'Lion King', 'Greedy Star 2',
  'Star Roulette', 'Slot 777', 'Slot Tiger', 'Greedy Baby',
  'Greedy Park', 'Chilli Slot', 'Fruit and Vegetable', 'Super Ace',
  'Greedy Lion 2', 'Forest Party', 'Speed Racing', 'Ocean Slot',
  'Greedy Cat', 'Dragon Legend', 'Monkey King', 'Lucky Gem',
];

class GamePanel extends StatelessWidget {
  const GamePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.6;
    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: Color(0xFF1F1927),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          const Text(
            'Game',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: _gameNames.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 1.0,
              ),
              itemBuilder: (context, index) {
                final n = (index + 1).toString().padLeft(2, '0');
                return GestureDetector(
                  onTap: () => _showMaintenance(context),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'game_$n.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: Colors.deepPurple,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(6),
                        child: Text(
                          _gameNames[index],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showMaintenance(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF2A2236),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.construction_rounded,
                color: Colors.amber,
                size: 64,
              ),
              const SizedBox(height: 16),
              const Text(
                'Game Under Maintenance',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('OK'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

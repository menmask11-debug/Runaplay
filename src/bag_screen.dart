import 'package:flutter/material.dart';

const kBg = Color(0xFF1A0F33);
const kCard = Color(0xFF3A2370);
const kPurple = Color(0xFF8B45F5);

/// Tabs shared by Store and Bag
const decorationTabs = {
  'frame': 'Frame',
  'entry': 'Entry',
  'chat_bubble': 'Chat Bubble',
  'roomlock': 'Room Lock',
  'theme': 'Theme',
  'profile_page': 'Personal Page',
  'entry_effect': 'Entry Effect',
  'mic_wave': 'Mic Wave',
  'vip_frame': 'VIP Frame',
};

class ItemCard extends StatelessWidget {
  final String name;
  final String? image;
  final String subtitle;
  final String buttonText;
  final VoidCallback? onPressed;
  final bool highlighted;
  final String? tag;

  const ItemCard({
    super.key,
    required this.name,
    required this.image,
    required this.subtitle,
    required this.buttonText,
    required this.onPressed,
    this.highlighted = false,
    this.tag,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlighted ? Colors.amber : Colors.white12,
          width: highlighted ? 2 : 1,
        ),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                const SizedBox(height: 14),
                Expanded(
                  child: ItemImage(image: image, size: 40),
                ),
                const SizedBox(height: 6),
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (tag != null) ...[
                      const HeartCoin(),
                      const SizedBox(width: 4),
                    ],
                    Text(subtitle,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 34,
                  child: ElevatedButton(
                    onPressed: onPressed,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPurple,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.white12,
                      padding: EdgeInsets.zero,
                    ),
                    child: Text(buttonText),
                  ),
                ),
              ],
            ),
          ),
          if (tag != null)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: const BoxDecoration(
                  color: kPurple,
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(13),
                    bottomLeft: Radius.circular(12),
                  ),
                ),
                child: Text(tag!,
                    style:
                        const TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ),
        ],
      ),
    );
  }
}

class ItemImage extends StatelessWidget {
  final String? image;
  final double size;
  const ItemImage({super.key, required this.image, required this.size});

  @override
  Widget build(BuildContext context) {
    final fallback =
        Icon(Icons.image_not_supported, color: Colors.white38, size: size);
    if (image == null || image!.isEmpty) return fallback;
    return Image.network(image!,
        fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback);
  }
}

class HeartCoin extends StatelessWidget {
  const HeartCoin({super.key});

  @override
  Widget build(BuildContext context) {
    return const CircleAvatar(
      radius: 8,
      backgroundColor: Colors.amber,
      child: Icon(Icons.favorite, color: Colors.deepOrange, size: 10),
    );
  }
}

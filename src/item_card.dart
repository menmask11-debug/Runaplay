import 'package:flutter/material.dart';

class ItemCard extends StatelessWidget {
  final String name;
  final String? image;
  final String subtitle;
  final String buttonText;
  final VoidCallback? onPressed;
  final bool highlighted;

  const ItemCard({
    super.key,
    required this.name,
    required this.image,
    required this.subtitle,
    required this.buttonText,
    required this.onPressed,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlighted ? Colors.amber : Colors.white12,
          width: highlighted ? 2 : 1,
        ),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Expanded(
            child: (image == null || image!.isEmpty)
                ? const Icon(Icons.image_not_supported,
                    color: Colors.white38, size: 40)
                : Image.network(
                    image!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                        Icons.broken_image, color: Colors.white38, size: 40),
                  ),
          ),
          const SizedBox(height: 6),
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(subtitle,
              style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 34,
            child: ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
                disabledBackgroundColor: Colors.white12,
                padding: EdgeInsets.zero,
              ),
              child: Text(buttonText),
            ),
          ),
        ],
      ),
    );
  }
}

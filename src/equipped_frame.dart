import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// users/{uid} کے ڈیٹا سے بیگ میں لگایا ہوا فریم (equipped.frame.image) نکالتا ہے۔
String? frameUrlFrom(Map<String, dynamic>? d) => equippedImage(d, 'frame');

/// equipped.<type>.image، مدت ختم ہو تو null
String? equippedImage(Map<String, dynamic>? d, String type) {
  final e = d?['equipped'];
  if (e is! Map || e[type] is! Map) return null;
  final item = e[type] as Map;
  final until = item['expiresAt'];
  if (until is Timestamp && until.toDate().isBefore(DateTime.now())) return null;
  final img = item['image'];
  return img is String && img.trim().isNotEmpty ? img.trim() : null;
}

/// اوتار کے اوپر فریم کی تصویر لگاتا ہے۔ فریم نہ ہو تو صرف اوتار دکھاتا ہے۔
class EquippedFrame extends StatelessWidget {
  final double size;
  final String? frameUrl;
  final Widget child;
  const EquippedFrame({
    super.key,
    required this.size,
    this.frameUrl,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if ((frameUrl ?? '').isEmpty) return child;
    final outer = size * 1.45;
    return SizedBox(
      width: outer,
      height: outer,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          SizedBox(width: size, height: size, child: ClipOval(child: child)),
          IgnorePointer(
            // SVIP1 فریم کے پر بڑے ہیں، اس لیے تصویر تھوڑی بڑی دکھائیں
            child: Transform.translate(
              // VIP9 فریم کا سوراخ تصویر کے بیچ سے تھوڑا اوپر ہے
              offset: Offset(
                  0, frameUrl!.contains('frame_vip9.') ? size * 0.13 : 0),
              child: Transform.scale(
                scale: frameUrl!.contains('frame_svip1.')
                    ? 1.5
                    : (frameUrl!.contains('frame_vip9.') ? 1.25 : 1.0),
                child: Image.network(
                  frameUrl!,
                  width: outer,
                  height: outer,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

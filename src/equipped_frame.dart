import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// users/{uid} کے ڈیٹا سے بیگ میں لگایا ہوا فریم (equipped.frame.image) نکالتا ہے۔
String? frameUrlFrom(Map<String, dynamic>? d) {
  final e = d?['equipped'];
  if (e is Map && e['frame'] is Map) {
    // مدت ختم ہو چکی ہو تو فریم نہ دکھائیں
    final until = (e['frame'] as Map)['expiresAt'];
    if (until is Timestamp && until.toDate().isBefore(DateTime.now())) {
      return null;
    }
    final img = (e['frame'] as Map)['image'];
    if (img is String && img.trim().isNotEmpty) return img.trim();
  }
  return null;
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
            child: Image.network(
              frameUrl!,
              width: outer,
              height: outer,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox(),
            ),
          ),
        ],
      ),
    );
  }
}

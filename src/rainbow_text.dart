import 'package:flutter/material.dart';

/// Series (100158 se) se alag IDs admin panel se di hui hoti hain.
bool isSpecialId(dynamic id) {
  final t = '${id ?? ''}';
  if (t.isEmpty || t == '...') return false;
  final n = int.tryParse(t);
  return n == null || (n >= 0 && n < 100158);
}

class _Slide extends GradientTransform {
  final double dx;
  const _Slide(this.dx);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * dx, 0, 0);
}

class RainbowText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final bool enabled;

  const RainbowText(this.text, {super.key, this.style, this.enabled = true});

  @override
  State<RainbowText> createState() => _RainbowTextState();
}

class _RainbowTextState extends State<RainbowText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  static const _colors = [
    Color(0xFFFF3B3B),
    Color(0xFFFFB02E),
    Color(0xFFF4E842),
    Color(0xFF3BE06B),
    Color(0xFF38A8FF),
    Color(0xFFB45CFF),
    Color(0xFFFF3B3B),
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return Text(
        widget.text,
        style: widget.style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => LinearGradient(
          colors: _colors,
          tileMode: TileMode.repeated,
          transform: _Slide(_c.value),
        ).createShader(rect),
        child: Text(
          widget.text,
          style: (widget.style ?? const TextStyle()).copyWith(color: Colors.white),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

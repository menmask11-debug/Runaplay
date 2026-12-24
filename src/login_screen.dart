import 'package:flutter/material.dart';

class LoginScreen extends StatefulWidget {
  /// "Continue with Google" dabane par chalega (aapka purana Google sign-in function)
  final VoidCallback onGoogle;

  /// "Continue with Account" dabane par chalega (abhi optional)
  final VoidCallback? onAccount;

  /// Sign-in chal raha ho to loading dikhayega
  final bool busy;

  /// Koi error aaye to upar dikhayega
  final String? error;

  const LoginScreen({
    super.key,
    required this.onGoogle,
    this.onAccount,
    this.busy = false,
    this.error,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _agreed = false;

  Future<void> _guard(VoidCallback? action) async {
    if (!_agreed) {
      final ok = await showDialog<bool>(context: context, builder: _tips);
      if (ok != true || !mounted) return;
      setState(() => _agreed = true);
    }
    action?.call();
  }

  static const _ink = Color(0xFF6B0D24);
  static const _peach = Color(0xFFFFC6B5);

  Widget _tips(BuildContext ctx) => Dialog(
        backgroundColor: const Color(0xFFFFEDE4),
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: _peach, width: 1.5)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Tips', style: TextStyle(fontSize: 17, color: _ink)),
            const SizedBox(height: 22),
            const Text(
                'By continuing you agree to the Terms of Service & Privacy Policy',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700, color: _ink)),
            const SizedBox(height: 32),
            _pill('Confirm', null, const Color(0xFFFF8577),
                () => Navigator.pop(ctx, true)),
            const SizedBox(height: 8),
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel',
                    style: TextStyle(fontSize: 16, color: _ink))),
          ]),
        ),
      );

  Widget _pill(String text, Widget? icon, Color fill, VoidCallback onTap) =>
      SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
              backgroundColor: fill,
              foregroundColor: _ink,
              side: const BorderSide(color: Color(0xFFF5ADA3)),
              shape: const StadiumBorder()),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[icon, const SizedBox(width: 10)],
            Text(text,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFFFFD9CC), Color(0xFFFFEDE3), Color(0xFFFFF4EA)]),
        ),
        child: Stack(
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(children: [
                  const SizedBox(height: 16),
                  const Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Icon(Icons.language, color: _ink, size: 20),
                    SizedBox(width: 8),
                    Text('English', style: TextStyle(color: _ink)),
                  ]),
                  const SizedBox(height: 16),
                  Align(
                      alignment: Alignment.centerLeft,
                      child: Image.asset('login_logo.png', width: 220)),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Live voice rooms with friends',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _ink)),
                  ),
                  Expanded(
                    child: Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(60),
                        child: Image.asset('icon.png', width: 220),
                      ),
                    ),
                  ),
                  if (widget.error != null)
                    Text(widget.error!,
                        maxLines: 3,
                        style: const TextStyle(color: _ink, fontSize: 12)),
                  const Text('Connect with',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: _ink)),
                  const SizedBox(height: 18),
                  _pill(
                      'Continue with Google',
                      const Text('G',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF4285F4))),
                      _peach,
                      () => _guard(widget.onGoogle)),
                  const SizedBox(height: 12),
                  _pill('Continue with Account', const Icon(Icons.person_outline),
                      Colors.transparent, () => _guard(widget.onAccount)),
                  const SizedBox(height: 18),
                  Row(children: [
                    Checkbox(
                      value: _agreed,
                      shape: const CircleBorder(),
                      activeColor: const Color(0xFFFF7A6E),
                      onChanged: (v) => setState(() => _agreed = v ?? false),
                    ),
                    const Expanded(
                      child: Text(
                          'Login represents agreement to Terms of Service & Privacy Policy & Child Safety Standards',
                          style: TextStyle(color: _ink, fontSize: 12)),
                    ),
                  ]),
                  const SizedBox(height: 24),
                ]),
              ),
            ),
            if (widget.busy)
              Container(
                color: const Color(0x99000000),
                child: const Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}

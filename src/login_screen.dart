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

  Widget _tips(BuildContext ctx) {
    const brown = Color(0xFF5A3A0A);
    final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(40));
    return Dialog(
      backgroundColor: Colors.transparent,
      alignment: const Alignment(0, 0.45),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 45),
            padding: const EdgeInsets.fromLTRB(16, 56, 16, 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white, width: 2),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFBE7B5), Color(0xFFFFFCF4)],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Tips',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: brown)),
                const SizedBox(height: 18),
                const Text(
                  'By continuing you agree to the Terms of Service & Privacy Policy',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: brown),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFF4DBB0),
                          foregroundColor: brown,
                          minimumSize: const Size.fromHeight(50),
                          shape: pill,
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFB57F14),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(50),
                          shape: pill,
                        ),
                        child: const Text('Confirm'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ClipOval(child: Image.asset('icon.png', width: 90, height: 90)),
        ],
      ),
    );
  }

  Widget _bubble(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [Color(0x55F3D9AC), Color(0x0DF3D9AC)],
        ),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE0C7), Color(0xFFFF9A94), Color(0xFFFFE3DC)],
          ),
        ),
        child: Stack(
          children: [
            // Chamakte bubbles
            Positioned(top: 60, left: -30, child: _bubble(120)),
            Positioned(top: 140, right: -40, child: _bubble(160)),
            Positioned(top: 330, left: 40, child: _bubble(50)),
            Positioned(bottom: 120, right: -50, child: _bubble(180)),
            Positioned(bottom: 40, left: -60, child: _bubble(150)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    // Logo
                    ClipRRect(
                      borderRadius: BorderRadius.circular(40),
                      child: Image.asset('icon.png', width: 200, height: 200),
                    ),
                    const SizedBox(height: 20),
                    const SizedBox(height: 6),
                    const Text(
                      'Live voice rooms with friends',
                      style: TextStyle(fontSize: 18, color: Color(0xFF5A3A0A)),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Join the room',
                      style: TextStyle(fontSize: 15, color: Color(0xFF5A3A0A)),
                    ),
                    const Spacer(flex: 4),
                    if (widget.error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          widget.error!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Color(0xFFB00020), fontSize: 12),
                        ),
                      ),
                    // Google button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: () => _guard(widget.onGoogle),
                        icon: const Text(
                          'G',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF4285F4),
                          ),
                        ),
                        label: const Text(
                          'Continue with Google',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF5B3E0D),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFFBF5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(40),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Account button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: OutlinedButton.icon(
                        onPressed: () => _guard(widget.onAccount),
                        icon: const Icon(Icons.person_outline,
                            color: Colors.white),
                        label: const Text(
                          'Continue with Account',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFE85A66),
                          side: const BorderSide(color: Color(0x55FFFFFF)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(40),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextButton(
                      onPressed: () {},
                      child: const Text(
                        "Can't Login?",
                        style: TextStyle(color: Color(0xFF5A3A0A)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Terms checkbox
                    Row(
                      children: [
                        Checkbox(
                          value: _agreed,
                          activeColor: const Color(0xFFFFB82E),
                          checkColor: const Color(0xFF664710),
                          side: const BorderSide(color: Color(0xFF5A3A0A)),
                          onChanged: (v) =>
                              setState(() => _agreed = v ?? false),
                        ),
                        const Expanded(
                          child: Text(
                            'Login represents agreement to Terms of Service & Privacy Policy',
                            style: TextStyle(
                                color: Color(0xFF5A3A0A), fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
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

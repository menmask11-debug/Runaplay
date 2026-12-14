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

  void _guard(VoidCallback? action) {
    if (!_agreed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept Terms of Service & Privacy Policy'),
        ),
      );
      return;
    }
    action?.call();
  }

  Widget _bubble(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [Color(0x55C9A0FF), Color(0x0DC9A0FF)],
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
            colors: [Color(0xFF7A2FD6), Color(0xFF3B1480), Color(0xFF12062E)],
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
                    // Logo nishan
                    Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFFF3B8), Color(0xFFF0A010)],
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x88FFD23F),
                            blurRadius: 40,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.headphones_rounded,
                        size: 78,
                        color: Color(0xFF3B1480),
                      ),
                    ),
                    const SizedBox(height: 28),
                    ShaderMask(
                      shaderCallback: (r) => const LinearGradient(
                        colors: [Color(0xFFFFF3B8), Color(0xFFFFB82E)],
                      ).createShader(r),
                      child: const Text(
                        'RunaPlay',
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Live voice rooms with friends',
                      style: TextStyle(fontSize: 18, color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Join the room',
                      style: TextStyle(fontSize: 15, color: Color(0xFFD9C2FF)),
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
                              color: Color(0xFFFF8A80), fontSize: 12),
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
                            color: Color(0xFF2A0A5E),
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
                          backgroundColor: const Color(0x66000000),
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
                        style: TextStyle(color: Color(0xFFD9C2FF)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Terms checkbox
                    Row(
                      children: [
                        Checkbox(
                          value: _agreed,
                          activeColor: const Color(0xFFFFB82E),
                          checkColor: const Color(0xFF3B1480),
                          side: const BorderSide(color: Colors.white70),
                          onChanged: (v) =>
                              setState(() => _agreed = v ?? false),
                        ),
                        const Expanded(
                          child: Text(
                            'Login represents agreement to Terms of Service & Privacy Policy',
                            style: TextStyle(
                                color: Colors.white70, fontSize: 12),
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

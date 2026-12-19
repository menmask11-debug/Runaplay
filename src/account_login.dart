import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'theme.dart';

/// User ID ko Firebase Auth ke liye andaruni email banata hai.
String idEmail(String id) => '$id@id.runaplay.app';

InputDecoration _box(String label, String hint, [Widget? suffix]) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white10,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );

/// "Continue with Account": ID number + password.
class AccountLoginScreen extends StatefulWidget {
  const AccountLoginScreen({super.key});

  @override
  State<AccountLoginScreen> createState() => _AccountLoginScreenState();
}

class _AccountLoginScreenState extends State<AccountLoginScreen> {
  final _id = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  bool _agreed = true;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _help() {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("Can't Login?"),
        content: const Text(
            'Pehle Google se login karein, phir Setting mein "Set ID password" se apna password banayen.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _login() async {
    final id = _id.text.trim();
    // Khali ho to kuch nahi hoga, koi message nahi aayega.
    if (id.isEmpty || _pass.text.isEmpty) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: idEmail(id), password: _pass.text);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    } on FirebaseAuthException catch (e) {
      _error = e.code == 'network-request-failed'
          ? 'Internet check karein'
          : e.code == 'too-many-requests'
              ? 'Bohat koshishen ho gayin, thori der baad try karein'
              : e.code == 'operation-not-allowed'
                  ? 'Firebase mein Email/Password on nahi hai'
                  : e.code == 'user-not-found'
                      ? 'Incorrect account'
                      : e.code == 'wrong-password'
                          ? 'Incorrect password'
                          : 'Incorrect account or password';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: Image.asset('icon.png', width: 150, height: 150),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Welcome back.',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Good to hear you.'),
          const SizedBox(height: 24),
          TextField(
            controller: _id,
            keyboardType: TextInputType.number,
            decoration: _box('Account', 'Enter your ID'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _pass,
            obscureText: _hide,
            decoration: _box(
              'Password',
              'Enter Password',
              IconButton(
                icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!,
                  style: const TextStyle(color: Color(0xFFFF8A80))),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _help,
              child: const Text("Can't Login?",
                  style: TextStyle(color: kLilac)),
            ),
          ),
          Row(
            children: [
              Checkbox(
                value: _agreed,
                onChanged: (v) => setState(() => _agreed = v ?? false),
              ),
              const Expanded(
                child: Text.rich(
                  TextSpan(
                    text: 'Login represents agreement to ',
                    children: [
                      TextSpan(
                          text: 'Terms of Service',
                          style: TextStyle(color: kGold)),
                      TextSpan(text: ' & '),
                      TextSpan(
                          text: 'Privacy Policy',
                          style: TextStyle(color: kGold)),
                      TextSpan(text: ' & '),
                      TextSpan(
                          text: 'Child Safety Standards',
                          style: TextStyle(color: kGold)),
                    ],
                  ),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _busy || !_agreed ? null : _login,
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54)),
            child: Text(_busy ? 'Please wait...' : 'Login',
                style: const TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// ACCOUNT SECURITY -> "Set login password" page
/// ---------------------------------------------------------------------------
PreferredSizeWidget _lightBar(BuildContext context, String title) => AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(Icons.chevron_left, size: 36, color: Colors.black87),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(title,
          style: const TextStyle(
              color: Colors.black87, fontSize: 22, fontWeight: FontWeight.w500)),
    );

/// "Account Security" dabane par ye page seedha khulta hai:
/// asal ID number + password + confirm password.
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  String? _id;
  bool _busy = false;
  bool _hide1 = true;
  bool _hide2 = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final doc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final id = doc.data()?['displayId'];
    if (mounted && id != null) setState(() => _id = '$id');
  }

  @override
  void dispose() {
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// 8-16 huroof, chhota + bara English harf + number (sirf number nahi)
  String? _check(String p) {
    if (p.length < 8 || p.length > 16) {
      return 'Password must be 8-16 characters long';
    }
    if (!RegExp(r'[A-Z]').hasMatch(p) ||
        !RegExp(r'[a-z]').hasMatch(p) ||
        !RegExp(r'[0-9]').hasMatch(p)) {
      return 'Use uppercase and lowercase letters and numbers';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_id == null || _busy) return;
    final err = _check(_pass.text);
    if (err != null) {
      _toast(err);
      return;
    }
    if (_pass.text != _confirm.text) {
      _toast('Passwords do not match');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final user = FirebaseAuth.instance.currentUser!;
    try {
      if (user.providerData.any((p) => p.providerId == 'password')) {
        await user.updatePassword(_pass.text);
      } else {
        await user.linkWithCredential(EmailAuthProvider.credential(
            email: idEmail(_id!), password: _pass.text));
      }
      if (!mounted) return;
      _toast('Password saved');
      Navigator.of(context).pop();
      return;
    } on FirebaseAuthException catch (e) {
      _toast(e.code == 'requires-recent-login'
          ? 'Please sign out, log in with Google again, then retry'
          : e.message ?? e.code);
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 0, 10),
        child: Text(t,
            style: const TextStyle(
                color: Color(0xFF555555),
                fontSize: 21,
                fontWeight: FontWeight.w500)),
      );

  Widget _field(TextEditingController c, String hint, bool hide,
          VoidCallback toggle) =>
      TextField(
        controller: c,
        obscureText: hide,
        maxLength: 16,
        style: const TextStyle(fontSize: 19, color: Colors.black87),
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFFC4C4C4), fontSize: 19),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          suffixIcon: IconButton(
            icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                color: const Color(0xFF444444), size: 28),
            onPressed: toggle,
          ),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F6F6),
      appBar: _lightBar(context, 'Set login password'),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFFE8E8E8),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: const Text(
              'Log in with your user ID. It is safer to log in with a Google account.',
              style: TextStyle(color: Color(0xFF666666), fontSize: 15),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label('Account'),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18)),
                  child: Text(_id ?? '...',
                      style: const TextStyle(
                          fontSize: 21, color: Colors.black87)),
                ),
                _label('Password'),
                _field(_pass, 'Enter your password', _hide1,
                    () => setState(() => _hide1 = !_hide1)),
                const SizedBox(height: 14),
                _field(_confirm, 'Confirm your password', _hide2,
                    () => setState(() => _hide2 = !_hide2)),
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 14, 4, 0),
                  child: Text(
                    'The password must be 8-16 characters long and must be a combination of uppercase and lowercase English letters and numbers (not just numbers)',
                    style: TextStyle(color: Color(0xFF999999), fontSize: 15),
                  ),
                ),
                const SizedBox(height: 40),
                Opacity(
                  opacity: (_busy || _id == null) ? 0.55 : 1,
                  child: Container(
                    height: 74,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(37),
                      gradient: const LinearGradient(colors: [
                        Color(0xFF9A6DF0),
                        Color(0xFFC9A2FB),
                        Color(0xFFE9C4FF),
                      ]),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(37),
                        onTap: _submit,
                        child: Center(
                          child: Text(_busy ? 'Please wait...' : 'Submit',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

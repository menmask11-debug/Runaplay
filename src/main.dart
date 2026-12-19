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

/// Google se login user yahan apni ID ka password banata hai.
/// (Account Security page - Setting wale jamni design ke mutabiq)
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  static const _ink = Color(0xFF4A2A5C);
  static const _purple = Color(0xFF6A1FB5);

  final _pass = TextEditingController();
  String? _id;
  String? _message;
  bool _ok = false;
  bool _busy = false;
  bool _hide = true;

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
    super.dispose();
  }

  Future<void> _save() async {
    if (_pass.text.length < 8) {
      setState(() {
        _ok = false;
        _message = 'Password kam az kam 8 huroof ka ho';
      });
      return;
    }
    setState(() => _busy = true);
    final user = FirebaseAuth.instance.currentUser!;
    try {
      if (user.providerData.any((p) => p.providerId == 'password')) {
        await user.updatePassword(_pass.text);
      } else {
        await user.linkWithCredential(EmailAuthProvider.credential(
            email: idEmail(_id!), password: _pass.text));
      }
      _ok = true;
      _message = 'Password save ho gaya';
    } on FirebaseAuthException catch (e) {
      _ok = false;
      _message = e.code == 'requires-recent-login'
          ? 'Sign out karke Google se dobara login karein, phir badlein'
          : e.message ?? e.code;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final canSave = !(_busy || _id == null);
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFFFFF7FF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left, size: 36, color: _ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Account Security',
            style: TextStyle(
                color: _ink, fontSize: 24, fontWeight: FontWeight.w500)),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA16CFF), Color(0xFFF3D6FF), Color(0xFFFFF7FF)],
            stops: [0.0, 0.22, 0.5],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, kToolbarHeight + 8, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFFEBDDF5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F5FF),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Image.asset(
                            'set_security.png',
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                                Icons.verified_user_outlined,
                                color: _purple,
                                size: 26),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          _id == null
                              ? 'ID load ho rahi hai...'
                              : 'Aapki ID: $_id',
                          style: const TextStyle(
                              color: _ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 22),
                    const Text('Set ID password',
                        style: TextStyle(
                            color: _ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _pass,
                      obscureText: _hide,
                      style: const TextStyle(color: _ink, fontSize: 17),
                      decoration: InputDecoration(
                        hintText: 'Kam az kam 8 huroof',
                        hintStyle: const TextStyle(color: Color(0xFF9C8FAA)),
                        filled: true,
                        fillColor: const Color(0xFFF8F5FF),
                        suffixIcon: IconButton(
                          icon: Icon(
                              _hide ? Icons.visibility_off : Icons.visibility,
                              color: const Color(0xFF8E8499)),
                          onPressed: () => setState(() => _hide = !_hide),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFFEBDDF5)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: Color(0xFFEBDDF5)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: _purple, width: 1.5),
                        ),
                      ),
                    ),
                    if (_message != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_message!,
                            style: TextStyle(
                                color: _ok
                                    ? const Color(0xFF2E9B5B)
                                    : const Color(0xFFD33F5F),
                                fontWeight: FontWeight.w600)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Opacity(
                opacity: canSave ? 1 : 0.55,
                child: Container(
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: const LinearGradient(
                        colors: [Color(0xFFF2619F), Color(0xFFE8963F)]),
                    boxShadow: const [
                      BoxShadow(
                          color: Color(0x44E8963F),
                          blurRadius: 12,
                          offset: Offset(0, 5)),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(28),
                      onTap: canSave ? _save : null,
                      child: Center(
                        child: Text(_busy ? 'Please wait...' : 'Save',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

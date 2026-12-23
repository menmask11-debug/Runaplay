import 'package:android_id/android_id.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

const _ink = Color(0xFF5C0F1F);
const _line = Color(0xFFE8B4B0);
const _field = Color(0xFFFFF4EE);

Future<DocumentReference<Map<String, dynamic>>?> _deviceRef() async {
  final id = await const AndroidId().getId();
  if (id == null || id.isEmpty) return null;
  return FirebaseFirestore.instance.collection('devices').doc(id);
}

/// Purane users ke liye: jis phone par pehle khulay, wo phone unka ho jaye.
Future<void> claimDevice(String uid) async {
  try {
    final ref = await _deviceRef();
    if (ref == null) return;
    await FirebaseFirestore.instance.runTransaction((tx) async {
      if (!(await tx.get(ref)).exists) tx.set(ref, {'uid': uid});
    });
  } catch (e) {
    debugPrint('claimDevice: $e');
  }
}

class CreateProfileScreen extends StatefulWidget {
  const CreateProfileScreen({super.key});

  @override
  State<CreateProfileScreen> createState() => _CreateProfileScreenState();
}

class _CreateProfileScreenState extends State<CreateProfileScreen> {
  final _user = FirebaseAuth.instance.currentUser!;
  late final _name = TextEditingController(text: _user.displayName ?? '');
  final _invite = TextEditingController();
  String _gender = 'Male';
  String _country = 'Pakistan';
  DateTime _birthday = DateTime(2000, 1, 1);
  bool _busy = false;

  Future<void> _logout() async {
    await GoogleSignIn().signOut();
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _message(String title, String body) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: _field,
          title: Text(title, style: const TextStyle(color: _ink)),
          content: Text(body),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('OK')),
          ],
        ),
      );

  Future<void> _continue() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    setState(() => _busy = true);
    try {
      final device = await _deviceRef();
      if (device == null) throw 'Device ID nahi mili';
      final db = FirebaseFirestore.instance;
      final allowed = await db.runTransaction<bool>((tx) async {
        final d = await tx.get(device);
        if (d.exists && d.data()?['uid'] != _user.uid) return false;
        if (!d.exists) tx.set(device, {'uid': _user.uid});
        tx.set(db.collection('users').doc(_user.uid), {
          'name': name,
          'photo': _user.photoURL ?? '',
          'gender': _gender,
          'birthday': _birthday.toIso8601String().substring(0, 10),
          'country': _country,
          'inviteCode': _invite.text.trim(),
          'coins': 1000,
          'diamonds': 0,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return true;
      });
      if (!allowed) {
        if (!mounted) return;
        await _message('Device upper limit',
            'Is device par pehle se ek ID bani hui hai. Usi Gmail se login karein.');
        await _logout();
        return;
      }
    } catch (e) {
      if (mounted) await _message('ID nahi bani', '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  InputDecoration _deco([String? hint]) {
    final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _line));
    return InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: _field,
        enabledBorder: border,
        focusedBorder: border);
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(t,
            style: const TextStyle(color: _ink, fontWeight: FontWeight.w700)),
      );

  Widget _genderBox(String g, IconData icon) => Expanded(
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _gender = g),
          icon: Icon(_gender == g ? Icons.check_circle : icon),
          label: Text(g),
          style: OutlinedButton.styleFrom(
            foregroundColor: _ink,
            backgroundColor: _gender == g ? const Color(0xFFFFCDBB) : _field,
            side: const BorderSide(color: _line),
            minimumSize: const Size.fromHeight(58),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final photo = _user.photoURL;
    return Scaffold(
      body: Container(
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFE0C7), Color(0xFFFC6B73), Color(0xFFFFE3DC)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(children: [
                IconButton.filledTonal(
                    onPressed: _busy ? null : _logout,
                    icon: const Icon(Icons.chevron_left, color: _ink)),
                const Expanded(
                  child: Text('Create Profile',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: _ink)),
                ),
                const SizedBox(width: 48),
              ]),
              const SizedBox(height: 16),
              CircleAvatar(
                radius: 46,
                backgroundColor: const Color(0xFF33691E),
                foregroundImage: photo == null ? null : NetworkImage(photo),
                child: const Icon(Icons.person, size: 46, color: Colors.white),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xF2FFEFE8),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: Colors.white),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      _genderBox('Male', Icons.male),
                      const SizedBox(width: 12),
                      _genderBox('Female', Icons.female),
                    ]),
                    _label('Nickname'),
                    TextField(controller: _name, decoration: _deco()),
                    _label('Birthday'),
                    InkWell(
                      onTap: () async {
                        final d = await showDatePicker(
                            context: context,
                            initialDate: _birthday,
                            firstDate: DateTime(1940),
                            lastDate: DateTime.now());
                        if (d != null) setState(() => _birthday = d);
                      },
                      child: InputDecorator(
                        decoration: _deco(),
                        child: Text(
                            _birthday.toIso8601String().substring(0, 10)),
                      ),
                    ),
                    _label('Country / Region'),
                    DropdownButtonFormField<String>(
                      value: _country,
                      decoration: _deco(),
                      items: [
                        for (final c in const [
                          'Pakistan', 'India', 'Bangladesh', 'Saudi Arabia',
                          'UAE', 'Other'
                        ])
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) => _country = v!,
                    ),
                    _label('Invite Code'),
                    TextField(
                        controller: _invite,
                        decoration: _deco('Invite Code')),
                    const SizedBox(height: 26),
                    FilledButton(
                      onPressed: _busy ? null : _continue,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFF7A62),
                        foregroundColor: _ink,
                        minimumSize: const Size.fromHeight(56),
                      ),
                      child: Text(_busy ? 'Please wait...' : 'Continue',
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'user_id.dart';

const _green = Color(0xFF0B8F12);
final _users = FirebaseFirestore.instance.collection('users');
final _transfers = FirebaseFirestore.instance.collection('diamond_transfers');
String get _uid => FirebaseAuth.instance.currentUser!.uid;
int _n(dynamic v) => v is num ? v.toInt() : 0;

/// Rozana income ki key (UTC din)
String dayKey([int ago = 0]) =>
    'd${DateTime.now().toUtc().subtract(Duration(days: ago)).toIso8601String().substring(0, 10)}';

void _toast(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
void _go(BuildContext c, Widget w) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => w));

Future<QueryDocumentSnapshot<Map<String, dynamic>>?> _byId(
    String id, String flag) async {
  final q = await _users.where('displayId', isEqualTo: idValue(id.trim())).get();
  return q.docs.where((d) => d.data()[flag] == true).firstOrNull;
}

Widget _page(String title, List<Widget> children) => Scaffold(
      backgroundColor: const Color(0xFFE6FBDD),
      appBar: AppBar(
          backgroundColor: _green,
          foregroundColor: Colors.white,
          title: Text(title)),
      body: ListView(padding: const EdgeInsets.all(16), children: children),
    );

Widget _tile(String title, String sub, [VoidCallback? onTap]) => Card(
      color: Colors.white,
      child: ListTile(
        leading: Image.asset('icon.png', width: 42),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: sub.isEmpty ? null : Text(sub),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );

Widget _field(TextEditingController c, String hint,
        [TextInputType? type]) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
          controller: c,
          keyboardType: type,
          decoration: InputDecoration(
              labelText: hint,
              filled: true,
              fillColor: Colors.white,
              border: const OutlineInputBorder())),
    );

Widget _button(String t, VoidCallback? f) => FilledButton(
    style: FilledButton.styleFrom(
        backgroundColor: _green, padding: const EdgeInsets.all(14)),
    onPressed: f,
    child: Text(t));

class HostCenterPage extends StatelessWidget {
  const HostCenterPage({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _users.doc(_uid).snapshots(),
        builder: (context, snap) {
          final m = snap.data?.data();
          if (m == null) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          final agent = m['isAgency'] == true;
          final seller = m['isCoinSeller'] == true;
          if (!agent && !seller && m['isHost'] != true) {
            return _page('Apply to join the team', [
              Image.asset('icon.png', height: 140),
              _tile('Join Agency', 'I am a host',
                  () => _go(context, const _ApplyPage(agent: false))),
              _tile('Create Agency', 'I am an agent',
                  () => _go(context, const _ApplyPage(agent: true))),
            ]);
          }
          String income(String field, int ago) =>
              '💎 ${_n((m[field] as Map?)?[dayKey(ago)])}';
          return _page('Host center', [
            _tile('${m['name'] ?? 'User'}',
                'ID: ${m['displayId']}${agent ? '\nAgency Name: ${m['agencyName'] ?? ''}' : ''}'),
            _tile('My diamonds', '${_n(m['diamonds'])}',
                () => _go(context, const _WalletPage())),
            for (final (label, ago) in [('Today', 0), ('Yesterday', 1)])
              _tile('$label income',
                  'Host: ${income('income', ago)}${agent ? '   Agent: ${income('agentIncome', ago)}' : ''}'),
            if (agent) _tile('Team member', '', () => _go(context, const _TeamPage())),
          ]);
        },
      );
}

class _ApplyPage extends StatefulWidget {
  final bool agent;
  const _ApplyPage({required this.agent});
  @override
  State<_ApplyPage> createState() => _ApplyState();
}

class _ApplyState extends State<_ApplyPage> {
  final code = TextEditingController(text: '+'),
      phone = TextEditingController(),
      name = TextEditingController(),
      id = TextEditingController();
  bool busy = false;

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      if (widget.agent) {
        if (code.text.trim().length < 2 ||
            phone.text.trim().length < 6 ||
            name.text.trim().isEmpty) throw 'Enter phone number and agency name';
        String? bd;
        if (id.text.trim().isNotEmpty) {
          bd = (await _byId(id.text, 'isBd'))?.id;
          if (bd == null) throw 'BD ID not found';
        }
        final me = _users.doc(_uid);
        await me.collection('private').doc('agency').set(
            {'phone': '${code.text.trim()}${phone.text.trim()}'});
        await me.update({
          'isAgency': true,
          'agencyName': name.text.trim(),
          if (bd != null) 'bdUid': bd,
        });
      } else {
        final a = await _byId(id.text, 'isAgency');
        if (a == null || a.id == _uid) throw 'Agent ID not found';
        await _users.doc(_uid).update({'isHost': true, 'agencyUid': a.id});
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        _toast(context, '$e');
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.agent ? 'Create Agency' : 'Join Agency';
    return _page(title, [
      Image.asset('icon.png', height: 100),
      const SizedBox(height: 16),
      if (widget.agent) ...[
        _field(code, 'Country code', TextInputType.phone),
        _field(phone, 'Phone number', TextInputType.phone),
        _field(name, 'Agency Name'),
      ],
      _field(id, widget.agent ? 'BD ID (Optional)' : 'Agent ID'),
      _button(title, busy ? null : _save),
    ]);
  }
}

class _TeamPage extends StatelessWidget {
  const _TeamPage();
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _users.where('agencyUid', isEqualTo: _uid).get(),
        builder: (context, s) => _page('Team member', [
          for (final d in s.data?.docs ?? [])
            _tile('${d.data()['name'] ?? 'User'}',
                'ID: ${d.data()['displayId']}   Today: 💎 ${_n((d.data()['income'] as Map?)?[dayKey()])}'),
        ]),
      );
}

class _WalletPage extends StatefulWidget {
  const _WalletPage();
  @override
  State<_WalletPage> createState() => _WalletState();
}

class _WalletState extends State<_WalletPage> {
  String? seller, method;
  int? millions;
  bool busy = false;
  final account = TextEditingController();

  Future<void> _run(Future<void> Function() f, String ok) async {
    setState(() => busy = true);
    try {
      await f();
      if (mounted) _toast(context, ok);
    } catch (e) {
      if (mounted) _toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _send() => _run(() async {
        if (seller == null ||
            method == null ||
            millions == null ||
            account.text.trim().isEmpty) throw 'Fill all fields';
        final amount = millions! * 1000000;
        await FirebaseFirestore.instance.runTransaction((tx) async {
          final me = (await tx.get(_users.doc(_uid))).data() ?? {};
          if (_n(me['diamonds']) < amount) throw 'Not enough diamonds';
          final ref = _transfers.doc();
          tx.update(_users.doc(_uid), {
            'diamonds': FieldValue.increment(-amount),
            'lastSellerTransfer': ref.id,
          });
          tx.update(_users.doc(seller), {'sellerDiamonds': FieldValue.increment(amount)});
          tx.set(ref, {
            'from': _uid,
            'to': seller,
            'fromId': '${me['displayId']}',
            'diamonds': amount,
            'method': method,
            'account': account.text.trim(),
            'paid': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        });
      }, 'Transferred. The seller must pay within 20 minutes.');

  /// Seller: 10M diamonds = 6M coins
  Future<void> _exchange() => _run(() async {
        await FirebaseFirestore.instance.runTransaction((tx) async {
          final d = _n((await tx.get(_users.doc(_uid))).data()?['sellerDiamonds']);
          if (d < 10000000) throw 'Minimum 10M diamonds';
          tx.update(_users.doc(_uid), {
            'sellerDiamonds': 0,
            'sellerCoins': FieldValue.increment(d * 6 ~/ 10),
          });
        });
      }, 'Exchanged');

  Widget _records(String side) => StreamBuilder(
        stream: _transfers.where(side, isEqualTo: _uid).snapshots(),
        builder: (context, s) => Column(children: [
          for (final d in s.data?.docs ?? [])
            _tile(
                '💎 ${d['diamonds']}  =  \$${d['diamonds'] ~/ 1000000}',
                '${side == 'to' ? 'Host ${d['fromId']}: ${d['method']} ${d['account']}\n' : ''}${d['paid'] ? 'Paid' : 'Pending (tap when paid)'}',
                side == 'to' && !d['paid']
                    ? () => d.reference.update({'paid': true})
                    : null),
        ]),
      );

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _users.where('isCoinSeller', isEqualTo: true).snapshots(),
        builder: (context, s) {
          final sellers = (s.data?.docs ?? []).where((d) => d.id != _uid).toList();
          final isSeller = (s.data?.docs ?? []).any((d) => d.id == _uid);
          DropdownButtonFormField<T> drop<T>(String label, T? value,
                  List<(T, String)> items, ValueChanged<T?> f) =>
              DropdownButtonFormField<T>(
                  value: value,
                  decoration: InputDecoration(labelText: label),
                  items: [
                    for (final (v, t) in items)
                      DropdownMenuItem(value: v, child: Text(t))
                  ],
                  onChanged: f);
          return _page('Wallet', [
            drop<String>('Transfer to (Coin Seller)', seller, [
              for (final d in sellers)
                (d.id, '${d.data()['name'] ?? 'Seller'} (${d.data()['displayId']})')
            ], (v) => setState(() => seller = v)),
            drop<String>('Payment Method', method, [
              for (final x in ['Bank', 'Easypaisa', 'JazzCash', 'USDT']) (x, x)
            ], (v) => setState(() => method = v)),
            drop<int>('Amount', millions, [
              for (final x in [1, 2, 5, 10, 20, 50, 100, 200, 500])
                (x, '💎 ${x}M  =  \$$x')
            ], (v) => setState(() => millions = v)),
            const SizedBox(height: 12),
            _field(account, 'Account number / wallet address'),
            _button('Transfer', busy ? null : _send),
            if (isSeller) ...[
              const SizedBox(height: 16),
              StreamBuilder(
                  stream: _users.doc(_uid).snapshots(),
                  builder: (_, m) => _button(
                      'Exchange 💎 ${_n(m.data?.data()?['sellerDiamonds'])} to coins',
                      busy ? null : _exchange)),
              const Text('Received from hosts'),
              _records('to'),
            ],
            const Text('Transfer record'),
            _records('from'),
          ]);
        },
      );
}

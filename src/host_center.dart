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
      backgroundColor: const Color(0xFFEFFFE8),
      appBar: AppBar(
          centerTitle: true,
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

const _dark = Color(0xFF064D06);

class _Waves extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF07A800), Color(0xFF4BF216), Color(0xFF9BFF66), Color(0xFF22D600)],
              stops: [0, .5, .8, 1]).createShader(Offset.zero & s));
    void wave(double y, double a, Color color) => c.drawPath(
        Path()
          ..moveTo(0, h * y)
          ..cubicTo(w * .3, h * (y - a), w * .6, h * (y + a), w, h * (y - a))
          ..lineTo(w, h * (y + .14))
          ..cubicTo(w * .6, h * (y + .14 + a), w * .3, h * (y + .14 - a), 0, h * (y + .14))
          ..close(),
        Paint()..color = color);
    wave(.08, .08, const Color(0x55A6FF5C));
    wave(.30, .10, const Color(0x55058A00));
    wave(.92, .05, const Color(0x99109E00));
  }

  @override
  bool shouldRepaint(_) => false;
}

Widget _fancy(BuildContext context, String title, List<Widget> children) => Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A9E05),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => (context as Element).markNeedsBuild())
        ],
      ),
      body: CustomPaint(
          painter: _Waves(),
          child: SizedBox.expand(
              child: ListView(padding: const EdgeInsets.all(12), children: children))),
    );

Widget _logo(double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .2),
          boxShadow: [BoxShadow(color: const Color(0xCCD8FF9E), blurRadius: size * .25)]),
      child: ClipRRect(
          borderRadius: BorderRadius.circular(size * .2), child: Image.asset('icon.png')),
    );

Widget _heading(String t) => Text(t,
    textAlign: TextAlign.center,
    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold));

Widget _path(String small, String title, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: const Color(0xFFE4FCD9),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: Color(0xFF12B50C), width: 2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              _logo(64),
              Container(width: 2, height: 48, color: const Color(0xFF3BC52F), margin: const EdgeInsets.symmetric(horizontal: 16)),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(small, style: const TextStyle(color: Colors.black54, fontSize: 14)),
                Text(title, style: const TextStyle(color: _dark, fontSize: 21, fontWeight: FontWeight.bold)),
              ])),
            ]),
          ),
        ),
      ),
    );

Widget _box(String label, Widget child, {bool optional = false}) => Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xCCE4FCD9), borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(label, style: const TextStyle(color: _dark, fontSize: 19, fontWeight: FontWeight.bold)),
          if (optional)
            Container(
                margin: const EdgeInsets.only(left: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFF8CF763), borderRadius: BorderRadius.circular(20)),
                child: const Text('Optional', style: TextStyle(color: _dark, fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: 10),
        child,
      ]),
    );

Widget _input(TextEditingController c, String hint, [TextInputType? type]) {
  OutlineInputBorder b(double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: const Color(0xFF7CB83A), width: w));
  return TextField(
      controller: c,
      keyboardType: type,
      decoration: InputDecoration(
          hintText: hint, filled: true, fillColor: const Color(0xFFFBFDF7), enabledBorder: b(1), focusedBorder: b(2)));
}

/// Tasveer hi screen hai; taps aur fields uske upar (1086px chori tasveer)
Widget _shot(BuildContext context, String image, double top, double height,
        List<(Rect, Widget)> items) =>
    Scaffold(
      backgroundColor: const Color(0xFF0FA804),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final k = box.maxWidth / 1086;
          return SingleChildScrollView(
            child: SizedBox(
              width: box.maxWidth,
              height: height * k,
              child: Stack(children: [
                Positioned.fill(child: Image.asset(image, fit: BoxFit.fill)),
                for (final (r, w) in items)
                  Positioned.fromRect(
                      rect: Rect.fromLTRB(r.left * k, (r.top - top) * k,
                          r.right * k, (r.bottom - top) * k),
                      child: w),
              ]),
            ),
          );
        }),
      ),
    );

Widget _tap(VoidCallback? f) => Material(
    type: MaterialType.transparency, child: InkWell(onTap: f));

Widget _over(TextEditingController c, String hint, [TextInputType? type]) =>
    Material(
      color: const Color(0xFFFBFDF7),
      borderRadius: BorderRadius.circular(8),
      child: Center(
        child: TextField(
            controller: c,
            keyboardType: type,
            decoration: InputDecoration(
                hintText: hint,
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8))),
      ),
    );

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
            return _shot(context, 'choose_path.png', 79, 1369, [
              (const Rect.fromLTRB(20, 90, 140, 185), _tap(() => Navigator.pop(context))),
              (const Rect.fromLTRB(950, 90, 1066, 185), _tap(() => (context as Element).markNeedsBuild())),
              (const Rect.fromLTRB(28, 691, 1058, 871), _tap(() => _go(context, const _ApplyPage(agent: false)))),
              (const Rect.fromLTRB(28, 896, 1058, 1075), _tap(() => _go(context, const _ApplyPage(agent: true)))),
            ]);
          }
          // is hafte (Monday, UTC) ya pichhle hafte ka jor
          return _Center(m: m, agent: agent);
        },
      );
}

Widget _card(List<Widget> c, {bool hero = false}) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: hero ? null : Colors.white,
          gradient: hero
              ? const LinearGradient(colors: [Color(0xFFD9FFC4), Color(0xFF8CF268)])
              : null,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFBDEBA8))),
      child: Material(
          type: MaterialType.transparency,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c)),
    );

Widget _head(String t) => Text(t,
    style: const TextStyle(color: _dark, fontSize: 17, fontWeight: FontWeight.bold));
Widget _big(int v) => Text('$v',
    style: const TextStyle(color: _dark, fontSize: 34, fontWeight: FontWeight.bold));
Widget _menu(String t, VoidCallback f, [String? right]) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
    trailing: right == null ? const Icon(Icons.chevron_right) : Text(right),
    onTap: f);
Widget _seg(List<String> t, int on, ValueChanged<int> f) => Row(children: [
      for (var i = 0; i < t.length; i++)
        Expanded(
            child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
          child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: _dark,
                  backgroundColor: on == i ? const Color(0xFFA8F58A) : Colors.white),
              onPressed: () => f(i),
              child: Text(t[i])),
        ))
    ]);

int _week(Map<String, dynamic> m, String field, int back) {
  final wd = DateTime.now().toUtc().weekday; // 1 = Monday
  final start = back == 0 ? 0 : wd + 7 * (back - 1);
  final days = back == 0 ? wd : 7;
  var sum = 0;
  for (var i = start; i < start + days; i++) {
    sum += _n((m[field] as Map?)?[dayKey(i)]);
  }
  return sum;
}

class _Center extends StatefulWidget {
  final Map<String, dynamic> m;
  final bool agent;
  const _Center({required this.m, required this.agent});
  @override
  State<_Center> createState() => _CenterState();
}

class _CenterState extends State<_Center> {
  int week = 0;
  @override
  Widget build(BuildContext context) {
    final m = widget.m, agent = widget.agent;
    final host = _week(m, 'income', week);
    final ag = agent ? _week(m, 'agentIncome', week) : 0;
    final now = DateTime.now().toUtc();
    final pay = now.add(Duration(days: 8 - now.weekday));
    Widget part(String t, int v) => Expanded(
        child: _card([Text(t), Text('$v', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))]));
    return _page('Host center', [
      _card([
        _head('${m['name'] ?? 'User'}  (${agent ? 'Agent' : 'Host'})'),
        Text('ID: ${m['displayId']}'),
        if (agent) Text('Agency Name: ${m['agencyName'] ?? ''}'),
      ]),
      GestureDetector(
          onTap: () => _go(context, const _WalletPage()),
          child: _card(hero: true, [_head('My diamonds  ›'), _big(_n(m['diamonds']))])),
      _card([
        _head('My income'),
        _seg(['This week', 'Last week'], week, (i) => setState(() => week = i)),
        const Text('Total income'),
        _big(host + ag),
        const SizedBox(height: 8),
        Row(children: [part('Agent income', ag), const SizedBox(width: 8), part('Host income', host)]),
        Text('Payout: ${pay.toIso8601String().substring(0, 10)}  00:00 (UTC)'),
        _menu('Income details', () => _go(context, const _DetailsPage())),
      ]),
      _card([
        if (agent) _menu('Team member', () => _go(context, const _TeamPage())),
        _menu('Bank Accounts', () => _go(context, const _BankPage())),
        _menu('Host Rewards', () => _go(context, const _RewardsPage())),
      ]),
    ]);
  }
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
    if (widget.agent) {
      return _shot(context, 'create_agency.png', 73, 1292, [
        (const Rect.fromLTRB(20, 80, 140, 170), _tap(() => Navigator.pop(context))),
        (const Rect.fromLTRB(950, 80, 1066, 170), _tap(() => setState(() {}))),
        (const Rect.fromLTRB(60, 494, 186, 590), _over(code, '+', TextInputType.phone)),
        (const Rect.fromLTRB(195, 494, 1027, 590), _over(phone, 'Enter phone number', TextInputType.phone)),
        (const Rect.fromLTRB(58, 720, 1028, 814), _over(name, 'Enter Agency Name')),
        (const Rect.fromLTRB(58, 942, 1028, 1026), _over(id, 'Enter BD ID')),
        (const Rect.fromLTRB(30, 1183, 1057, 1284), _tap(busy ? null : _save)),
      ]);
    }
    return _fancy(context, title, [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: _heading(title))),
          _logo(96),
        ]),
      ),
      const SizedBox(height: 8),
      _box('Agent ID', _input(id, 'Enter Agent ID')),
      const SizedBox(height: 4),
      FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF067A03),
              side: const BorderSide(color: Color(0xFF5CF53A), width: 2),
              padding: const EdgeInsets.all(16)),
          onPressed: busy ? null : _save,
          child: const Text('OK',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: Colors.white))),
    ]);
  }
}

class _TeamPage extends StatefulWidget {
  const _TeamPage();
  @override
  State<_TeamPage> createState() => _TeamState();
}

class _TeamState extends State<_TeamPage> {
  int week = 0;
  String q = '';
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _users.where('agencyUid', isEqualTo: _uid).get(),
        builder: (context, s) => _page('Team member', [
          _card(hero: true, [
            _head('Team member'),
            _seg(['This week', 'Last week'], week, (i) => setState(() => week = i)),
          ]),
          TextField(
              onChanged: (v) => setState(() => q = v.trim()),
              decoration: const InputDecoration(
                  hintText: 'Please enter host ID', filled: true, fillColor: Colors.white)),
          const SizedBox(height: 12),
          for (final d in s.data?.docs ?? [])
            if ('${d.data()['displayId']}'.contains(q))
              _card([
                _head('${d.data()['name'] ?? 'User'}'),
                Text('ID: ${d.data()['displayId']}'),
                Text('Host income: ${_week(d.data(), 'income', week)}'),
              ]),
          if (s.hasData && s.data!.docs.isEmpty) const Center(child: Text('No data')),
        ]),
      );
}

DocumentReference<Map<String, dynamic>> get _bank =>
    _users.doc(_uid).collection('private').doc('bank');
List _accounts(Map<String, dynamic>? d) => (d?['list'] as List?) ?? [];

class _BankPage extends StatefulWidget {
  const _BankPage();
  @override
  State<_BankPage> createState() => _BankState();
}

class _BankState extends State<_BankPage> {
  String? category;
  final number = TextEditingController(), payee = TextEditingController();

  Future<void> _add() async {
    if (category == null) return _toast(context, 'Please choose the category');
    if (number.text.trim().isEmpty || payee.text.trim().isEmpty) {
      return _toast(context, 'Enter card number and payee');
    }
    try {
      await _bank.set({
        'list': FieldValue.arrayUnion(['$category: ${number.text.trim()} (${payee.text.trim()})'])
      }, SetOptions(merge: true));
      number.clear();
      payee.clear();
    } catch (e) {
      if (mounted) _toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _bank.snapshots(),
        builder: (context, s) {
          final list = _accounts(s.data?.data());
          return _page('Bank card', [
            _card([
              _head('Bank Accounts'),
              if (list.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('No data'))),
              for (final a in list) ListTile(title: Text('$a')),
            ]),
            _card([
              _head('Add bank card'),
              DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final x in ['Bank', 'Easypaisa', 'JazzCash', 'USDT'])
                      DropdownMenuItem(value: x, child: Text(x))
                  ],
                  onChanged: (v) => setState(() => category = v)),
              const SizedBox(height: 8),
              _field(number, 'Card Number'),
              _field(payee, 'Payee'),
              _button('Submit', _add),
            ]),
          ]);
        },
      );
}

class _RewardsPage extends StatelessWidget {
  const _RewardsPage();
  Widget _group(String title, List<(String, String)> rows) => _card([
        _head(title),
        for (final (t, r) in rows)
          ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(t),
              subtitle: Text('+$r coins'),
              trailing: const Text('Undone')),
      ]);
  @override
  Widget build(BuildContext context) {
    const n = ['1,000,000', '20,000,000', '100,000,000', '500,000,000', '3,000,000,000', '10,000,000,000'];
    const r = ['1,000', '20,000', '200,000', '1,000,000', '9,000,000', '30,000,000'];
    return _page('Host Rewards', [
      _group('Gift rewards', [for (var i = 0; i < 6; i++) ('Send gifts ${n[i]} coins', r[i])]),
      _group('Game rewards', [for (var i = 0; i < 3; i++) ('Betting ${n[i]} coins', r[i])]),
      _group('Lucky gift rewards', [for (var i = 0; i < 6; i++) ('Send lucky gifts ${n[i]} coins', r[i])]),
      _group('VIP rewards', const [('VIP1 Daily Reward', '440,000'), ('VIP2 Daily Reward', '787,500'), ('VIP3 Daily Reward', '1,560,000')]),
      _group('SVIP rewards', const [('SVIP1 Daily Reward', '10,000'), ('SVIP2 Daily Reward', '50,000'), ('SVIP3 Daily Reward', '110,000'), ('SVIP4 Daily Reward', '330,000'), ('SVIP5 Daily Reward', '550,000')]),
      _group('Daily Reward', const [('Take the mic for 60 minutes', '5,000'), ('Take the mic for 120 minutes', '5,000'), ('Add 3 friends', '10,000'), ('Enter 5 rooms', '1,000')]),
    ]);
  }
}

class _DetailsPage extends StatefulWidget {
  final int tab;
  const _DetailsPage([this.tab = 0]);
  @override
  State<_DetailsPage> createState() => _DetailsState();
}

class _DetailsState extends State<_DetailsPage> {
  late int tab = widget.tab;
  Widget _records(String side) => StreamBuilder(
        stream: _transfers.where(side, isEqualTo: _uid).snapshots(),
        builder: (context, s) => Column(children: [
          for (final d in s.data?.docs ?? [])
            _tile(
                '${d['diamonds']} diamonds = \$${d['diamonds'] ~/ 2000000}',
                '${side == 'to' ? 'Host ${d['fromId']}: ${d['method']} ${d['account']}\n' : ''}${d['paid'] ? 'Paid' : side == 'to' ? 'Pending (tap when paid)' : 'Pending'}',
                side == 'to' && !d['paid'] ? () => d.reference.update({'paid': true}) : null),
          if (s.hasData && s.data!.docs.isEmpty && side == 'from')
            const Padding(padding: EdgeInsets.all(30), child: Text('No data')),
        ]),
      );
  @override
  Widget build(BuildContext context) => _page('Diamond Details', [
        _seg(['All', 'Transfer'], tab, (i) => setState(() => tab = i)),
        _records('from'),
        if (tab == 0) _records('to'),
      ]);
}

class _WalletPage extends StatelessWidget {
  const _WalletPage();
  void _sheet(BuildContext context, String kind) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1FFEB),
      builder: (_) => _Sheet(kind));
  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _users.doc(_uid).snapshots(),
        builder: (context, s) {
          final m = s.data?.data() ?? {};
          return _page('Wallet', [
            _card(hero: true, [_head('My diamonds'), _big(_n(m['diamonds']))]),
            _card([
              _menu('Details', () => _go(context, const _DetailsPage())),
              _menu('Transfer record', () => _go(context, const _DetailsPage(1))),
            ]),
            _card([
              _head('Wallet actions'),
              _menu('Transfer', () => _sheet(context, 'transfer')),
              _menu('Exchange Gold Coins', () => _sheet(context, 'exchange')),
              _menu('Withdraw', () => _sheet(context, 'withdraw')),
              if (m['isCoinSeller'] == true)
                _menu('Seller: exchange ${_n(m['sellerDiamonds'])} diamonds', () => _sheet(context, 'seller')),
            ]),
          ]);
        },
      );
}

class _Sheet extends StatefulWidget {
  final String kind;
  const _Sheet(this.kind);
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  String? seller, method;
  int? millions;
  bool busy = false;
  String note = '';

  Future<void> _run(Future<void> Function() f, String ok) async {
    setState(() => busy = true);
    var msg = ok;
    try {
      await f();
    } catch (e) {
      msg = '$e';
    }
    if (mounted) setState(() { busy = false; note = msg; });
  }

  Future<void> _send() => _run(() async {
        if (seller == null || method == null || millions == null) throw 'Fill all fields';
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
            'method': method!.split(':').first,
            'account': method!.substring(method!.indexOf(':') + 1).trim(),
            'paid': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        });
      }, 'Transferred. The seller must pay within 20 minutes.');

  /// 2M diamonds = 1M coins
  Future<void> _exchange() => _run(() async {
        if (millions == null) throw 'Choose an amount';
        final amount = millions! * 1000000;
        await FirebaseFirestore.instance.runTransaction((tx) async {
          final me = (await tx.get(_users.doc(_uid))).data() ?? {};
          if (_n(me['diamonds']) < amount) throw 'Not enough diamonds';
          tx.update(_users.doc(_uid), {
            'diamonds': FieldValue.increment(-amount),
            'coins': FieldValue.increment(amount ~/ 2),
          });
        });
      }, 'Exchanged');

  /// Seller: 10M diamonds = 6M coins
  Future<void> _sellerExchange() => _run(() async {
        await FirebaseFirestore.instance.runTransaction((tx) async {
          final d = _n((await tx.get(_users.doc(_uid))).data()?['sellerDiamonds']);
          if (d < 10000000) throw 'Minimum 10M diamonds';
          tx.update(_users.doc(_uid), {
            'sellerDiamonds': 0,
            'sellerCoins': FieldValue.increment(d * 6 ~/ 10),
          });
        });
      }, 'Exchanged');

  DropdownButtonFormField<T> _drop<T>(String label, T? value, List<(T, String)> items, ValueChanged<T?> f) =>
      DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [for (final (v, t) in items) DropdownMenuItem(value: v, child: Text(t))],
          onChanged: f);

  @override
  Widget build(BuildContext context) {
    final k = widget.kind;
    final amount = _drop<int>('Amount', millions, [
      for (final x in [2, 10, 20, 40, 100, 200, 400])
        (x, k == 'exchange' ? '${x}M diamonds = ${x ~/ 2}M coins' : '${x}M diamonds = \$${x ~/ 2}')
    ], (v) => setState(() => millions = v));
    final methods = StreamBuilder(
        stream: _bank.snapshots(),
        builder: (_, s) => _drop<String>('Payment Method', method,
            [for (final a in _accounts(s.data?.data())) ('$a', '$a')],
            (v) => setState(() => method = v)));
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (k == 'transfer')
          StreamBuilder(
              stream: _users.where('isCoinSeller', isEqualTo: true).snapshots(),
              builder: (_, s) => _drop<String>('Transfer to (Coin Seller)', seller, [
                    for (final d in s.data?.docs ?? [])
                      if (d.id != _uid) (d.id, '${d.data()['name'] ?? 'Seller'} (${d.data()['displayId']})')
                  ], (v) => setState(() => seller = v))),
        if (k == 'transfer' || k == 'withdraw') methods,
        if (k != 'seller') amount,
        if (k == 'withdraw' && millions != null)
          Text('Exchange rate: 2,000,000 = \$1\nWithdrawal fee: 5%\nYou will receive: \$${(millions! / 2 * .95).toStringAsFixed(2)}'),
        const SizedBox(height: 12),
        if (note.isNotEmpty) Text(note, textAlign: TextAlign.center),
        if (k == 'transfer') _button('Transfer', busy ? null : _send),
        if (k == 'exchange') _button('Exchange', busy ? null : _exchange),
        if (k == 'seller') _button('Exchange to coins', busy ? null : _sellerExchange),
        if (k == 'withdraw') _button('Withdraw', () => setState(() => note = 'Withdraw is not active yet')),
      ]),
    );
  }
}

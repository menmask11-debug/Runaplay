import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Coins Seller اسکرین: وہ سارے یوزرز جنہیں ایڈمن نے Coin Seller (Recharge Agency)
/// بنایا ہے (users میں isCoinSeller == true)۔ جس کے sellerCoins زیادہ ہوں وہ سب سے اوپر۔
/// ہر سیلر صرف اپنا فون نمبر (sellerPhone) خود ایڈٹ کر سکتا ہے۔
///
/// تصویریں: coins_seller_bg.png (پوری اسکرین کی بیک گراؤنڈ، 720x1520)
///          seller_card_frame.png (ہر کارڈ کا سنہری فریم، 676x174)
const Color _gold = Color(0xFFFFC83D);
const Color _navy1 = Color(0xFF0B2A6B);

const Map<String, String> _flags = {
  'Pakistan': '🇵🇰',
  'India': '🇮🇳',
  'Bangladesh': '🇧🇩',
  'Philippines': '🇵🇭',
  'Malaysia': '🇲🇾',
  'Myanmar': '🇲🇲',
};

// واٹس ایپ طرز کا آئیکن (چھوٹی PNG، کوڈ کے اندر ہی)، کسی پیکیج کی ضرورت نہیں
final _waIcon = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAGAAAABgCAYAAADimHc4AAAOYklEQVR42u1de9BUZRn/PbvfRQwFAS8JgeKkgH3eNTIxzFLRKbNSZ7K8zWgWpanjDE5Nf+So1ZSOptFY2YxmKl4ibwkZfoaaCAKDqaR5BVFEQUGR79vd8+uP87x8D6/nnD3n2z27C+47c2b32z3fe57b+9ze530WaI/2aI/2aI/2aI/2aI/2aI+P25CtAUiSorBKCpjpLhFhmwGDJ3hB4QtEJBjkPAWdhzoP2wyoTnSISMX7rhvAJwGMBrA7gBEARgLo0lvKANYAeBfAGwBWAnhTRDbGMKTSKsyQFiB8IaT5ANFJ7gTgMABT9HVvALsB6E45bQnAagAvAFgI4FEAC0TkLfOMoqqp4GPJAJ/wJIcDmAbgG0r4XWL0e6CvcfhsXkneWAvgcQB3A7hPRNYYONBsRjRU1aj0ub/3JXkVyde55aiQLJEs6/uA6Ueg/1PWOSre92+R/B3Jg+2KcMzYlolvCX8AyVtI9hnClPUKUhLZXmnud/Pbz2aTPDwKxm1N6gv6fjeS15PsN4QoJRAxMJJcqrIaKua+cpU5S95nN5Hc04d3W5P6M0mu8iQ+SCBkJUGi+0l+qFdfFclPmsvCsI7k+Y1cDZIz8TtEpExyFICZAL5p3MZixPMrEUb0HQDLACwF8ByAFerhvAegX+/pADBMDfenAEwAsL9eu5q5nAEvRDy7rPMAwFwA54jIaw6HrVHyO/T18yRfrCLxZe/v/5G8muQxJEfWAMNwklNJ/pzkM1We6aumN0ge73DROGWrI/4ZRj2UYlRNYJC/h+SJJIf4LqsSocN5KzFX0dxX8OboJHksyds8+1OuIhAXGi9JWp3wYoh/kecS+sMy5A6Sh/hMrBVp5/I6mDzX90+G+VErs2LgvnyrYIIh/mVVEHOfLSJ5tCfpuSBpmGGdgskkez3Y4lTSzJZWRxGSH+Valg1iPyPZ1YwgyDHa/H2xelNxKsmprCstrq1I/NMTiO8kaQXJLxtp6orT241wkU18chjJ5xLslWPCxS3FBCdJupz7Y9SOQ+gJkmPTBm1NEKARJP8ewwSrjk6oV5wgtS5lfTscwBIAY9XXLkT413MBTBORgGQPgKMA9Ghq+X0AzwKYJyILHXJ+WjpvQRKRiuJ0E4DTvNjAxRHQGORAAK9pQjFotvTfHSM1Tp/O1fsmaO6lPyFy7SV5RDPyMmobRN//uQpO841hl2YS/ztVAF2k932F5AZPLZW8PE9gvJHpzdC1Xt7qgRjD7HC9pCkJPBP4jCK5xvOZrav5purVowxxS1WylmUz17n6vK5mrASSOxjDXIlIEG4kOb7hdstI/8wIogbGEE9RJN5JcPHisppuZUxqkjpyOPYooX3nwuHy14bC53SeRpOlBMCu0Pt/5blxaYebZ4HGFh1NULPOO5oeI0Du7yMbxgQjGbdFSL8DaJnmXoaSXJmQjkizEtzY1fO8Gs2EeRFMcO8fbghsxjjtrRJdiZH+qSY2YMbtxKgAqELyq00yyk7gJmli0cfZCcnnBrMKsnLM3f99AJ3qF4vJ5RcBzBaRXnXN9jTf1RKrFAAc1wxXW2ODDhF5FsCNCkslIja4IHf3TF93JLk6QrKdmtnP3Ht2Ss8njRp6VeuD0Gi/23hFY0h+4O1Du9cPSI7OqoqyrAC3tI5HuPNU8aRfAMwRkWUmelxdh4i7oFI2FsBRtoCrgasgAFAQkZUAZik+FYNbGcD2GNjxy4UBrhbnFAzUX/rjtx7Bn0a4bVhEfC1Plmd/t5kVbcr8mRG0c/ie7KmluqufYcanDzwV8TLJ7XSp2mjyERMb1DICNcifblbVgsHtqYj0OklucsnGtPAVMq6UyZo8s8bXcXu2iGwCUFQpdd//Wt/XKhUVNfyX6vzNKBtxuM3yVqZTQ90ApmahbVokHDGnRCwxN8cDFij1Hooicg+AW5V4/bUgr889neT+Wm3R6CIqR/A5+j7q+Ufm6f/PjVl6a7W2cwsPxakKkkNI/sP8b9SGTRo15b7vbVaiTl87Sb7kqWD3utipqno/tFtdQfswR5B5cXrP/P92JH8fo9uT/o5jwrlNDsz8TICD+z2tg0rlLhcyqJ/d9LKfuSW5NG4+ESFJEZFNInKObsT8BWEdv53rbYSl5JIC5gqAq0lObIIqcvAtjvicAHZUlzkVfTsyPHAMwgMRQcTEz1bxo+mOGYlIL4BekjsooMMAfAjgVQDrAPwHwER9TjEGHlG/+3aSkwFsIllo8M7U8ogYx8E8LoJBNccBu3tSb///tYjvPsIE3Y4sqnHeICLPiMjjIrJERNaqhzEj5SooI9zSvNkFSg2KkB2TV3gBqsV/TNoANIsKGpnAgDXVGGBzK+ohiakDcqF+UUTuVY+qWCWH1KFM+DrJmVq/WWhgfLDWeHU+3qnLKbMAOyLGJSshPJuVNbyniATKEHeAzqmq6QA+SMFUx4TzSF7n5srZJjh41iMsJkhDq7owoDshQOqvB2Ym5/IKgItSrALLhOkkbyc5xGUwc14BJb2iRlceDGh0+vcGjTgdgdMw4RQAj1jvKEeVlObMcl0ZUEqYo7Pehk4Jdw6A/yqB066EQwH8m+RZRiXlUXVXjPHSkmhVEwPeiTHOXepK1jv9CxFZD+BrCAuhiinySY5RwwDcSPI+kj0iUrYeWJ3igB0ADE0w0HVjgDM662L8XgAYldbtysIE9YqWAzjJSFWQQjKpjDgBwEKS15Ac7zwwF0HXWFQ1wuh6f451eayAVQkMGFtvBnj24GEA3zJ6N0ghpc6AdwM4H8AyPRPwBQ3aysoQZmSCu3c0ttyYsd+tSOuWZ1kBK1XHFiImnpijUS4rE+4EcKqBIc0+s10NnwBwJoBeAEtJXqHHl4YrE4oZGTAhRWBa12TcEC0xiUrGzYlLxtURDlce8iWS7w5irzmIqdxeTfInOndXBjhujknGbSC5S9pkXNZ09LyYdPQaze3kumFukO8huTzFGWOmOE9MPcB3oM12xgmjO4ZF8vmYdPSyLDTIuiO2yFt2Th+PAnBQ3rGF8+1F5GkAhwO4Uz0fQbbSl4L+X4fCPwnAEyTPcxtJ8SAIETYPGY+BI6/WHi5RldZRTwY4gs9PMMTT8jDEMYa5qMm7kxHW42w0RjdrRtRVXXQCmElyegITHL2OSYjS5+ex9J0dGKkbDlGb8st1p8juiOWWofQ2/vcl+WCNm/4VYyMmR6kj87zHIlSxKxrYKxd7aHaC7o/oteCYcHSjDy3YpU7yNC0nDwZZDukI+phPRJOx3S+hJHNhbhUbxgCeGVGk6phxp8esq3TVSM7GueBtfS6qQ0HwQZ7UO5yui/DA3PsZvlDkoYZGaFOLqNLEfpL7KEF69PNZuQH1UZVU1Nqlt2LO/aYZjpiXmojZSf/OqoKDCNz7TLeV+lfGuWBFRNYCuMOkom1auhPATzWXM12N28kkZ7iAKl/7LBUAewHY2fNQBjMmGQekoN7PJQj3fP2yTCAsy3xZaRTkttT1db+IY0mBCXZO0PPAVqKOreZn18lGTalB+q1q/ZvO16nSv4cW4MaVp38xT/yiEL0v4djRJs9LCrSkcVxeEbMRjp6MnbTiVNCNOp+ryJ6dcEBjQcPKJQ0DDs1Q8+nueVLri+ruJRkbNdSUz9diA35k5jytyhGlaQ2R/ggm3JJwqjwOsT/mZZQNXLfHtCXL0uxvos41Xp2OONfzoYYS3/OJx5Bcn6GroSPID/JggmHAEYM8GOLuv9e4tE9GSL/tY/cZvxNko1fBDzMgazsX5nIa3sD1B31mXwbjG6ihnaBz3BqDW8nvI4RmDIPsPzOcA3Z6eZV2UKyr8TLxwHYkHzIES2oQ2G/en6jz/KZKB4Cl2umleU2cPFW0MoPnUTZ9IYr1boJkjOf2pudDVENYC+sbJI+rQnx7Qn5S3nsgaZHt1NcLMupdd9+1OdkDmxQ8SVfDxgg4XtLD5DtVUTv2sPm3GxHdZ/W/52RsR2CRPCMvJngJtT1IHqfNBE8l+VmSQ813C1IQ/4pWIn7RRMaDCXzckt6UZkeqFjiTVAXJs/SQSTXi32DyQ9IKDHAZ0utrOA/sjPKLmujLpcDWbCV2m88mkryrSgtLR/xZTe0PlGDodoo4OTnY6PN+I7GdtW7omArsDs8mjCb5C9O/qFzlyNQNpkVPa3RMNNL/vUHo/iQmXBmjQvymreJdfvPWYsQ8B5O81qibNI1bL897d68WF7Sg/nCavEuQImK2OaMZJA+qpVmTMqOH5IUk/5XQtDuqMd8GkqebeXIhvgwWMd24ngrgYXz02BK9q+B97xp7RE7vwfUiwmqMJQibd7+O8EDI+xgoVywirNUcibBibQKAAwAcAmAfb76kxuEOpqcAnC0iy/Ju3l0rA2Yh7I9QwkAVWiFmI6QPwCtKoKEY6GQexYhArzhXrw/hAY6yYcBQxJ9hKGOgXDHqWW5zqgTglwAuE5G+RnROl8GoHi2c3R3A8whL/qII9DKAZxAeVnPSu0J3rC7HQGMLmhUkCcxw8BaqwF3BQBmNu1ciVlmALVvlPwjgxyKy2OKJVhvG+F6juvJ9rUS4g+SlJKdpUFOoMs/R5uA3U+RsGLH7luVnTAKThrDjUdcMKm99X+9k19m69Tgujti+92KNt7nnSN1XWB9hJEvM/gM+UQT3PZ0Ptdfpsb5T0Wh61jMB5gxbqp8S1Ps3/7qdbleepNehAIbEqA2mwClKTZVUHc4GcJeIvGDimUIju/TWhQHGz67pdxvdPN4Pue0J4AiEjS8ORtj6bHjGqTeo0V+MsFxwvog87+WwpFmEr/sKqFNSL/JnBknujPC3YcYiPAQ9Uq9O4+W8jfBkyiqEp+5XiMibEdG7W3ktYWBb9cc8N7uytbqBRjUGrejVbIs/Z7vZXmwNP2fbHu3RHu3RHu3RHu3RHu3RHh+/8X9uCazzEQXEyQAAAABJRU5ErkJggg==');

String _s(dynamic v) => (v ?? '').toString().trim();

String _fmtCoins(int n) {
  if (n >= 1000000000) return '${(n / 1000000000).toStringAsFixed(2)}B';
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(2)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(2)}K';
  return '$n';
}

/// lastSeen کے حساب سے حالت: 3 منٹ تک Online، 24 گھنٹے تک Recently Active، ورنہ Offline
String _statusOf(dynamic lastSeen) {
  if (lastSeen is! Timestamp) return 'offline';
  final mins = DateTime.now().difference(lastSeen.toDate()).inMinutes;
  if (mins <= 3) return 'online';
  if (mins <= 24 * 60) return 'recent';
  return 'offline';
}

class CoinsSellerScreen extends StatelessWidget {
  const CoinsSellerScreen({super.key});

  Future<void> _editPhone(BuildContext context, String uid, String current) async {
    final ctrl = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _navy1,
        title: const Text('Edit WhatsApp Number',
            style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          style: const TextStyle(color: Colors.white),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
            LengthLimitingTextInputFormatter(20),
          ],
          decoration: const InputDecoration(
            hintText: '+92 3XXXXXXXXX',
            hintStyle: TextStyle(color: Colors.white54),
            enabledBorder:
                UnderlineInputBorder(borderSide: BorderSide(color: _gold)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Save', style: TextStyle(color: _gold))),
        ],
      ),
    );
    if (result == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({'sellerPhone': result}, SetOptions(merge: true));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    final q = FirebaseFirestore.instance
        .collection('users')
        .where('isCoinSeller', isEqualTo: true);
    final screenW = MediaQuery.of(context).size.width;
    // بیک گراؤنڈ میں تخت والی تصویر کی اونچائی تقریباً 690/720 چوڑائی ہے،
    // لسٹ اس کے نیچے سے شروع ہوتی ہے
    final listTop = screenW * 690 / 720;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xFF0E1A2E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Colors.white,
        title: const Text('Coins Seller',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
                shadows: [Shadow(blurRadius: 6, color: Colors.black54)])),
      ),
      body: Stack(
        children: [
          // پوری اسکرین کی بیک گراؤنڈ تصویر
          Positioned.fill(
            child: Align(
              alignment: Alignment.topCenter,
              child: Image.asset(
                'coins_seller_bg.png',
                width: double.infinity,
                fit: BoxFit.fitWidth,
                alignment: Alignment.topCenter,
              ),
            ),
          ),
          Positioned.fill(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: q.snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                      child: Text('${snap.error}',
                          style: const TextStyle(color: Colors.white70)));
                }
                if (!snap.hasData) {
                  return const Center(
                      child: CircularProgressIndicator(color: _gold));
                }
                // زیادہ sellerCoins والا سب سے اوپر
                final docs = snap.data!.docs.toList()
                  ..sort((a, b) {
                    final ca = ((a.data()['sellerCoins'] ?? 0) as num).toInt();
                    final cb = ((b.data()['sellerCoins'] ?? 0) as num).toInt();
                    return cb.compareTo(ca);
                  });
                if (docs.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.only(top: listTop),
                    child: const Align(
                      alignment: Alignment.topCenter,
                      child: Text('No coin sellers yet',
                          style: TextStyle(color: Colors.white70)),
                    ),
                  );
                }
                return ListView.builder(
                  padding: EdgeInsets.fromLTRB(10, listTop, 10, 24),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final d = docs[i].data();
                    final uid = docs[i].id;
                    final name = _s(d['name']).isNotEmpty
                        ? _s(d['name'])
                        : (_s(d['displayName']).isNotEmpty
                            ? _s(d['displayName'])
                            : 'User');
                    final photo = _s(d['photoUrl']).isNotEmpty
                        ? _s(d['photoUrl'])
                        : _s(d['photoURL']);
                    final phone = _s(d['sellerPhone']);
                    return _SellerCard(
                      name: name,
                      photo: photo,
                      displayId: _s(d['displayId']),
                      flag: _flags[_s(d['country'])] ?? '🌍',
                      phone: phone,
                      coins: ((d['sellerCoins'] ?? 0) as num).toInt(),
                      status: _statusOf(d['lastSeen']),
                      canEdit: uid == myUid,
                      onEdit: () => _editPhone(context, uid, phone),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SellerCard extends StatelessWidget {
  final String name, photo, displayId, flag, phone;
  final int coins;
  final String status;
  final bool canEdit;
  final VoidCallback onEdit;

  const _SellerCard({
    required this.name,
    required this.photo,
    required this.displayId,
    required this.flag,
    required this.phone,
    required this.coins,
    required this.status,
    required this.canEdit,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photo.startsWith('http');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      child: Stack(
        children: [
          // سنہری فریم (کونے اپنی جگہ، بیچ کا حصہ کھنچتا ہے)
          Positioned.fill(
            child: Image.asset(
              'seller_card_frame.png',
              scale: 2.0,
              fit: BoxFit.fill,
              centerSlice: const Rect.fromLTRB(44, 44, 632, 130),
              filterQuality: FilterQuality.high,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 29,
                  backgroundColor: _gold,
                  child: CircleAvatar(
                    radius: 26,
                    backgroundColor: Colors.grey.shade800,
                    backgroundImage: hasPhoto ? NetworkImage(photo) : null,
                    child: hasPhoto
                        ? null
                        : const Icon(Icons.person, color: Colors.white70),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold)),
                        ),
                        const SizedBox(width: 4),
                        Text(flag),
                      ]),
                      const SizedBox(height: 3),
                      Row(children: [
                        // سنہری ID بیج
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Color(0xFFFFE27A), Color(0xFFE09A12)]),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text('ID',
                              style: TextStyle(
                                  color: Color(0xFF5A3A00),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 6),
                        Text('ID:$displayId',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 14)),
                      ]),
                      const SizedBox(height: 2),
                      // پورا نمبر ہمیشہ دکھے: جگہ کم ہو تو لکھائی خود چھوٹی ہو جاتی ہے،
                      // کٹتی نہیں
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Image.memory(_waIcon,
                              width: 18, height: 18, gaplessPlayback: true),
                          const SizedBox(width: 6),
                          Text(phone.isEmpty ? 'No number yet' : phone,
                              softWrap: false,
                              style: TextStyle(
                                  fontSize: 14,
                                  color: phone.isEmpty
                                      ? Colors.white38
                                      : Colors.white)),
                          if (canEdit)
                            GestureDetector(
                              onTap: onEdit,
                              child: const Padding(
                                padding: EdgeInsets.only(left: 8),
                                child:
                                    Icon(Icons.edit, size: 18, color: _gold),
                              ),
                            ),
                        ]),
                      ),
                    ],
                  ),
                ),
                // ایپ کا اپنا کوائن آئیکن (coin.png) اور اس کے نیچے حالت
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('coin.png', width: 22, height: 22),
                      const SizedBox(width: 3),
                      Text(_fmtCoins(coins),
                          style: const TextStyle(
                              color: _gold,
                              fontSize: 17,
                              fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: status == 'online'
                                ? Colors.greenAccent
                                : status == 'recent'
                                    ? Colors.orangeAccent
                                    : Colors.white54,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          status == 'online'
                              ? 'Online'
                              : status == 'recent'
                                  ? 'Recently Active'
                                  : 'Offline',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11),
                        ),
                      ]),
                    ),
                  ],
                ),
                const Icon(Icons.chevron_right, color: _gold, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

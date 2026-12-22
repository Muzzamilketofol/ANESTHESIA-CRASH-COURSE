import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'cache_service.dart';
import 'learning.dart';
import 'portal.dart';
import 'quiz/quiz_helpers.dart';

class PortalAdmin extends StatefulWidget {
  const PortalAdmin({super.key});
  @override
  State<PortalAdmin> createState() => _Console();
}

class _Console extends State<PortalAdmin> {
  final db = FirebaseFirestore.instance;
  late final uid = FirebaseAuth.instance.currentUser!.uid;
  late final role = db
      .collection('admin_users')
      .doc(uid)
      .snapshots(includeMetadataChanges: true);
  late final users = db.collection('users').snapshots();
  late final rights = grants.snapshots();
  late final reports = db
      .collection('reported_errors')
      .where('status', isEqualTo: 'pending')
      .snapshots();
  String query = '', search = '';
  bool busy = false;
  Future<void> toggle(String id, bool active) async {
    final action = active ? 'Suspend' : 'Approve';
    if (await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text('$action study access?'),
                content: Text('Firebase UID\n$id'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(action),
                  ),
                ],
              ),
            ) !=
            true ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await grants.doc(id).set({
        'approved': !active,
        'changedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Access change failed.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit(RowData q, [String? report]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _Editor(q, report)),
    );
    if (mounted) setState(() {});
  }

  Widget filter(String hint, ValueChanged<String> change) => Padding(
    padding: const EdgeInsets.all(12),
    child: TextField(
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: hint,
      ),
      onChanged: (s) => change(normalized(s)),
    ),
  );
  Widget list(
    Stream<QuerySnapshot<RowData>> source,
    Widget Function(List<QueryDocumentSnapshot<RowData>>) render,
  ) => StreamBuilder(
    stream: source,
    builder: (_, s) {
      if (s.hasError) {
        return const Center(child: Text('Access unavailable. Sign in again.'));
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      return render(s.data!.docs);
    },
  );
  Widget accounts() => list(
    users,
    (rows) => list(rights, (docs) {
      final approved = {
        for (final d in docs)
          if (d.data()['approved'] == true) d.id,
      };
      final members = rows.where((d) => d.data()['isGuest'] != true).toList();
      final today = DateTime.now().toUtc().add(const Duration(hours: 5));
      final recent = members.where((d) {
        final t = d.data()['lastStudyOpen'];
        return t is Timestamp &&
            DateUtils.isSameDay(
              today,
              t.toDate().toUtc().add(const Duration(hours: 5)),
            );
      }).length;
      final shown = members
          .where(
            (d) => normalized('${d.id} ${d.data()['email']}').contains(search),
          )
          .toList();
      return Column(
        children: [
          filter('Email or Firebase UID', (v) => setState(() => search = v)),
          Text('${members.length} accounts · ${approved.length} grants'),
          Text('$recent opened the library today (PKT)'),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Verify the UID in Firebase before granting access. Profile emails are self-reported.',
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) {
                final d = shown[i], active = approved.contains(d.id);
                return ListTile(
                  title: Text('${d.data()['email'] ?? 'Account'}'),
                  subtitle: SelectableText(
                    d.data()['lastStudyOpen'] is Timestamp
                        ? "${d.id}\nLast open · ${(d.data()['lastStudyOpen'] as Timestamp).toDate().toUtc().add(const Duration(hours: 5)).toString().substring(0, 16)} PKT"
                        : d.id,
                  ),
                  trailing: d.id == uid
                      ? const Text('You')
                      : TextButton(
                          onPressed: busy ? null : () => toggle(d.id, active),
                          child: Text(active ? 'Suspend' : 'Approve'),
                        ),
                );
              },
            ),
          ),
        ],
      );
    }),
  );
  Widget questions() {
    final bank = CacheService.bank;
    final rows = bank.items.entries
        .where(
          (e) => normalized('${e.key} ${bank.search[e.key]}').contains(query),
        )
        .toList();
    return Column(
      children: [
        filter(
          'Find a question, ID or chapter',
          (v) => setState(() => query = v),
        ),
        Text('${rows.length} of ${bank.items.length} questions'),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final q = rows[i].value;
              return ListTile(
                title: Text(
                  stem(q),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${q['volumeId']} · ${q['id']}'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => edit(q),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget queue() => list(
    reports,
    (docs) => Column(
      children: [
        const SizedBox(height: 16),
        Text('${docs.length} open reports'),
        Expanded(
          child: ListView.builder(
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final d = docs[i], r = d.data();
              final q = CacheService
                  .bank
                  .items[jsonEncode([r['bookId'], r['questionId']])];
              return ListTile(
                title: Text('${r['reportNote']}'),
                subtitle: Text('${r['question']}'),
                trailing: q == null
                    ? const Text('Unmatched')
                    : const Icon(Icons.edit_outlined),
                onTap: q == null ? null : () => edit(q, d.id),
              );
            },
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: role,
    builder: (_, s) {
      if (s.hasError ||
          s.data?.exists != true ||
          s.data!.metadata.isFromCache) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Checking administrator access…')),
        );
      }
      return DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Admin console'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Access'),
                Tab(text: 'MCQs'),
                Tab(text: 'Reports'),
              ],
            ),
          ),
          body: TabBarView(children: [accounts(), questions(), queue()]),
        ),
      );
    },
  );
}

class _Editor extends StatefulWidget {
  final RowData q;
  final String? report;
  const _Editor(this.q, this.report);
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final q = widget.q;
  late final options = QuizHelpers.extractOptions(q);
  late int answer = options.indexOf(
    QuizHelpers.getFullCorrectAnswer(q, options),
  );
  late final question = TextEditingController(text: stem(q));
  late final explanation = TextEditingController(
    text: q['explanation']?.toString(),
  );
  late final choices = options
      .map((o) => TextEditingController(text: o))
      .toList();
  bool busy = false;
  String message = '';
  @override
  void dispose() {
    for (final c in [question, explanation, ...choices]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> publish() async {
    final opts = choices.map((c) => c.text.trim()).toList();
    if (answer < 0 ||
        opts.contains('') ||
        opts.map(normalized).toSet().length != opts.length) {
      setState(() => message = 'Choose one answer and enter distinct options.');
      return;
    }
    final patch = {
      'question': question.text.trim(),
      'options': opts,
      'correctAnswer': opts[answer],
      'explanation': explanation.text.trim(),
    };
    if (!eligible({...q, ...patch})) {
      setState(() => message = 'Check the stem and answer.');
      return;
    }
    setState(() => busy = true);
    try {
      final db = FirebaseFirestore.instance;
      final ref = edits.doc(base64Url.encode(utf8.encode(questionId(q))));
      await db.runTransaction((tx) async {
        final prior = await tx.get(ref);
        if (prior.data()?['version'] != q['editVersion']) {
          throw StateError('Changed');
        }
        final version = (q['editVersion'] ?? 0) + 1;
        tx.set(ref, {
          'volume': q['volumeId'],
          'id': q['id'],
          'patch': {...patch, 'editVersion': version},
          'version': version,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (widget.report != null) {
          tx.update(db.collection('reported_errors').doc(widget.report), {
            'status': 'resolved',
          });
        }
      });
      await CacheService.reloadEdits();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          message = 'Could not confirm publication. Reload before retrying.';
          busy = false;
        });
      }
    }
  }

  Widget field(TextEditingController c, String label) => TextField(
    controller: c,
    enabled: !busy,
    maxLines: null,
    decoration: InputDecoration(labelText: label),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${q['volumeId']} · ${q['id']}')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        field(question, 'Question'),
        if (figure(q).startsWith('data:image/'))
          Image.memory(base64Decode(figure(q).split(',').last)),
        const SizedBox(height: 16),
        const Text('Select the correct answer'),
        for (int i = 0; i < choices.length; i++)
          Row(
            children: [
              IconButton(
                onPressed: busy ? null : () => setState(() => answer = i),
                tooltip: 'Mark option ${i + 1} correct',
                icon: Icon(
                  answer == i
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
              ),
              Expanded(child: field(choices[i], 'Option ${i + 1}')),
            ],
          ),
        field(explanation, 'Explanation'),
        Text(message),
        FilledButton(
          onPressed: busy ? null : publish,
          child: Text(
            widget.report == null
                ? 'Publish correction'
                : 'Publish and resolve report',
          ),
        ),
      ],
    ),
  );
}

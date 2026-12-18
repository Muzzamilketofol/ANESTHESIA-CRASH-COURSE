import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'diagnostics_tab.dart';
import 'stub_downloader.dart' if (dart.library.html) 'web_downloader.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, dynamic>> _stagedCorrections = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
  }

  void _addStagedCorrection(Map<String, dynamic> correction) {
    setState(() {
      _stagedCorrections.add(correction);
    });
    _tabController.animateTo(5);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Correction staged! Go to Corrections tab to submit.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Console'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: [
            const Tab(icon: Icon(Icons.dashboard_rounded), text: 'Dashboard'),
            const Tab(icon: Icon(Icons.people_rounded), text: 'Users'),
            const Tab(icon: Icon(Icons.library_books_rounded), text: 'Library'),
            const Tab(icon: Icon(Icons.report_problem_rounded), text: 'Reports'),
            const Tab(icon: Icon(Icons.radar_rounded), text: 'Diagnostics'),
            Tab(
              icon: Badge(
                isLabelVisible: _stagedCorrections.isNotEmpty,
                label: Text('${_stagedCorrections.length}'),
                child: const Icon(Icons.edit_note_rounded),
              ), 
              text: 'Corrections'
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const _DashboardTab(),
          const _UsersTab(),
          const _LibraryTab(),
          _ReportsTab(onStageCorrection: _addStagedCorrection),
          DiagnosticsTab(onStageCorrection: _addStagedCorrection),
          _CorrectionsTab(
            stagedCorrections: _stagedCorrections,
            onClear: () => setState(() => _stagedCorrections.clear()),
            onRemove: (index) => setState(() => _stagedCorrections.removeAt(index)),
          ),
        ],
      ),
    );
  }
}

// ================= DASHBOARD TAB =================
class _DashboardTab extends StatelessWidget {
  const _DashboardTab();

  void _addAnnouncement(BuildContext context) {
    final TextEditingController controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Announcement'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Enter announcement message...'),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                await FirebaseFirestore.instance.collection('global_announcements').add({
                  'message': controller.text.trim(),
                  'timestamp': FieldValue.serverTimestamp(),
                  'isActive': true,
                });
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('Post'),
          ),
        ],
      ),
    );
  }

  void _toggleAnnouncement(String id, bool currentStatus) {
    FirebaseFirestore.instance.collection('global_announcements').doc(id).update({'isActive': !currentStatus});
  }

  void _deleteAnnouncement(String id) {
    FirebaseFirestore.instance.collection('global_announcements').doc(id).delete();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Analytics Overview', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _StatCard(
                title: 'Users', 
                fetchCount: () async => (await FirebaseFirestore.instance.collection('users').count().get()).count ?? 0, 
                icon: Icons.people,
              )),
              const SizedBox(width: 16),
              Expanded(child: _StatCard(
                title: 'Reports', 
                fetchCount: () async => (await FirebaseFirestore.instance.collection('reported_errors').where('status', isEqualTo: 'pending').count().get()).count ?? 0, 
                icon: Icons.warning,
              )),
              const SizedBox(width: 16),
              Expanded(child: _StatCard(
                title: 'Volumes', 
                fetchCount: () async => (await FirebaseFirestore.instance.collection('mcq_volumes').count().get()).count ?? 0, 
                icon: Icons.library_books,
              )),
            ],
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Global Announcements', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ElevatedButton.icon(onPressed: () => _addAnnouncement(context), icon: const Icon(Icons.add), label: const Text('New Announcement')),
            ],
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('global_announcements').orderBy('timestamp', descending: true).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const CircularProgressIndicator();
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) return const Text('No announcements active.', style: TextStyle(color: Colors.grey));
              
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  var doc = docs[index];
                  bool isActive = doc['isActive'] ?? false;
                  return Card(
                    child: ListTile(
                      title: Text(doc['message'] ?? ''),
                      subtitle: Text(isActive ? 'Active' : 'Inactive', style: TextStyle(color: isActive ? Colors.green : Colors.grey)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(value: isActive, onChanged: (v) => _toggleAnnouncement(doc.id, isActive)),
                          IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteAnnouncement(doc.id)),
                        ],
                      ),
                    ),
                  );
                },
              );
            }
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatefulWidget {
  final String title;
  final Future<int> Function() fetchCount;
  final IconData icon;

  const _StatCard({required this.title, required this.fetchCount, required this.icon});

  @override
  State<_StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<_StatCard> {
  late Future<int> _countFuture;

  @override
  void initState() {
    super.initState();
    _countFuture = widget.fetchCount();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: FutureBuilder<int>(
          future: _countFuture,
          builder: (context, snapshot) {
            String count = snapshot.hasData ? snapshot.data!.toString() : '...';
            return Column(
              children: [
                Icon(widget.icon, size: 36, color: Theme.of(context).primaryColor),
                const SizedBox(height: 12),
                Text(count, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                Text(widget.title, style: const TextStyle(color: Colors.grey)),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ================= USERS TAB =================
class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  bool _autoApproveUsers = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    var snap = await FirebaseFirestore.instance.collection('config').doc('settings').get();
    if (snap.exists && mounted) {
      setState(() => _autoApproveUsers = snap.data()?['auto_approve'] == true);
    }
  }

  Future<void> _toggleAutoApprove(bool val) async {
    setState(() => _autoApproveUsers = val);
    await FirebaseFirestore.instance.collection('config').doc('settings').set({'auto_approve': val}, SetOptions(merge: true));
  }

  Future<void> _toggleUserStatus(String uid, bool currentPremium) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).set({'hasManualPremium': !currentPremium, 'status': !currentPremium ? 'approved' : 'pending'}, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search by UID or Email...',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                ),
              ),
              const SizedBox(width: 16),
              const Text('Auto-Approve Users', style: TextStyle(fontWeight: FontWeight.bold)),
              Switch(value: _autoApproveUsers, onChanged: _toggleAutoApprove),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              
              var users = snapshot.data!.docs.where((doc) {
                if (_searchQuery.isEmpty) return true;
                final data = doc.data() as Map<String, dynamic>;
                final email = (data['email'] ?? '').toString().toLowerCase();
                final uid = doc.id.toLowerCase();
                return email.contains(_searchQuery) || uid.contains(_searchQuery);
              }).toList();

              if (users.isEmpty) return const Center(child: Text('No users found.'));

              return ListView.separated(
                itemCount: users.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  var doc = users[index];
                  var data = doc.data() as Map<String, dynamic>;
                  bool isPremium = data['hasManualPremium'] == true || data['status'] == 'approved';

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isPremium ? Colors.green.withOpacity(0.2) : Colors.orange.withOpacity(0.2),
                      child: Icon(Icons.person, color: isPremium ? Colors.green : Colors.orange),
                    ),
                    title: Text(data['email'] ?? doc.id, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('UID: ${doc.id}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Premium'),
                        Switch(value: isPremium, onChanged: (val) => _toggleUserStatus(doc.id, isPremium)),
                      ],
                    ),
                  );
                },
              );
            }
          ),
        ),
      ],
    );
  }
}

// ================= LIBRARY TAB =================
class _LibraryTab extends StatefulWidget {
  const _LibraryTab();

  @override
  State<_LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<_LibraryTab> {
  bool _isUploading = false;
  String _uploadProgress = '';
  bool _isGeneratingBundle = false;
  String _bundleProgress = '';

  Future<void> _uploadDatabase() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
      if (result != null && result.files.single.bytes != null) {
        setState(() { _isUploading = true; _uploadProgress = 'Parsing JSON...'; });
        String jsonString = utf8.decode(result.files.single.bytes!);
        List<dynamic> jsonData = jsonDecode(jsonString);

        if (!mounted) return;
        
        TextEditingController volumeIdController = TextEditingController();
        bool? confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Confirm Upload'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Found ${jsonData.length} questions. Enter Volume ID (e.g., Book_1):'),
                const SizedBox(height: 16),
                TextField(controller: volumeIdController, decoration: const InputDecoration(border: OutlineInputBorder())),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Upload')),
            ],
          ),
        );

        if (confirm == true && volumeIdController.text.isNotEmpty) {
          String volumeId = volumeIdController.text.trim();
          var collectionRef = FirebaseFirestore.instance.collection('mcq_volumes').doc(volumeId).collection('questions');
          
          setState(() => _uploadProgress = 'Uploading to $volumeId...');
          
          WriteBatch batch = FirebaseFirestore.instance.batch();
          int count = 0;
          for (var q in jsonData) {
            batch.set(collectionRef.doc(), q);
            count++;
            if (count % 400 == 0) {
              await batch.commit();
              batch = FirebaseFirestore.instance.batch();
              setState(() => _uploadProgress = 'Uploaded $count / ${jsonData.length}');
            }
          }
          if (count % 400 != 0) await batch.commit();

          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Upload Complete!'), backgroundColor: Colors.green));
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() { _isUploading = false; _uploadProgress = ''; });
    }
  }

  Future<void> _generateWebBundle() async {
    setState(() { _isGeneratingBundle = true; _bundleProgress = 'Fetching volumes...'; });
    try {
      final volumesSnap = await FirebaseFirestore.instance.collection('mcq_volumes').get();
      Map<String, List<Map<String, dynamic>>> bundle = {};
      
      int currentVol = 0;
      for (var vol in volumesSnap.docs) {
        currentVol++;
        setState(() => _bundleProgress = 'Fetching $currentVol/${volumesSnap.docs.length}: ${vol.id}...');
        final qSnap = await FirebaseFirestore.instance.collection('mcq_volumes').doc(vol.id).collection('questions').get();
        bundle[vol.id] = qSnap.docs.map((e) {
          var data = e.data();
          data['id'] = e.id;
          return data;
        }).toList();
      }
      
      setState(() => _bundleProgress = 'Generating JSON...');
      String jsonString = jsonEncode(bundle);
      downloadStringAsFile(jsonString, 'database_bundle.json');
      
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bundle Downloaded!'), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() { _isGeneratingBundle = false; _bundleProgress = ''; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_upload_rounded, size: 48, color: Colors.green),
                      const SizedBox(height: 16),
                      const Text('Upload JSON Database', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 24),
                      if (_isUploading) ...[
                        const CircularProgressIndicator(),
                        const SizedBox(height: 8),
                        Text(_uploadProgress),
                      ] else 
                        ElevatedButton.icon(onPressed: _uploadDatabase, icon: const Icon(Icons.upload), label: const Text('Upload')),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    children: [
                      const Icon(Icons.download_for_offline_rounded, size: 48, color: Colors.orange),
                      const SizedBox(height: 16),
                      const Text('Generate Web Bundle', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 24),
                      if (_isGeneratingBundle) ...[
                        const CircularProgressIndicator(),
                        const SizedBox(height: 8),
                        Text(_bundleProgress),
                      ] else 
                        ElevatedButton.icon(onPressed: _generateWebBundle, icon: const Icon(Icons.download), label: const Text('Generate')),
                    ],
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

// ================= REPORTS TAB =================
class _ReportsTab extends StatefulWidget {
  final Function(Map<String, dynamic>) onStageCorrection;
  const _ReportsTab({required this.onStageCorrection});

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  String _filterStatus = 'pending';

  void _openCorrectionEditor(Map<String, dynamic> report, String reportId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _CorrectionEditorDialog(
        report: report,
        reportId: reportId,
        onStage: (correction) {
          Navigator.pop(context);
          widget.onStageCorrection(correction);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'pending', label: Text('Pending'), icon: Icon(Icons.warning)),
              ButtonSegment(value: 'resolved', label: Text('Resolved'), icon: Icon(Icons.check_circle)),
            ],
            selected: {_filterStatus},
            onSelectionChanged: (set) => setState(() => _filterStatus = set.first),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('reported_errors').where('status', isEqualTo: _filterStatus).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) return Center(child: Text('No $_filterStatus reports.'));

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  var doc = docs[index];
                  var data = doc.data() as Map<String, dynamic>;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                                child: Text('Book: ${data['bookId'] ?? data['book']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                              ),
                              const SizedBox(width: 8),
                              Text('Doc ID: ${data['questionId'] ?? 'Unknown'}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text('Reported Issue:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                          Text(data['reportNote'] ?? 'No note provided'),
                          const Divider(height: 24),
                          const Text('Question Text:', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(data['question'] ?? ''),
                          const SizedBox(height: 16),
                          if (_filterStatus == 'pending')
                            Align(
                              alignment: Alignment.centerRight,
                              child: ElevatedButton.icon(
                                onPressed: () => _openCorrectionEditor(data, doc.id),
                                icon: const Icon(Icons.edit),
                                label: const Text('Correct MCQ'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            }
          ),
        ),
      ],
    );
  }
}

// ================= CORRECTION EDITOR DIALOG =================
class _CorrectionEditorDialog extends StatefulWidget {
  final Map<String, dynamic> report;
  final String reportId;
  final Function(Map<String, dynamic>) onStage;

  const _CorrectionEditorDialog({required this.report, required this.reportId, required this.onStage});

  @override
  State<_CorrectionEditorDialog> createState() => _CorrectionEditorDialogState();
}

class _CorrectionEditorDialogState extends State<_CorrectionEditorDialog> {
  late TextEditingController _bookIdCtrl;
  late TextEditingController _questionIdCtrl;
  late TextEditingController _questionCtrl;
  late TextEditingController _optACtrl;
  late TextEditingController _optBCtrl;
  late TextEditingController _optCCtrl;
  late TextEditingController _optDCtrl;
  late TextEditingController _optECtrl;
  late TextEditingController _correctCtrl;
  late TextEditingController _expCtrl;
  bool _isLoading = true;

  int _correctIndex = 0;

  @override
  void initState() {
    super.initState();
    _bookIdCtrl = TextEditingController(text: widget.report['bookId']?.toString() ?? widget.report['book']?.toString() ?? '');
    _questionIdCtrl = TextEditingController(text: widget.report['questionId']?.toString() ?? '');
    _questionCtrl = TextEditingController(text: widget.report['question']?.toString() ?? '');
    _optACtrl = TextEditingController();
    _optBCtrl = TextEditingController();
    _optCCtrl = TextEditingController();
    _optDCtrl = TextEditingController();
    _optECtrl = TextEditingController();
    _correctCtrl = TextEditingController();
    _expCtrl = TextEditingController();

    if (widget.report['options'] != null) {
      List<String> rOpts = [];
      var ro = widget.report['options'];
      if (ro is Iterable) {
        for (var e in ro) { rOpts.add(e.toString()); }
      }
      if (rOpts.isNotEmpty) _optACtrl.text = rOpts[0];
      if (rOpts.length > 1) _optBCtrl.text = rOpts[1];
      if (rOpts.length > 2) _optCCtrl.text = rOpts[2];
      if (rOpts.length > 3) _optDCtrl.text = rOpts[3];
      if (rOpts.length > 4) _optECtrl.text = rOpts[4];

      String rAns = widget.report['correctAnswer']?.toString() ?? '';
      if (rAns.isNotEmpty && rOpts.contains(rAns)) {
        _correctIndex = rOpts.indexOf(rAns);
      }
    }
    
    _expCtrl.text = widget.report['explanation']?.toString() ?? '';

    _loadOriginalQuestion();
  }

  String _normalizeString(String input) {
    return input.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
  }

  Future<void> _loadOriginalQuestion() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      DocumentSnapshot? foundDoc;
      String bId = _bookIdCtrl.text.trim();
      String qId = _questionIdCtrl.text.trim();
      String reportQ = widget.report['question']?.toString() ?? '';
      String normReportQ = _normalizeString(reportQ);

      if (bId.isNotEmpty && qId.isNotEmpty) {
        foundDoc = await FirebaseFirestore.instance.collection('mcq_volumes').doc(bId).collection('questions').doc(qId).get();
      } 
      else if (bId.isNotEmpty && reportQ.isNotEmpty) {
        var query = await FirebaseFirestore.instance.collection('mcq_volumes').doc(bId).collection('questions').where('question', isEqualTo: reportQ).limit(1).get();
        if (query.docs.isNotEmpty) {
          foundDoc = query.docs.first;
        } else {
          var allQs = await FirebaseFirestore.instance.collection('mcq_volumes').doc(bId).collection('questions').get();
          for (var d in allQs.docs) {
             String dbQ = d.data()['question']?.toString() ?? '';
             String dbNorm = _normalizeString(dbQ);
             if (dbNorm.isNotEmpty && normReportQ.isNotEmpty && (dbNorm.contains(normReportQ) || normReportQ.contains(dbNorm))) {
                foundDoc = d;
                break;
             }
          }
        }
      }
      else if (reportQ.isNotEmpty) {
        var volumesSnap = await FirebaseFirestore.instance.collection('mcq_volumes').get();
        for (var vol in volumesSnap.docs) {
           var qSnap = await vol.reference.collection('questions').where('question', isEqualTo: reportQ).limit(1).get();
           if (qSnap.docs.isNotEmpty) {
               foundDoc = qSnap.docs.first;
               break;
           } else {
             var allQs = await vol.reference.collection('questions').get();
             for (var d in allQs.docs) {
                String dbQ = d.data()['question']?.toString() ?? '';
                String dbNorm = _normalizeString(dbQ);
                if (dbNorm.isNotEmpty && normReportQ.isNotEmpty && (dbNorm.contains(normReportQ) || normReportQ.contains(dbNorm))) {
                   foundDoc = d;
                   break;
                }
             }
           }
           if (foundDoc != null) break;
        }
      }

      if (foundDoc != null && foundDoc.exists) {
        var data = foundDoc.data() as Map<String, dynamic>;
        
        if (_bookIdCtrl.text.isEmpty) _bookIdCtrl.text = foundDoc.reference.parent.parent?.id ?? '';
        if (_questionIdCtrl.text.isEmpty) _questionIdCtrl.text = foundDoc.id;

        _questionCtrl.text = data['question']?.toString() ?? '';
        
        List<String> extractedOptions = [];
        var rawOptions = data['options'];
        if (rawOptions is Iterable) {
          for (var e in rawOptions) {
            if (e is Map && e.containsKey('text')) {
              extractedOptions.add(e['text'].toString());
            } else if (e is String) {
              extractedOptions.add(e);
            }
          }
        } else if (rawOptions is Map) {
          for (var key in rawOptions.keys) {
            extractedOptions.add(rawOptions[key].toString());
          }
        } else if (data['option_a'] != null) {
           extractedOptions.add(data['option_a'].toString());
           if (data['option_b'] != null) extractedOptions.add(data['option_b'].toString());
           if (data['option_c'] != null) extractedOptions.add(data['option_c'].toString());
           if (data['option_d'] != null) extractedOptions.add(data['option_d'].toString());
           if (data['option_e'] != null) extractedOptions.add(data['option_e'].toString());
        }

        _optACtrl.text = extractedOptions.isNotEmpty ? extractedOptions[0] : '';
        _optBCtrl.text = extractedOptions.length > 1 ? extractedOptions[1] : '';
        _optCCtrl.text = extractedOptions.length > 2 ? extractedOptions[2] : '';
        _optDCtrl.text = extractedOptions.length > 3 ? extractedOptions[3] : '';
        _optECtrl.text = extractedOptions.length > 4 ? extractedOptions[4] : '';

        String dbCorrect = data['correctAnswer']?.toString() ?? data['answer']?.toString() ?? data['correct_answer']?.toString() ?? '';
        _correctCtrl.text = dbCorrect;
        if (dbCorrect.isNotEmpty && extractedOptions.contains(dbCorrect)) {
           _correctIndex = extractedOptions.indexOf(dbCorrect);
        } else if (dbCorrect.isNotEmpty) {
           String lower = dbCorrect.toLowerCase().trim();
           if (lower == 'a' || lower == 'option_a') _correctIndex = 0;
           else if (lower == 'b' || lower == 'option_b') _correctIndex = 1;
           else if (lower == 'c' || lower == 'option_c') _correctIndex = 2;
           else if (lower == 'd' || lower == 'option_d') _correctIndex = 3;
           else if (lower == 'e' || lower == 'option_e') _correctIndex = 4;
        }

        _expCtrl.text = data['explanation']?.toString() ?? '';
      } else {
         if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not locate original question in database! Please enter IDs manually.')));
      }
    } catch (e) {
      debugPrint('Failed to load original question: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error finding question: $e')));
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Widget _buildOptionRow(String label, TextEditingController ctrl, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Radio<int>(
            value: index,
            groupValue: _correctIndex,
            onChanged: (v) {
              setState(() {
                _correctIndex = v!;
              });
            },
          ),
          Expanded(
            child: TextFormField(
              controller: ctrl,
              decoration: InputDecoration(labelText: 'Option $label', border: const OutlineInputBorder()),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Correct MCQ'),
      content: SizedBox(
        width: 800,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
          shrinkWrap: true,
          children: [
            Row(
              children: [
                Expanded(child: TextFormField(controller: _bookIdCtrl, decoration: const InputDecoration(labelText: 'Volume ID', border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                Expanded(child: TextFormField(controller: _questionIdCtrl, decoration: const InputDecoration(labelText: 'Document ID', border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _loadOriginalQuestion, child: const Text('Fetch Original')),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(controller: _questionCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Question', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            const Text('Select the radio button next to the correct option:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            _buildOptionRow('A', _optACtrl, 0),
            _buildOptionRow('B', _optBCtrl, 1),
            _buildOptionRow('C', _optCCtrl, 2),
            _buildOptionRow('D', _optDCtrl, 3),
            _buildOptionRow('E', _optECtrl, 4),
            const SizedBox(height: 16),
            TextFormField(controller: _expCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Explanation', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                const SizedBox(width: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                  onPressed: () {
                    if (_bookIdCtrl.text.isEmpty || _questionIdCtrl.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Volume ID and Document ID are required!')));
                      return;
                    }
                    
                    List<String> newOptions = [];
                    if (_optACtrl.text.isNotEmpty) newOptions.add(_optACtrl.text);
                    if (_optBCtrl.text.isNotEmpty) newOptions.add(_optBCtrl.text);
                    if (_optCCtrl.text.isNotEmpty) newOptions.add(_optCCtrl.text);
                    if (_optDCtrl.text.isNotEmpty) newOptions.add(_optDCtrl.text);
                    if (_optECtrl.text.isNotEmpty) newOptions.add(_optECtrl.text);
                    
                    String correctAns = newOptions.length > _correctIndex ? newOptions[_correctIndex] : '';

                    widget.onStage({
                      'reportId': widget.reportId,
                      'bookId': _bookIdCtrl.text,
                      'questionId': _questionIdCtrl.text,
                      'data': {
                        'question': _questionCtrl.text,
                        'options': newOptions,
                        'correctAnswer': correctAns,
                        'explanation': _expCtrl.text,
                      }
                    });
                    if (mounted) Navigator.pop(context);
                  },
                  child: const Text('Stage Correction', style: TextStyle(color: Colors.white)),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  onPressed: () async {
                    if (_bookIdCtrl.text.isEmpty || _questionIdCtrl.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Volume ID and Document ID are required!')));
                      return;
                    }

                    setState(() => _isLoading = true);
                    List<String> newOptions = [];
                    if (_optACtrl.text.isNotEmpty) newOptions.add(_optACtrl.text);
                    if (_optBCtrl.text.isNotEmpty) newOptions.add(_optBCtrl.text);
                    if (_optCCtrl.text.isNotEmpty) newOptions.add(_optCCtrl.text);
                    if (_optDCtrl.text.isNotEmpty) newOptions.add(_optDCtrl.text);
                    if (_optECtrl.text.isNotEmpty) newOptions.add(_optECtrl.text);
                    
                    String correctAns = newOptions.length > _correctIndex ? newOptions[_correctIndex] : '';

                    try {
                      await FirebaseFirestore.instance
                          .collection('mcq_volumes')
                          .doc(_bookIdCtrl.text)
                          .collection('questions')
                          .doc(_questionIdCtrl.text)
                          .update({
                        'question': _questionCtrl.text,
                        'options': newOptions,
                        'correctAnswer': correctAns,
                        'explanation': _expCtrl.text,
                      });

                      if (widget.reportId != 'diagnostic_fix') {
                        await FirebaseFirestore.instance
                            .collection('reported_errors')
                            .doc(widget.reportId)
                            .update({'status': 'resolved'});
                      }

                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Published directly to Database!')));
                        Navigator.pop(context);
                      }
                    } catch (e) {
                      debugPrint('Error publishing: $e');
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                    if (mounted) setState(() => _isLoading = false);
                  },
                  child: const Text('Publish Immediately', style: TextStyle(color: Colors.white)),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}

// ================= CORRECTIONS TAB (STAGED) =================
class _CorrectionsTab extends StatefulWidget {
  final List<Map<String, dynamic>> stagedCorrections;
  final VoidCallback onClear;
  final Function(int) onRemove;

  const _CorrectionsTab({required this.stagedCorrections, required this.onClear, required this.onRemove});

  @override
  State<_CorrectionsTab> createState() => _CorrectionsTabState();
}

class _CorrectionsTabState extends State<_CorrectionsTab> {
  bool _isSubmitting = false;

  Future<void> _bulkSubmit() async {
    if (widget.stagedCorrections.isEmpty) return;

    setState(() => _isSubmitting = true);
    int successCount = 0;

    try {
      final db = FirebaseFirestore.instance;
      int opsCount = 0;
      WriteBatch batch = db.batch();

      for (var correction in widget.stagedCorrections) {
        final bookId = correction['bookId'];
        final qId = correction['questionId'];
        final reportId = correction['reportId'];
        final data = correction['data'];

        var qRef = db.collection('mcq_volumes').doc(bookId).collection('questions').doc(qId);
        batch.update(qRef, data);
        opsCount++;

        if (reportId != 'diagnostic_fix') {
          var repRef = db.collection('reported_errors').doc(reportId);
          batch.update(repRef, {'status': 'resolved'});
          opsCount++;
        }
        
        successCount++;

        if (opsCount >= 450) {
          await batch.commit();
          batch = db.batch();
          opsCount = 0;
        }
      }

      if (opsCount > 0) {
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Bulk Submit Error: $e');
    }

    if (mounted) {
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Bulk submitted $successCount corrections!')));
      widget.onClear();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.stagedCorrections.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 64, color: Colors.green),
            SizedBox(height: 16),
            Text('No staged corrections.', style: TextStyle(fontSize: 18, color: Colors.grey)),
            Text('Go to the Reports tab to review pending reports.', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${widget.stagedCorrections.length} Corrections Staged', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              if (_isSubmitting)
                const CircularProgressIndicator()
              else
                Row(
                  children: [
                    TextButton(onPressed: widget.onClear, child: const Text('Clear All', style: TextStyle(color: Colors.red))),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      onPressed: _bulkSubmit,
                      icon: const Icon(Icons.cloud_upload),
                      label: const Text('Submit to Database'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              itemCount: widget.stagedCorrections.length,
              itemBuilder: (context, index) {
                var item = widget.stagedCorrections[index];
                var data = item['data'];
                return Card(
                  child: ExpansionTile(
                    leading: const Icon(Icons.edit_document, color: Colors.blue),
                    title: Text(data['question'], maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('Book: ${item['bookId']} | ID: ${item['questionId']}'),
                    trailing: IconButton(icon: const Icon(Icons.remove_circle, color: Colors.red), onPressed: () => widget.onRemove(index)),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Correct Answer:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                            Text(data['correctAnswer']?.toString() ?? data['correct_answer']?.toString() ?? ''),
                            const Divider(),
                            const Text('Explanation:', style: TextStyle(fontWeight: FontWeight.bold)),
                            Text(data['explanation'], maxLines: 3, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      )
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

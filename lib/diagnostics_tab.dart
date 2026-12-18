import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'library_config.dart';

class DiagnosticsTab extends StatefulWidget {
  final Function(Map<String, dynamic>) onStageCorrection;
  const DiagnosticsTab({super.key, required this.onStageCorrection});

  @override
  State<DiagnosticsTab> createState() => _DiagnosticsTabState();
}

class _DiagnosticsTabState extends State<DiagnosticsTab> {
  bool _isScanning = false;
  int _scannedQuestions = 0;
  List<Map<String, dynamic>> _flaggedErrors = [];
  List<String> _availableVolumes = [];
  String _selectedVolume = 'All Books';

  @override
  void initState() {
    super.initState();
    _fetchVolumes();
  }

  Future<void> _fetchVolumes() async {
    try {
      if (mounted) {
        setState(() {
          _availableVolumes = ['All Books'];
          // Use library_config's bookData to get all volumes
          _availableVolumes.addAll(bookData.map((book) => (book['folder'] ?? book['bookTitle']).toString()).toList());
        });
      }
    } catch (e) {
      debugPrint('Failed to fetch volumes: $e');
    }
  }

  Future<void> _runDiagnostics() async {
    setState(() {
      _isScanning = true;
      _scannedQuestions = 0;
      _flaggedErrors.clear();
    });

    try {
      var volumesSnap = await FirebaseFirestore.instance.collection('mcq_volumes').get();
      List<DocumentSnapshot> targetVolumes = [];
      if (_selectedVolume == 'All Books') {
        targetVolumes = volumesSnap.docs;
      } else {
        targetVolumes = volumesSnap.docs.where((doc) => doc.id == _selectedVolume).toList();
      }
      
      for (var vol in targetVolumes) {
        var questionsSnap = await vol.reference.collection('questions').get();
        List<DocumentSnapshot> qDocs = questionsSnap.docs;
        
        for (int i = 0; i < qDocs.length; i++) {
          var qDoc = qDocs[i];
          var data = qDoc.data() as Map<String, dynamic>;
          String qText = data['question']?.toString() ?? '';
          
          setState(() {
            _scannedQuestions++;
          });

          List<String> errors = [];
          Map<String, dynamic> suggestedFix = {};

          // 1. Check Options
          var rawOptions = data['options'];
          List<String> extractedOptions = [];
          bool hasLegacyOptions = false;

          if (rawOptions is Iterable) {
            extractedOptions = rawOptions.map((e) => e.toString()).toList();
          } else if (rawOptions is Map) {
            extractedOptions = rawOptions.values.map((e) => e.toString()).toList();
            hasLegacyOptions = true;
          } else if (data['option_a'] != null) {
             hasLegacyOptions = true;
             extractedOptions.add(data['option_a'].toString());
             if (data['option_b'] != null) extractedOptions.add(data['option_b'].toString());
             if (data['option_c'] != null) extractedOptions.add(data['option_c'].toString());
             if (data['option_d'] != null) extractedOptions.add(data['option_d'].toString());
             if (data['option_e'] != null) extractedOptions.add(data['option_e'].toString());
          }

          if (extractedOptions.isEmpty) {
            errors.add('Missing Options');
          } else if (hasLegacyOptions) {
            errors.add('Legacy Options Format');
            suggestedFix['options'] = extractedOptions;
          }

          // 2. Check Correct Answer
          String dbCorrect = data['correctAnswer']?.toString() ?? '';
          String altCorrect = data['answer']?.toString() ?? data['correct_answer']?.toString() ?? '';
          
          if (dbCorrect.isEmpty && altCorrect.isNotEmpty) {
            errors.add('Legacy Answer Field');
            suggestedFix['correctAnswer'] = altCorrect;
          } else if (dbCorrect.isEmpty && altCorrect.isEmpty) {
            errors.add('Missing Correct Answer');
          }

          // 3. Check for Swallowed Questions (Duplication in Options)
          if (i < qDocs.length - 1) {
            var nextDoc = qDocs[i+1];
            String nextQText = (nextDoc.data() as Map<String, dynamic>)['question']?.toString() ?? '';
            
            if (nextQText.length > 20) {
              String matchTarget = nextQText.substring(0, 20).trim(); // Match first 20 chars
              bool swallowed = false;
              List<String> newOpts = List.from(extractedOptions);

              for (int j = 0; j < newOpts.length; j++) {
                if (newOpts[j].length > 60 && newOpts[j].contains(matchTarget)) {
                  errors.add('Option Swallowed Next Question');
                  swallowed = true;
                  // Truncate the option right before the next question starts
                  int idx = newOpts[j].indexOf(matchTarget);
                  String truncated = newOpts[j].substring(0, idx).trim();
                  // Remove trailing question numbers (e.g. " 15." or "15")
                  truncated = truncated.replaceAll(RegExp(r'\s*\d+\.?$'), '');
                  newOpts[j] = truncated;
                }
              }

              if (swallowed) {
                suggestedFix['options'] = newOpts;
              }
            }
          }

          if (errors.isNotEmpty) {
            _flaggedErrors.add({
              'bookId': vol.id,
              'questionId': qDoc.id,
              'question': qText,
              'errors': errors,
              'suggestedFix': suggestedFix,
              'currentData': data,
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Diagnostics Error: $e');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _stageAllAutoFixes() {
    int count = 0;
    for (var err in _flaggedErrors) {
      Map<String, dynamic> fix = err['suggestedFix'] as Map<String, dynamic>;
      if (fix.isNotEmpty) {
        // Build the complete update object
        Map<String, dynamic> updateData = {
          'question': err['currentData']['question'],
          'options': fix['options'] ?? err['currentData']['options'] ?? [],
          'correctAnswer': fix['correctAnswer'] ?? err['currentData']['correctAnswer'] ?? err['currentData']['answer'] ?? err['currentData']['correct_answer'] ?? '',
          'explanation': err['currentData']['explanation'] ?? '',
        };

        widget.onStageCorrection({
          'reportId': 'diagnostic_fix', // Bypass report resolution
          'bookId': err['bookId'],
          'questionId': err['questionId'],
          'data': updateData,
        });
        count++;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Staged $count auto-fixes! Go to Corrections tab to submit.')));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Database Diagnostics Engine', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_availableVolumes.isNotEmpty)
                    SizedBox(
                      width: 250,
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedVolume,
                        items: _availableVolumes.map((vol) => DropdownMenuItem(value: vol, child: Text(vol, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: _isScanning ? null : (val) {
                          if (val != null) setState(() => _selectedVolume = val);
                        },
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: _isScanning ? null : _runDiagnostics,
                    icon: _isScanning ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.radar_rounded),
                    label: Text(_isScanning ? 'Scanning... ($_scannedQuestions)' : (_selectedVolume == 'All Books' ? 'Run Full Scan' : 'Scan Book')),
                    style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
                  )
                ],
              )
            ],
          ),
          const SizedBox(height: 16),
          Text('Scans all volumes for missing answers, legacy schemas, and swallowed questions (e.g. Lippincott PDF parsing errors).', style: TextStyle(color: Colors.grey.shade600)),
          const SizedBox(height: 24),

          if (_flaggedErrors.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Found ${_flaggedErrors.length} issues:', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                ElevatedButton.icon(
                  onPressed: _stageAllAutoFixes,
                  icon: const Icon(Icons.auto_fix_high_rounded),
                  label: const Text('Stage All Suggested Auto-Fixes'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                )
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: _flaggedErrors.length,
                itemBuilder: (context, index) {
                  var err = _flaggedErrors[index];
                  List<String> errorTypes = err['errors'];
                  Map<String, dynamic> fix = err['suggestedFix'];
                  
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ExpansionTile(
                      leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                      title: Text(err['question'], maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${err['bookId']} • ${errorTypes.join(", ")}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('CURRENT STATE', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                              Text('Correct Answer: ${err['currentData']['correctAnswer'] ?? err['currentData']['correct_answer'] ?? "NONE"}'),
                              const SizedBox(height: 8),
                              const Text('Options:'),
                              if (err['currentData']['options'] is Iterable)
                                ...((err['currentData']['options'] as Iterable).map((e) => Text('• $e')))
                              else if (err['currentData']['option_a'] != null)
                                Text('Legacy: A) ${err['currentData']['option_a']} B) ${err['currentData']['option_b']}')
                              else
                                const Text('NONE'),
                              
                              if (fix.isNotEmpty) ...[
                                const Divider(height: 32),
                                const Text('SUGGESTED AUTO-FIX', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                                if (fix['correctAnswer'] != null) Text('Correct Answer -> ${fix['correctAnswer']}'),
                                if (fix['options'] != null) ...[
                                  const Text('Options ->'),
                                  ...(fix['options'] as List).map((e) => Text('• $e')),
                                ]
                              ]
                            ],
                          ),
                        )
                      ],
                    ),
                  );
                },
              ),
            )
          ] else if (!_isScanning && _scannedQuestions > 0) ...[
            const Center(child: Text('Database is clean! No errors found.', style: TextStyle(fontSize: 18, color: Colors.green, fontWeight: FontWeight.bold))),
          ]
        ],
      ),
    );
  }
}

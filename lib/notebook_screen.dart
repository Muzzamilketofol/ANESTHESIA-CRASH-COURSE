import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'quiz_screen.dart';

class NotebookScreen extends StatefulWidget {
  const NotebookScreen({super.key});

  @override
  State<NotebookScreen> createState() => _NotebookScreenState();
}

class _NotebookScreenState extends State<NotebookScreen> {
  List<Map<String, dynamic>> _bookmarks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchBookmarks();
  }

  Future<void> _fetchBookmarks() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final snap = await FirebaseFirestore.instance.collection('users').doc(user.uid).collection('flagged_questions').get();
      setState(() {
        _bookmarks = snap.docs.map((doc) {
          var data = doc.data();
          data['docId'] = doc.id;
          return data;
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _removeBookmark(String docId, int index) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _bookmarks.removeAt(index);
    });

    await FirebaseFirestore.instance.collection('users').doc(user.uid).collection('flagged_questions').doc(docId).delete();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text('Removed from Notebook'), behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(title: const Text('My Notebook')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('My Notebook 📓'),
      ),
      body: _bookmarks.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.menu_book_rounded, size: 80, color: Colors.grey.withOpacity(0.3)),
                  const SizedBox(height: 16),
                  Text('Your notebook is empty.', style: TextStyle(color: Colors.grey.shade500, fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Text('Flag questions during quizzes to save them here.', style: TextStyle(color: Colors.grey.shade400, fontSize: 14)),
                ],
              ),
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            // Quiz Mode
                            Navigator.push(context, MaterialPageRoute(builder: (context) => const QuizScreen(isMockExam: false, isReviewMode: true))).then((_) => _fetchBookmarks());
                          },
                          icon: const Icon(Icons.psychology_rounded),
                          label: const Text('Quiz Me', style: TextStyle(fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {}, // Already in read mode!
                          icon: const Icon(Icons.menu_book_rounded),
                          label: const Text('Read Mode', style: TextStyle(fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF007AFF),
                            side: const BorderSide(color: Color(0xFF007AFF), width: 2),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: _bookmarks.length,
                    itemBuilder: (context, index) {
                      final q = _bookmarks[index];
                      
                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        elevation: 0,
                        color: Theme.of(context).cardColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        child: ExpansionTile(
                          shape: const Border(), // Remove the weird border on expand
                          title: Text(q['question']?.toString() ?? 'Unknown Question', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.3)),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(q['chapterSource']?.toString() ?? 'Global Pool', style: TextStyle(color: const Color(0xFF007AFF).withOpacity(0.8), fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.bookmark_remove_rounded, color: Colors.orange),
                            onPressed: () => _removeBookmark(q['docId'], index),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(20.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (q['imageUrl'] != null && q['imageUrl'].toString().isNotEmpty) ...[
                                    ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(q['imageUrl'], width: double.infinity, fit: BoxFit.contain)),
                                    const SizedBox(height: 16),
                                  ],
                                  const Text('Question Full Text:', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey)),
                                  const SizedBox(height: 6),
                                  Text(q['question']?.toString() ?? '', style: const TextStyle(height: 1.4, fontSize: 15)),
                                  const SizedBox(height: 16),
                                  const Text('Correct Answer:', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey)),
                                  const SizedBox(height: 6),
                                  Text(q['correctAnswer']?.toString() ?? q['answer']?.toString() ?? 'Unknown', style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w600, fontSize: 15)),
                                  if (q['explanation'] != null && q['explanation'].toString().isNotEmpty) ...[
                                    const Divider(height: 32),
                                    const Text('Explanation & High Yield Points:', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF007AFF))),
                                    const SizedBox(height: 8),
                                    Text(q['explanation']?.toString() ?? '', style: const TextStyle(height: 1.5, fontSize: 14)),
                                  ]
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

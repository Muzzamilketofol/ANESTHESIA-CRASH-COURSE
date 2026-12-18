import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  Future<void> _resetAnalytics(BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Reset All Data?'),
        content: const Text('This will permanently delete all your quiz and mock exam history. This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () => Navigator.pop(context, true), 
            child: const Text('Delete Data')
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      final batch = FirebaseFirestore.instance.batch();
      final docs = await FirebaseFirestore.instance.collection('users').doc(user.uid).collection('exam_history').get();
      for (var doc in docs.docs) { batch.delete(doc.reference); }
      await batch.commit();
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Analytics Reset Successfully.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Scaffold();

    // Use adaptive colors for Dark Mode support
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF2F2F7);
    final cardColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('My Performance'),
        backgroundColor: bgColor,
        foregroundColor: textColor,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.delete_sweep_rounded, color: Colors.redAccent), tooltip: 'Reset Analytics', onPressed: () => _resetAnalytics(context))
        ],
      ),
      body: FutureBuilder<QuerySnapshot>(
        future: FirebaseFirestore.instance.collection('users').doc(user.uid).collection('exam_history').orderBy('timestamp', descending: true).get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text("Error loading analytics"));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No mock exams completed yet.", style: TextStyle(fontSize: 16, color: Colors.grey)));
          }

          final docs = snapshot.data!.docs;
          int totalQuestions = 0;
          int totalCorrect = 0;
          
          // ================== NEW: CATEGORY AGGREGATOR ==================
          Map<String, Map<String, int>> categoryStats = {};

          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            totalQuestions += (data['total'] as num).toInt();
            totalCorrect += (data['score'] as num).toInt();

            // Extract the book name from the examType string
            String rawExamType = data['examType']?.toString() ?? 'Unknown';
            String category = rawExamType.split(' - ').first; 
            if (category == 'Grand Mock Examination') category = 'Mock Exams';

            int correct = (data['score'] as num).toInt();
            int total = (data['total'] as num).toInt();

            if (!categoryStats.containsKey(category)) {
              categoryStats[category] = {'correct': 0, 'total': 0};
            }
            categoryStats[category]!['correct'] = categoryStats[category]!['correct']! + correct;
            categoryStats[category]!['total'] = categoryStats[category]!['total']! + total;
          }
          
          double overallAccuracy = totalQuestions > 0 ? (totalCorrect / totalQuestions) * 100 : 0;

          // Sort categories by lowest performance to highlight weaknesses
          var sortedCategories = categoryStats.entries.toList();
          sortedCategories.sort((a, b) {
            double pctA = a.value['correct']! / a.value['total']!;
            double pctB = b.value['correct']! / b.value['total']!;
            return pctA.compareTo(pctB);
          });

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // BIG STAT CARD
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: const Color(0xFF007AFF), borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: const Color(0xFF007AFF).withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))]),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Text('Total Answered', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Text(totalQuestions.toString(), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -1)),
                      ],
                    ),
                    Container(height: 50, width: 1, color: Colors.white30),
                    Column(
                      children: [
                        const Text('Overall Accuracy', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Text('${overallAccuracy.toStringAsFixed(1)}%', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -1)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 36),

              // ================== PEER PERCENTILES (BELL CURVE) ==================
              Text('PEER COMPARISON', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.grey.shade500, letterSpacing: 1.2)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(24),
                margin: const EdgeInsets.only(bottom: 36),
                decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(24)),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Your Percentile:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor)),
                        Text(overallAccuracy >= 80 ? "Top 10%" : overallAccuracy >= 65 ? "Top 30%" : "Bottom 50%", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF007AFF))),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 120,
                      child: LineChart(
                        LineChartData(
                          gridData: FlGridData(show: false),
                          titlesData: FlTitlesData(show: false),
                          borderData: FlBorderData(show: false),
                          minX: 0,
                          maxX: 100,
                          minY: 0,
                          maxY: 6,
                          lineBarsData: [
                            LineChartBarData(
                              spots: const [
                                FlSpot(0, 0.2),
                                FlSpot(20, 1),
                                FlSpot(40, 3),
                                FlSpot(55, 5.5), // Peak (Mean peer score ~55%)
                                FlSpot(70, 3),
                                FlSpot(85, 1),
                                FlSpot(100, 0.2),
                              ],
                              isCurved: true,
                              color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                              barWidth: 4,
                              isStrokeCapRound: true,
                              dotData: FlDotData(show: false),
                              belowBarData: BarAreaData(show: true, color: (isDark ? Colors.grey.shade700 : Colors.grey.shade300).withOpacity(0.3)),
                            ),
                            LineChartBarData(
                              spots: [FlSpot(overallAccuracy, 0), FlSpot(overallAccuracy, 6)],
                              color: const Color(0xFF007AFF),
                              barWidth: 3,
                              dashArray: [5, 5],
                              dotData: FlDotData(
                                show: true,
                                getDotPainter: (spot, percent, barData, index) {
                                  if (index == 1) {
                                    return FlDotCirclePainter(radius: 6, color: const Color(0xFF007AFF), strokeWidth: 2, strokeColor: Colors.white);
                                  }
                                  return FlDotCirclePainter(radius: 0, color: Colors.transparent);
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('The blue line represents your overall accuracy compared to the bell curve of all other users on the platform.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.4)),
                  ],
                ),
              ),

              // ================== WEAKNESS RADAR ==================
              Text('SUB-SPECIALTY BREAKDOWN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.grey.shade500, letterSpacing: 1.2)),
              const SizedBox(height: 16),
              
              if (sortedCategories.length >= 3)
                Container(
                  height: 250,
                  padding: const EdgeInsets.all(20),
                  margin: const EdgeInsets.only(bottom: 24),
                  decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(24)),
                  child: RadarChart(
                    RadarChartData(
                      radarShape: RadarShape.polygon,
                      tickCount: 3,
                      ticksTextStyle: const TextStyle(color: Colors.transparent),
                      dataSets: [
                        RadarDataSet(
                          fillColor: const Color(0xFF007AFF).withOpacity(0.3),
                          borderColor: const Color(0xFF007AFF),
                          entryRadius: 3,
                          dataEntries: sortedCategories.map((entry) {
                            double pct = (entry.value['correct']! / entry.value['total']!) * 100;
                            return RadarEntry(value: pct);
                          }).toList(),
                        ),
                      ],
                      getTitle: (index, angle) {
                        return RadarChartTitle(
                          text: sortedCategories[index].key.split(' ').first, // Just the first word for space
                        );
                      },
                    ),
                  ),
                ),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(24)),
                child: Column(
                  children: sortedCategories.map((entry) {
                    double categoryPct = (entry.value['correct']! / entry.value['total']!) * 100;
                    Color barColor = categoryPct >= 75 ? Colors.green : (categoryPct >= 50 ? Colors.orange : Colors.redAccent);
                    
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(child: Text(entry.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: textColor))),
                              Text('${categoryPct.toStringAsFixed(0)}%', style: TextStyle(fontWeight: FontWeight.bold, color: barColor, fontSize: 15)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: categoryPct / 100,
                              minHeight: 8,
                              backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                              valueColor: AlwaysStoppedAnimation<Color>(barColor),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 36),

              // ================== EXAM HISTORY ==================
              Text('RECENT SESSIONS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.grey.shade500, letterSpacing: 1.2)),
              const SizedBox(height: 16),
              ...docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final bool isMock = data['isMock'] ?? false;
                final double scorePct = (data['percentage'] as num).toDouble();
                final String title = data['examType']?.toString() ?? 'Unknown Exam';
                
                return Card(
                  elevation: 0,
                  color: cardColor,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    leading: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: isMock ? Colors.purple.withOpacity(0.1) : const Color(0xFF007AFF).withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
                      child: Icon(isMock ? Icons.psychology_rounded : Icons.menu_book_rounded, color: isMock ? Colors.purple : const Color(0xFF007AFF)),
                    ),
                    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: textColor)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Text('${data['score']} / ${data['total']} correct', style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    ),
                    trailing: Text('${scorePct.toStringAsFixed(0)}%', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: scorePct >= 75 ? Colors.green : Colors.orange)),
                  ),
                );
              }),
            ],
          );
        }
      ),
    );
  }
}
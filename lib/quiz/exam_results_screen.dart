import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';

class ExamResultsScreen extends StatefulWidget {
  final int score;
  final int total;
  final List<Map<String, dynamic>> summary;
  final bool isMock;
  final bool isReviewMode;

  const ExamResultsScreen({
    super.key,
    required this.score,
    required this.total,
    required this.summary,
    required this.isMock,
    this.isReviewMode = false,
  });

  @override
  State<ExamResultsScreen> createState() => _ExamResultsScreenState();
}

class _ExamResultsScreenState extends State<ExamResultsScreen> {
  bool _showWrongOnly = true;

  @override
  Widget build(BuildContext context) {
    double percentage = widget.total > 0 ? (widget.score / widget.total) * 100 : 0;
    final bool showReview = widget.isMock || widget.isReviewMode;

    final filteredSummary = showReview
        ? (_showWrongOnly
            ? widget.summary.where((s) => s['isCorrect'] != true).toList()
            : widget.summary)
        : widget.summary;

    int wrongCount = widget.summary.where((s) => s['isCorrect'] != true).length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Performance Report')),
      body: ListView.builder(
        padding: const EdgeInsets.all(20.0),
        itemCount: showReview ? filteredSummary.length + 1 : 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  elevation: 0,
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      children: [
                        Text('Your Score',
                            style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Text('${widget.score} / ${widget.total}',
                            style: TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.w800,
                                color: percentage >= 75
                                    ? Colors.green.shade700
                                    : Colors.orange.shade800,
                                letterSpacing: -1)),
                        Text('${percentage.toStringAsFixed(1)}%',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.dashboard_rounded),
                            label: const Text('Return to Dashboard'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF007AFF),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14))),
                          ),
                        )
                      ],
                    ),
                  ),
                ),
                if (showReview) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.redAccent.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '$wrongCount of ${widget.total} wrong',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildFilterChip('Wrong', _showWrongOnly),
                              _buildFilterChip('All', !_showWrongOnly),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          }

          final review = filteredSummary[index - 1];
          bool isCorrect = review['isCorrect'] == true;
          List<String> options = List<String>.from(review['options'] ?? []);

          return Card(
            margin: const EdgeInsets.only(top: 16),
            elevation: 0,
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ExpansionTile(
              leading: Icon(
                  isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: isCorrect ? Colors.green : Colors.redAccent,
                  size: 28),
              title: Text(review['question']?.toString() ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.3)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Text('Your Answer: ${review['userAnswer']}',
                    style: TextStyle(
                        color: isCorrect ? Colors.green.shade700 : Colors.redAccent,
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (options.isNotEmpty) ...[
                        const Text('Options:',
                            style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey)),
                        const SizedBox(height: 8),
                        ...options.map((opt) {
                          bool isCorrectOpt = opt == review['correctAnswer'];
                          bool isUserChoice = opt == review['userAnswer'];
                          Color? bgColor;
                          IconData? icon;
                          if (isCorrectOpt) {
                            bgColor = Colors.green.withOpacity(0.1);
                            icon = Icons.check_circle_rounded;
                          } else if (isUserChoice && !isCorrect) {
                            bgColor = Colors.red.withOpacity(0.1);
                            icon = Icons.cancel_rounded;
                          }
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: bgColor ?? Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: isCorrectOpt
                                      ? Colors.green.withOpacity(0.3)
                                      : (isUserChoice && !isCorrect)
                                          ? Colors.red.withOpacity(0.3)
                                          : Colors.grey.withOpacity(0.15)),
                            ),
                            child: Row(
                              children: [
                                if (icon != null)
                                  Icon(icon,
                                      size: 18,
                                      color: isCorrectOpt ? Colors.green : Colors.redAccent),
                                if (icon != null) const SizedBox(width: 8),
                                Expanded(
                                    child: Text(opt,
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: (isCorrectOpt || isUserChoice)
                                                ? FontWeight.w600
                                                : FontWeight.normal))),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 12),
                      ],
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text('Explanation & High Yield Points:',
                          style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF007AFF))),
                      const SizedBox(height: 8),
                      Html(
                        data: review['explanation']?.toString() ?? '',
                        style: {
                          "body": Style(
                              fontSize: FontSize(14),
                              lineHeight: LineHeight(1.5),
                              margin: Margins.zero),
                        },
                      ),
                    ],
                  ),
                )
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected) {
    return GestureDetector(
      onTap: () => setState(() => _showWrongOnly = label == 'Wrong'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF007AFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            )),
      ),
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';

/// Isolated timer badge that listens to seconds remaining without rebuilding the page
class QuizTimerBadge extends StatelessWidget {
  final ValueNotifier<int> remainingSecondsNotifier;

  const QuizTimerBadge({
    super.key,
    required this.remainingSecondsNotifier,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: remainingSecondsNotifier,
      builder: (context, seconds, _) {
        final minutesStr = (seconds ~/ 60).toString();
        final secondsStr = (seconds % 60).toString().padLeft(2, '0');
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.red.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timer_outlined, size: 16, color: Colors.red),
              const SizedBox(width: 4),
              Text(
                '$minutesStr:$secondsStr',
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Animated option card supporting Study Mode immediate feedback & Mock Exam selection
class QuizOptionCard extends StatelessWidget {
  final String option;
  final bool isSelected;
  final bool hasAnswered;
  final bool isMockExam;
  final bool isCorrect;
  final VoidCallback onTap;

  const QuizOptionCard({
    super.key,
    required this.option,
    required this.isSelected,
    required this.hasAnswered,
    required this.isMockExam,
    required this.isCorrect,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color cardColor = Theme.of(context).cardColor;
    IconData? trailingIcon;
    Color iconColor = Colors.transparent;

    if (hasAnswered && !isMockExam) {
      if (isCorrect) {
        cardColor = Colors.green.withOpacity(0.15);
        trailingIcon = Icons.check_circle_rounded;
        iconColor = Colors.green;
      } else if (isSelected) {
        cardColor = Colors.red.withOpacity(0.15);
        trailingIcon = Icons.cancel_rounded;
        iconColor = Colors.redAccent;
      }
    } else {
      if (isSelected) {
        cardColor = Theme.of(context).primaryColor.withOpacity(0.15);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Theme.of(context).primaryColor : Colors.transparent,
            width: 2,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      option,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                  ),
                  if (trailingIcon != null) Icon(trailingIcon, color: iconColor),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Study mode rich explanation card with HTML renderer and AI Tutor / Report buttons
class QuizExplanationCard extends StatelessWidget {
  final String explanation;
  final VoidCallback onAskAi;
  final VoidCallback onReport;

  const QuizExplanationCard({
    super.key,
    required this.explanation,
    required this.onAskAi,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Theme.of(context).primaryColor.withOpacity(0.05),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Explanation:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Html(
              data: explanation.isEmpty ? 'No explanation provided.' : explanation,
              style: {
                "body": Style(
                  fontSize: FontSize(15),
                  lineHeight: LineHeight(1.5),
                  margin: Margins.zero,
                ),
              },
            ),
            const Divider(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: onAskAi,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 16, color: Colors.purple),
                  label: const Text('Ask AI Tutor',
                      style: TextStyle(
                          color: Colors.purple, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
                TextButton.icon(
                  onPressed: onReport,
                  icon: const Icon(Icons.flag_rounded, size: 16, color: Colors.redAccent),
                  label: const Text('Report Error',
                      style: TextStyle(
                          color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Question Image View supporting both Base64 Data URIs and Remote URLs
class QuizImagePreview extends StatelessWidget {
  final String imageUrl;

  const QuizImagePreview({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: imageUrl.startsWith('data:image')
            ? Image.memory(
                base64Decode(imageUrl.split(',').last),
                width: double.infinity,
                fit: BoxFit.contain,
              )
            : Image.network(
                imageUrl,
                width: double.infinity,
                fit: BoxFit.contain,
              ),
      ),
    );
  }
}

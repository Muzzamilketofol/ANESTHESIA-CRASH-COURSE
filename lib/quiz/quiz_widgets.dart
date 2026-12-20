import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';

/// Isolated timer badge that listens to seconds remaining without rebuilding the page
class QuizTimerBadge extends StatelessWidget {
  final ValueNotifier<int> remainingSecondsNotifier;

  const QuizTimerBadge({super.key, required this.remainingSecondsNotifier});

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

class QuizOptionCard extends StatelessWidget {
  const QuizOptionCard({
    super.key,
    required this.option,
    required this.index,
    required this.isSelected,
    required this.hasAnswered,
    required this.isMockExam,
    required this.isCorrect,
    required this.onTap,
  });

  final String option;
  final int index;
  final bool isSelected;
  final bool hasAnswered;
  final bool isMockExam;
  final bool isCorrect;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final graded = hasAnswered && !isMockExam;
    final correct = graded && isCorrect;
    final incorrect = graded && isSelected && !isCorrect;
    final highlighted = isSelected || correct;
    final fill = incorrect
        ? colors.errorContainer
        : highlighted
        ? colors.primaryContainer
        : colors.surface;
    final ink = incorrect
        ? colors.onErrorContainer
        : highlighted
        ? colors.onPrimaryContainer
        : colors.onSurface;
    final prefix = RegExp(r'^([A-Za-z])[.)]\s+').firstMatch(option);
    final label =
        prefix?.group(1)?.toUpperCase() ?? String.fromCharCode(65 + index);
    final body = prefix == null ? option : option.substring(prefix.end);
    final feedback = correct
        ? 'Correct answer'
        : (incorrect ? 'Incorrect answer' : null);

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Semantics(
        selected: isSelected,
        label: feedback,
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
            side: BorderSide(
              color: highlighted
                  ? (incorrect ? colors.error : colors.primary)
                  : colors.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: graded ? null : onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              child: Row(
                children: [
                  Container(
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(label, style: theme.textTheme.labelLarge),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      body,
                      style: theme.textTheme.bodyLarge?.copyWith(color: ink),
                    ),
                  ),
                  if (feedback != null || isSelected) ...[
                    const SizedBox(width: 8),
                    Icon(
                      correct
                          ? Icons.check_circle_outline
                          : (incorrect
                                ? Icons.cancel_outlined
                                : Icons.radio_button_checked),
                      color: ink,
                      size: 20,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class QuizExplanationCard extends StatelessWidget {
  const QuizExplanationCard({
    super.key,
    required this.explanation,
    required this.onAskAi,
  });

  final String explanation;
  final VoidCallback onAskAi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      child: Card(
        color: theme.colorScheme.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Explanation', style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              Html(
                data: explanation.isEmpty
                    ? 'No explanation available.'
                    : explanation,
                style: {
                  'body': Style(
                    color: theme.colorScheme.onSurface,
                    fontSize: FontSize(15),
                    lineHeight: LineHeight(1.55),
                    margin: Margins.zero,
                  ),
                },
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: onAskAi,
                icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                label: const Text('Ask AI Tutor'),
              ),
            ],
          ),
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

import 'package:flutter/material.dart';

class StudyEntry {
  const StudyEntry({
    required this.title,
    required this.detail,
    required this.icon,
    required this.onTap,
    this.onRemove,
  });

  final String title;
  final String detail;
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
}

class StudyHome extends StatelessWidget {
  const StudyHome({
    super.key,
    required this.books,
    required this.practice,
    required this.sessions,
    required this.onRefresh,
    required this.focus,
    this.notice,
    this.controls,
  });

  final List<StudyEntry> books;
  final List<StudyEntry> practice;
  final List<StudyEntry> sessions;
  final Future<void> Function() onRefresh;
  final StudyEntry focus;
  final Widget? notice, controls;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 840;
          final gutter = wide ? 32.0 : 18.0;
          final library = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionTitle(
                'Question bank',
                detail: books.length == 1 ? '1 book' : '${books.length} books',
              ),
              if (books.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Connect to load the library, then pull down to retry.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                )
              else
                for (final book in books) _StudyTile(entry: book),
            ],
          );
          final activities = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (sessions.isNotEmpty) ...[
                const _SectionTitle('Continue studying'),
                for (final session in sessions) _StudyTile(entry: session),
                const SizedBox(height: 18),
              ],
              const _SectionTitle('Practice tools'),
              for (final action in practice) _StudyTile(entry: action),
            ],
          );
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(gutter, 20, gutter, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (notice != null) notice!,
                    _StudyHero(entry: focus),
                    const SizedBox(height: 26),
                    if (controls != null && !wide) ...[
                      controls!,
                      const SizedBox(height: 22),
                    ],
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: controls ?? library),
                          const SizedBox(width: 26),
                          Expanded(flex: 4, child: activities),
                        ],
                      )
                    else ...[
                      activities,
                      const SizedBox(height: 18),
                      if (controls == null) library,
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StudyHero extends StatelessWidget {
  const _StudyHero({required this.entry});
  final StudyEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 550;
        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF102C28),
            borderRadius: BorderRadius.circular(24),
            image: DecorationImage(
              image: const AssetImage('assets/study-room.webp'),
              fit: BoxFit.cover,
              alignment: Alignment(compact ? -.2 : .5, 0),
              colorFilter: const ColorFilter.mode(
                Color(0x55082422),
                BlendMode.darken,
              ),
            ),
          ),
          child: Container(
            padding: EdgeInsets.all(compact ? 20 : 32),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                colors: [
                  Color(0xF010302C),
                  Color(0xB210302C),
                  Color(0x100D2A26),
                ],
                stops: [0, .52, 1],
              ),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: compact ? 280 : 405),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Study dashboard',
                      style:
                          (compact
                                  ? theme.textTheme.headlineSmall
                                  : theme.textTheme.headlineLarge)
                              ?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.detail,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFFDCF0EB),
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: entry.onTap,
                      icon: Icon(entry.icon),
                      label: Text(entry.title),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFCBECDD),
                        foregroundColor: const Color(0xFF0E4036),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label, {this.detail});
  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(label, style: theme.textTheme.titleLarge),
          if (detail case final detail?)
            Text(
              detail,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _StudyTile extends StatelessWidget {
  const _StudyTile({required this.entry});
  final StudyEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 5,
          ),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(entry.icon, color: colors.onPrimaryContainer, size: 20),
          ),
          title: Text(entry.title, style: theme.textTheme.titleMedium),
          subtitle: Text(
            entry.detail,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          trailing: entry.onRemove == null
              ? const Icon(Icons.chevron_right_rounded)
              : IconButton(
                  tooltip: 'Remove saved session',
                  onPressed: entry.onRemove,
                  icon: const Icon(Icons.close_rounded),
                ),
          onTap: entry.onTap,
        ),
      ),
    );
  }
}

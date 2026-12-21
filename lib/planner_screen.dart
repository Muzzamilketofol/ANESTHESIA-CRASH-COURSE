import 'package:flutter/material.dart';
import 'learning.dart';
import 'study_store.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key, required this.store});
  final StudyStore store;
  @override
  State<PlannerScreen> createState() => _PlannerState();
}

class _PlannerState extends State<PlannerScreen> {
  StudyStore get store => widget.store;
  final today = pakistanDay();
  static const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Study planner')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    title: Text(store.exam ?? 'Set your FCPS II exam date'),
                    subtitle: Text(
                      store.lastWeek
                          ? 'Final week · daily review prioritises mistakes and due questions.'
                          : 'The final seven days focus on mistakes and recall.',
                    ),
                    trailing: const Icon(Icons.calendar_month),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        firstDate: today,
                        lastDate: today.add(const Duration(days: 1460)),
                      );
                      if (date == null || !mounted) return;
                      setState(() => store.exam = dayKey(date));
                      await store.persist();
                    },
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Next 7 days · Pakistan time',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text(
                  'Adjust around duty shifts. Rest days do not create a backlog of study targets.',
                ),
                for (var i = 0; i < 7; i++) day(today.add(Duration(days: i))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget day(DateTime d) {
    final id = dayKey(d);
    return ListTile(
      title: Text('${days[d.weekday - 1]} · ${d.day}/${d.month}'),
      subtitle: Text(store.schedule[id] ?? 'Normal · 15 min'),
      trailing: const Icon(Icons.edit_calendar_outlined),
      onTap: () async {
        final choice = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(id),
            children: [
              for (final label in [
                'On call · 5 min',
                'Normal · 15 min',
                'Study · 30 min',
                'Mock · 60 min',
                'Rest',
              ])
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, label),
                  child: Text(label),
                ),
            ],
          ),
        );
        if (choice == null || !mounted) return;
        setState(() => store.schedule[id] = choice);
        await store.persist();
      },
    );
  }
}

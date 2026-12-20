import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:habit_me/core/constants/app_constants.dart';
import 'package:habit_me/core/logic/providers.dart';
import 'package:habit_me/core/theme/app_colors.dart';
import 'package:habit_me/core/ui/habit_form/habit_form_sheet.dart';
import 'package:habit_me/core/utils/date_utils.dart';
import 'package:habit_me/data/models/habit.dart';
import 'package:habit_me/data/models/label.dart';

/// Lists every habit scheduled for today so it can be completed ahead of its
/// reminder. Toggling uses the same controller as the home list, so the state
/// stays in sync everywhere.
class TodayTasksPage extends ConsumerWidget {
  const TodayTasksPage({super.key});

  bool _occursToday(Habit habit, DateTime today) {
    if (habit.isRecurring) {
      return habit.recurrence!.occursOnDate(habit.anchorAt, today);
    }
    final target = habit.oneTimeAt ?? habit.createdAt;
    return AppDateUtils.isSameDay(target, today);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habitsAsync = ref.watch(habitControllerProvider);
    final labels =
        ref.watch(labelControllerProvider).value ?? const <HabitLabel>[];
    final labelMap = {for (final l in labels) l.id: l};
    final completions = ref.watch(completionLogProvider).value ?? const [];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final completedToday = {
      for (final c in completions)
        if (AppDateUtils.isSameDay(c.completedAt, today)) c.habitId,
    };

    return Scaffold(
      appBar: AppBar(title: const Text("Today's Tasks")),
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.backdropGradient),
        child: habitsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load habits: $error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
          ),
          data: (habits) {
            final scheduled = habits
                .where((h) => _occursToday(h, today))
                .toList();
            final recurring = scheduled.where((h) => h.isRecurring).toList();
            final oneTime = scheduled.where((h) => h.isOneTime).toList();
            final doneCount = scheduled
                .where((h) => completedToday.contains(h.id))
                .length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppConstants.pagePadding,
                12,
                AppConstants.pagePadding,
                28,
              ),
              children: [
                _SummaryCard(
                  dateLabel: AppDateUtils.formatFullDate(today),
                  done: doneCount,
                  total: scheduled.length,
                ),
                const SizedBox(height: 18),
                if (scheduled.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: Center(
                      child: Text(
                        'No habits scheduled for today.',
                        style: TextStyle(color: AppColors.muted, fontSize: 14),
                      ),
                    ),
                  )
                else ...[
                  if (recurring.isNotEmpty) ...[
                    _SectionLabel(
                      title: 'Recurring Habits',
                      count: recurring.length,
                    ),
                    const SizedBox(height: 8),
                    for (final habit in recurring)
                      _TodayHabitTile(
                        habit: habit,
                        label: habit.labelId != null
                            ? labelMap[habit.labelId]
                            : null,
                        completed: completedToday.contains(habit.id),
                        onToggle: () => ref
                            .read(habitControllerProvider.notifier)
                            .toggle(habit.id),
                      ),
                    const SizedBox(height: 10),
                  ],
                  if (oneTime.isNotEmpty) ...[
                    _SectionLabel(
                      title: 'One-Time Habits',
                      count: oneTime.length,
                    ),
                    const SizedBox(height: 8),
                    for (final habit in oneTime)
                      _TodayHabitTile(
                        habit: habit,
                        label: habit.labelId != null
                            ? labelMap[habit.labelId]
                            : null,
                        completed: completedToday.contains(habit.id),
                        onToggle: () => ref
                            .read(habitControllerProvider.notifier)
                            .toggle(habit.id),
                      ),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.dateLabel,
    required this.done,
    required this.total,
  });

  final String dateLabel;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.raisedShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: AppColors.accentGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.checklist_rounded,
              color: AppColors.black,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateLabel,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  "Everything you need to complete today",
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(
                alpha: done == total && total > 0 ? 0.18 : 0.10,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$done/$total',
              style: const TextStyle(
                color: AppColors.accent,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 15,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              color: AppColors.accent,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _TodayHabitTile extends StatelessWidget {
  const _TodayHabitTile({
    required this.habit,
    required this.label,
    required this.completed,
    required this.onToggle,
  });

  final Habit habit;
  final HabitLabel? label;
  final bool completed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final themeColor = label?.color != null
        ? Color(label!.color!)
        : AppColors.accentDeep;
    final subtitle = habit.isRecurring
        ? habit.recurrence!.label
        : (habit.oneTimeAt != null
              ? 'Scheduled: ${AppDateUtils.formatTime(habit.oneTimeAt!)}'
              : 'One-time habit');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          boxShadow: AppColors.raisedShadowSmall,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => HabitFormSheet.show(context, habit: habit),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        themeColor.withValues(alpha: 0.30),
                        themeColor.withValues(alpha: 0.10),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    habit.isRecurring
                        ? Icons.repeat_rounded
                        : Icons.flag_outlined,
                    size: 18,
                    color: themeColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        habit.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: completed ? AppColors.muted : AppColors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                          decoration: completed && habit.isOneTime
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: completed ? 'Mark as not done' : 'Mark as done',
                  visualDensity: VisualDensity.compact,
                  onPressed: onToggle,
                  icon: Icon(
                    completed
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: completed ? AppColors.green : AppColors.muted,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

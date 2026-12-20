import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:habit_me/core/constants/app_constants.dart';
import 'package:habit_me/core/logic/providers.dart';
import 'package:habit_me/core/theme/app_colors.dart';
import 'package:habit_me/core/ui/home/habit_tile.dart';
import 'package:habit_me/core/ui/habit_form/habit_form_sheet.dart';
import 'package:habit_me/core/ui/widgets/animated_entrance.dart';
import 'package:habit_me/core/ui/widgets/label_subheader.dart';
import 'package:habit_me/core/ui/widgets/section_header.dart';
import 'package:habit_me/core/utils/expansion_preferences.dart';
import 'package:habit_me/data/models/habit.dart';
import 'package:habit_me/data/models/label.dart';

class HabitListView extends ConsumerStatefulWidget {
  const HabitListView({super.key});

  @override
  ConsumerState<HabitListView> createState() => _HabitListViewState();
}

class _HabitListViewState extends ConsumerState<HabitListView> {
  late bool _isActiveExpanded;
  late bool _isOneTimeExpanded;
  late bool _isCompletedExpanded;

  /// Per label group, bumped when that group is collapsed so every expanded
  /// habit tile inside it closes too.
  final Map<String, int> _collapseTicks = {};

  /// Per section, bumped when the whole section is collapsed so every expanded
  /// habit tile inside it closes too.
  final Map<String, int> _sectionCollapseTicks = {};

  void _collapseGroup(String groupKey) {
    setState(() {
      _collapseTicks[groupKey] = (_collapseTicks[groupKey] ?? 0) + 1;
    });
  }

  void _collapseSection(String sectionKey) {
    setState(() {
      _sectionCollapseTicks[sectionKey] =
          (_sectionCollapseTicks[sectionKey] ?? 0) + 1;
    });
  }

  @override
  void initState() {
    super.initState();
    _isActiveExpanded = ExpansionPreferences.instance.getBool(
      'section_active',
      defaultValue: true,
    );
    _isOneTimeExpanded = ExpansionPreferences.instance.getBool(
      'section_one_time',
      defaultValue: true,
    );
    _isCompletedExpanded = ExpansionPreferences.instance.getBool(
      'section_completed',
      defaultValue: true,
    );
  }

  void _toggleActive() {
    final collapsing = _isActiveExpanded;
    setState(() {
      _isActiveExpanded = !_isActiveExpanded;
    });
    ExpansionPreferences.instance.setBool('section_active', _isActiveExpanded);
    if (collapsing) _collapseSection('active');
  }

  void _toggleOneTime() {
    final collapsing = _isOneTimeExpanded;
    setState(() {
      _isOneTimeExpanded = !_isOneTimeExpanded;
    });
    ExpansionPreferences.instance.setBool(
      'section_one_time',
      _isOneTimeExpanded,
    );
    if (collapsing) _collapseSection('one_time');
  }

  void _toggleCompleted() {
    final collapsing = _isCompletedExpanded;
    setState(() {
      _isCompletedExpanded = !_isCompletedExpanded;
    });
    ExpansionPreferences.instance.setBool(
      'section_completed',
      _isCompletedExpanded,
    );
    if (collapsing) _collapseSection('completed');
  }

  Widget _tile(
    BuildContext context,
    WidgetRef ref,
    Habit habit,
    Map<String, HabitLabel> labelMap,
    String groupKey,
    String sectionKey,
  ) {
    final controller = ref.read(habitControllerProvider.notifier);
    final label = habit.labelId != null ? labelMap[habit.labelId] : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HabitTile(
        key: ValueKey(habit.id),
        habit: habit,
        label: label,
        onToggle: () => controller.toggle(habit.id),
        onEdit: () => HabitFormSheet.show(context, habit: habit),
        collapseSignal:
            (_collapseTicks[groupKey] ?? 0) +
            (_sectionCollapseTicks[sectionKey] ?? 0),
        onDelete: () {
          final messenger = ScaffoldMessenger.of(context);
          controller.delete(habit.id);
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text('Deleted ${habit.name}')));
        },
      ),
    );
  }

  Widget _buildGroupedSection({
    required BuildContext context,
    required WidgetRef ref,
    required String sectionKey,
    required List<Habit> habits,
    required Map<String, HabitLabel> labelMap,
    required List<HabitLabel> allLabels,
  }) {
    if (habits.isEmpty) {
      return const SizedBox.shrink();
    }

    // Group habits by labelId
    final Map<String?, List<Habit>> grouped = {};
    for (final habit in habits) {
      grouped.putIfAbsent(habit.labelId, () => []).add(habit);
    }

    // Create sorted label groups (A-Z)
    final List<HabitLabel> presentLabels = [];
    for (final l in allLabels) {
      if (grouped.containsKey(l.id)) {
        presentLabels.add(l);
      }
    }
    presentLabels.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );

    final unlabelled = grouped[null] ?? const <Habit>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final label in presentLabels) ...[
          _LabelGroupView(
            key: ValueKey('${sectionKey}_label_${label.id}'),
            prefKey: '${sectionKey}_label_${label.id}',
            label: label,
            habits: grouped[label.id]!,
            tileBuilder: (h) => _tile(
              context,
              ref,
              h,
              labelMap,
              '${sectionKey}_label_${label.id}',
              sectionKey,
            ),
            onCollapse: () =>
                _collapseGroup('${sectionKey}_label_${label.id}'),
          ),
          const SizedBox(height: 6),
        ],
        if (unlabelled.isNotEmpty) ...[
          _LabelGroupView(
            key: ValueKey('${sectionKey}_label_unassigned'),
            prefKey: '${sectionKey}_label_unassigned',
            label: null,
            habits: unlabelled,
            tileBuilder: (h) => _tile(
              context,
              ref,
              h,
              labelMap,
              '${sectionKey}_label_unassigned',
              sectionKey,
            ),
            onCollapse: () =>
                _collapseGroup('${sectionKey}_label_unassigned'),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(habitControllerProvider);
    final active = ref.watch(activeHabitsProvider);
    final oneTime = ref.watch(oneTimeHabitsProvider);
    final completed = ref.watch(completedHabitsProvider);
    final labelsAsync = ref.watch(labelControllerProvider);
    final labels = labelsAsync.value ?? const <HabitLabel>[];
    final labelMap = {for (final l in labels) l.id: l};

    return async.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.accent),
      ),
      error: (error, _) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.orange,
                size: 30,
              ),
              const SizedBox(height: 10),
              const Text(
                'Could not load habits',
                style: TextStyle(
                  color: AppColors.orange,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              // The real reason, so a device-only failure can be reported.
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => ref.invalidate(habitControllerProvider),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (all) {
        if (all.isEmpty) return const _EmptyState();
        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppConstants.pagePadding,
            8,
            AppConstants.pagePadding,
            AppConstants.fabClearance,
          ),
          children: [
            // Recurring Section
            SectionHeader(
              title: 'Recurring',
              count: active.length,
              accent: AppColors.accent,
              isExpanded: _isActiveExpanded,
              onToggleExpand: _toggleActive,
            ),
            AnimatedCrossFade(
              firstChild: active.isEmpty
                  ? const _EmptyHint(
                      text: 'All caught up. Nothing active right now.',
                    )
                  : _buildGroupedSection(
                      context: context,
                      ref: ref,
                      sectionKey: 'active',
                      habits: active,
                      labelMap: labelMap,
                      allLabels: labels,
                    ),
              secondChild: const SizedBox(width: double.infinity),
              crossFadeState: _isActiveExpanded
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              duration: const Duration(milliseconds: 240),
            ),
            const SizedBox(height: 14),

            // One Time Section
            SectionHeader(
              title: 'One Time',
              count: oneTime.length,
              accent: AppColors.accent,
              isExpanded: _isOneTimeExpanded,
              onToggleExpand: _toggleOneTime,
            ),
            AnimatedCrossFade(
              firstChild: oneTime.isEmpty
                  ? const _EmptyHint(
                      text: 'One-time habits show up here.',
                    )
                  : _buildGroupedSection(
                      context: context,
                      ref: ref,
                      sectionKey: 'one_time',
                      habits: oneTime,
                      labelMap: labelMap,
                      allLabels: labels,
                    ),
              secondChild: const SizedBox(width: double.infinity),
              crossFadeState: _isOneTimeExpanded
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              duration: const Duration(milliseconds: 240),
            ),
            const SizedBox(height: 14),

            // Completed Section
            SectionHeader(
              title: 'Completed',
              count: completed.length,
              accent: AppColors.orange,
              isExpanded: _isCompletedExpanded,
              onToggleExpand: _toggleCompleted,
            ),
            AnimatedCrossFade(
              firstChild: completed.isEmpty
                  ? const _EmptyHint(text: 'Finished habits show up here.')
                  : _buildGroupedSection(
                      context: context,
                      ref: ref,
                      sectionKey: 'completed',
                      habits: completed,
                      labelMap: labelMap,
                      allLabels: labels,
                    ),
              secondChild: const SizedBox(width: double.infinity),
              crossFadeState: _isCompletedExpanded
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              duration: const Duration(milliseconds: 240),
            ),
          ],
        );
      },
    );
  }
}

class _LabelGroupView extends StatefulWidget {
  const _LabelGroupView({
    super.key,
    required this.prefKey,
    required this.label,
    required this.habits,
    required this.tileBuilder,
    required this.onCollapse,
  });

  final String prefKey;
  final HabitLabel? label;
  final List<Habit> habits;
  final Widget Function(Habit) tileBuilder;

  /// Called only when the group goes from expanded to collapsed.
  final VoidCallback onCollapse;

  @override
  State<_LabelGroupView> createState() => _LabelGroupViewState();
}

class _LabelGroupViewState extends State<_LabelGroupView> {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = ExpansionPreferences.instance.getBool(
      widget.prefKey,
      defaultValue: true,
    );
  }

  void _toggle() {
    final wasExpanded = _isExpanded;
    setState(() {
      _isExpanded = !_isExpanded;
    });
    ExpansionPreferences.instance.setBool(widget.prefKey, _isExpanded);
    if (wasExpanded) widget.onCollapse();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabelSubheader(
          label: widget.label,
          count: widget.habits.length,
          isExpanded: _isExpanded,
          onToggleExpand: _toggle,
        ),
        const SizedBox(height: 4),
        AnimatedCrossFade(
          firstChild: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < widget.habits.length; i++)
                AnimatedEntrance(
                  delay: Duration(milliseconds: i < 8 ? 50 * i : 400),
                  duration: const Duration(milliseconds: 380),
                  child: widget.tileBuilder(widget.habits[i]),
                ),
            ],
          ),
          secondChild: const SizedBox(width: double.infinity),
          crossFadeState: _isExpanded
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          duration: const Duration(milliseconds: 200),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.task_alt_rounded, size: 56, color: AppColors.accent),
            SizedBox(height: 16),
            Text(
              'No habits yet',
              style: TextStyle(
                color: AppColors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Tap New habit to add your first one.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.raisedShadowSmall,
      ),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.muted, fontSize: 14),
      ),
    );
  }
}

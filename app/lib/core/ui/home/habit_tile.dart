import 'package:flutter/material.dart';
import 'package:habit_me/core/theme/app_colors.dart';
import 'package:habit_me/core/ui/widgets/app_switch.dart';
import 'package:habit_me/core/ui/widgets/countdown_text.dart';
import 'package:habit_me/core/utils/date_utils.dart';
import 'package:habit_me/core/utils/expansion_preferences.dart';
import 'package:habit_me/data/models/habit.dart';
import 'package:habit_me/data/models/label.dart';
import 'package:habit_me/data/models/recurrence.dart';
import 'package:url_launcher/url_launcher.dart';

class HabitTile extends StatefulWidget {
  const HabitTile({
    super.key,
    required this.habit,
    this.label,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    this.collapseSignal = 0,
  });

  final Habit habit;
  final HabitLabel? label;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// Changes when the surrounding label group is collapsed. The tile then
  /// closes itself, so re-expanding the group shows compact tiles again.
  final int collapseSignal;

  @override
  State<HabitTile> createState() => _HabitTileState();
}

class _HabitTileState extends State<HabitTile> {
  late bool _isExpanded;

  Habit get habit => widget.habit;

  @override
  void initState() {
    super.initState();
    _isExpanded = ExpansionPreferences.instance.getBool(
      'tile_${habit.id}',
      defaultValue: false,
    );
  }

  @override
  void didUpdateWidget(covariant HabitTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.collapseSignal != oldWidget.collapseSignal && _isExpanded) {
      _isExpanded = false;
      ExpansionPreferences.instance.setBool('tile_${habit.id}', false);
    }
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
    ExpansionPreferences.instance.setBool('tile_${habit.id}', _isExpanded);
  }

  Future<void> _openLink() async {
    final link = habit.link;
    if (link == null) return;
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('Could not open link')));
    }
  }

  DateTime? get _relevantNextDate {
    DateTime? minuteOf(DateTime? dt) => dt == null
        ? null
        : DateTime(dt.year, dt.month, dt.day, dt.hour, dt.minute);
    if (habit.isRecurring) {
      return minuteOf(habit.nextDueAt);
    }
    // Hide next date for completed one-time habits
    if (habit.isDone) return null;
    return minuteOf(habit.oneTimeAt);
  }

  /// Collapsed-tile schedule info, one entry per line so the recurrence rule
  /// and the next occurrence never share a single line.
  List<String> get _summaryLines {
    final recurrence = habit.recurrence;
    if (recurrence == null) {
      if (habit.isDone) {
        return [
          habit.completedAt != null
              ? 'Completed ${AppDateUtils.formatRelativeDateTime(habit.completedAt!)}'
              : 'Completed',
        ];
      }
      if (habit.oneTimeAt != null) {
        return [
          'Scheduled: ${AppDateUtils.formatRelativeDateTime(habit.oneTimeAt!)}',
        ];
      }
      return const ['One-time habit'];
    }

    return [
      recurrence.label,
      if (habit.nextDueAt != null)
        'Next: ${AppDateUtils.formatRelativeDateTime(habit.nextDueAt!)}',
    ];
  }

  Widget _limitPill({
    required Recurrence recurrence,
    required int? remaining,
    required Color color,
  }) {
    final finished = remaining == 0;
    final text = remaining == null
        ? '∞'
        : finished
        ? 'Complete'
        : '$remaining×';
    return Tooltip(
      message: remaining == null
          ? 'Repeats forever'
          : '${recurrence.count! - remaining}/${recurrence.count} Completed',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              remaining == null
                  ? Icons.all_inclusive_rounded
                  : finished
                  ? Icons.check_rounded
                  : Icons.repeat_rounded,
              size: 11,
              color: color,
            ),
            const SizedBox(width: 3),
            Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirm(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: AlertDialog(
          scrollable: true,
          backgroundColor: AppColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Delete habit?'),
          content: Text(
            habit.name,
            style: const TextStyle(color: AppColors.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.white),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'Delete',
                style: TextStyle(color: AppColors.white),
              ),
            ),
          ],
        ),
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final note = habit.description?.trim();
    // Theme color: If label has color use it, otherwise neutral grey (muted)
    final themeColor = label?.color != null
        ? Color(label!.color!)
        : AppColors.accentDeep;
    final done = habit.isDone;
    final strike = done && habit.isOneTime;
    final nextTarget = _relevantNextDate;
    final recurrence = habit.recurrence;
    final remaining = recurrence?.remaining(habit.anchorAt, DateTime.now());

    // Label colour blended over the card so the sweep stays opaque: mixing an
    // opaque and a translucent colour would dip towards transparency instead
    // of fading into the card.
    Color tint(double alpha) =>
        Color.alphaBlend(themeColor.withValues(alpha: alpha), AppColors.card);

    return Dismissible(
      key: ValueKey('dismiss_${habit.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirm(context),
      onDismissed: (_) => widget.onDelete(),
      background: const Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: EdgeInsets.only(right: 24),
          child: Icon(Icons.delete_outline_rounded, color: AppColors.muted),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _toggleExpanded,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              gradient: label?.color != null
                  ? LinearGradient(
                      // Left to right sweep: the label colour holds across
                      // most of the card, then fades out softly near the edge.
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        tint(0.16),
                        tint(0.16),
                        tint(0.06),
                        AppColors.card,
                      ],
                      stops: const [0.0, 0.6, 0.84, 1.0],
                    )
                  : null,
              color: label?.color != null ? null : AppColors.card,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                ...AppColors.raisedShadow,
                if (_isExpanded && label?.color != null)
                  BoxShadow(
                    color: themeColor.withValues(alpha: 0.16),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Icon + Name & Subtitle + Action Buttons
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: done
                              ? const [
                                  AppColors.surfaceLight,
                                  AppColors.surface,
                                ]
                              : [
                                  themeColor.withValues(alpha: 0.30),
                                  themeColor.withValues(alpha: 0.10),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: AppColors.raisedShadowSmall,
                      ),
                      child: Icon(
                        habit.isRecurring
                            ? Icons.repeat_rounded
                            : Icons.flag_outlined,
                        size: 20,
                        color: done ? AppColors.muted : themeColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            habit.name,
                            style: TextStyle(
                              color: done ? AppColors.muted : AppColors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                              decoration: strike
                                  ? TextDecoration.lineThrough
                                  : null,
                              decorationColor: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (final line in _summaryLines)
                                      Text(
                                        line,
                                        style: const TextStyle(
                                          color: AppColors.white,
                                          fontSize: 12.5,
                                          height: 1.25,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (recurrence != null) ...[
                                const SizedBox(width: 6),
                                _limitPill(
                                  recurrence: recurrence,
                                  remaining: remaining,
                                  color: done ? AppColors.muted : themeColor,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit habit',
                      visualDensity: VisualDensity.compact,
                      onPressed: widget.onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 19),
                    ),
                    AppSwitch(value: done, onChanged: (_) => widget.onToggle()),
                  ],
                ),

                // Expanded Section: Next Due Date & Live Countdown Timer & Label info
                AnimatedCrossFade(
                  firstChild: const SizedBox(width: double.infinity),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppColors.raisedShadowSmall,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          gradient: label?.color != null
                              ? LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color.alphaBlend(
                                      themeColor.withValues(alpha: 0.14),
                                      const Color(0xFF1B2620),
                                    ),
                                    const Color(0xFF141C17),
                                  ],
                                )
                              : AppColors.surfaceGradient,
                        ),
                        child: Stack(
                          children: [
                            Padding(
                              padding: EdgeInsets.only(
                                right: habit.link != null ? 58 : 28,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (note != null && note.isNotEmpty) ...[
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.notes_rounded,
                                          size: 15,
                                          color: themeColor,
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Note:',
                                          style: TextStyle(
                                            color: AppColors.muted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    SelectableText(
                                      note,
                                      style: const TextStyle(
                                        color: AppColors.white,
                                        fontSize: 12.5,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  if (nextTarget != null) ...[
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.schedule_rounded,
                                          size: 15,
                                          color: themeColor,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          habit.isRecurring
                                              ? (done
                                                    ? 'Next occurrence:'
                                                    : 'Due date:')
                                              : 'Scheduled date:',
                                          style: const TextStyle(
                                            color: AppColors.muted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            AppDateUtils.formatDateTime(
                                              nextTarget,
                                            ),
                                            style: const TextStyle(
                                              color: AppColors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.timer_outlined,
                                              size: 15,
                                              color: themeColor,
                                            ),
                                            const SizedBox(width: 6),
                                            const Text(
                                              'Countdown:',
                                              style: TextStyle(
                                                color: AppColors.muted,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        CountdownText(
                                          targetDate: nextTarget,
                                          textStyle: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ] else if (done &&
                                      habit.completedAt != null) ...[
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.check_circle_outline_rounded,
                                          size: 15,
                                          color: AppColors.green,
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Completed at:',
                                          style: TextStyle(
                                            color: AppColors.muted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            AppDateUtils.formatDateTime(
                                              habit.completedAt!,
                                            ),
                                            style: const TextStyle(
                                              color: AppColors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ] else if (!habit.isRecurring) ...[
                                    const Row(
                                      children: [
                                        Icon(
                                          Icons.info_outline_rounded,
                                          size: 15,
                                          color: AppColors.muted,
                                        ),
                                        SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'No specific target time set',
                                            style: TextStyle(
                                              color: AppColors.muted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (recurrence != null) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.repeat_rounded,
                                          size: 15,
                                          color: themeColor,
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Repeats:',
                                          style: TextStyle(
                                            color: AppColors.muted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            recurrence.label,
                                            style: const TextStyle(
                                              color: AppColors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Icon(
                                          remaining == null
                                              ? Icons.all_inclusive_rounded
                                              : Icons.event_repeat_rounded,
                                          size: 15,
                                          color: themeColor,
                                        ),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Progress:',
                                          style: TextStyle(
                                            color: AppColors.muted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            remaining == null
                                                ? 'Unlimited'
                                                : '${recurrence.count! - remaining}/${recurrence.count} Completed',
                                            style: const TextStyle(
                                              color: AppColors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: Center(
                                      child: Tooltip(
                                        message: habit.notify
                                            ? 'Notifications enabled'
                                            : 'Notifications disabled',
                                        child: Icon(
                                          habit.notify
                                              ? Icons
                                                    .notifications_active_rounded
                                              : Icons.notifications_off_rounded,
                                          size: 17,
                                          color: habit.notify
                                              ? AppColors.green
                                              : AppColors.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (habit.link != null) ...[
                                    const SizedBox(width: 4),
                                    SizedBox(
                                      width: 26,
                                      height: 26,
                                      child: IconButton(
                                        tooltip: 'Open link',
                                        padding: EdgeInsets.zero,
                                        constraints:
                                            const BoxConstraints.tightFor(
                                              width: 26,
                                              height: 26,
                                            ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: _openLink,
                                        icon: Icon(
                                          Icons.open_in_new_rounded,
                                          size: 16,
                                          color: themeColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  crossFadeState: _isExpanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 220),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

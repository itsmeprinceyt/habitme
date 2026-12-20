import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:habit_me/data/services/notification_service.dart';
import 'package:intl/intl.dart';
import 'package:habit_me/core/logic/providers.dart';
import 'package:habit_me/core/theme/app_colors.dart';
import 'package:habit_me/core/theme/label_palette.dart';
import 'package:habit_me/core/ui/habit_form/recurrence_picker.dart';
import 'package:habit_me/core/ui/widgets/app_switch.dart';
import 'package:habit_me/data/models/habit.dart';
import 'package:habit_me/data/models/label.dart';
import 'package:habit_me/data/models/recurrence.dart';

const _sectionLabelStyle = TextStyle(
  color: AppColors.muted,
  fontSize: 11.5,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.1,
);

class HabitFormSheet extends ConsumerStatefulWidget {
  const HabitFormSheet({super.key, this.habit});

  final Habit? habit;

  /// Shows the habit creation / editing modal as a responsive center popup dialog.
  static Future<void> show(BuildContext context, {Habit? habit}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => HabitFormSheet(habit: habit),
    );
  }

  @override
  ConsumerState<HabitFormSheet> createState() => _HabitFormSheetState();
}

class _HabitFormSheetState extends ConsumerState<HabitFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _linkController;
  String? _selectedLabelId;
  late bool _isRecurring;
  late bool _notify;
  late DateTime _oneTimeAt;
  late DateTime _recurringAt;
  Recurrence? _recurrence;
  bool _saving = false;

  bool get _isEditing => widget.habit != null;

  static DateTime _minuteOf(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day, dt.hour, dt.minute);

  @override
  void initState() {
    super.initState();
    final habit = widget.habit;
    _nameController = TextEditingController(text: habit?.name ?? '');
    _descriptionController = TextEditingController(
      text: habit?.description ?? '',
    );
    _linkController = TextEditingController(text: habit?.link ?? '');
    _selectedLabelId = habit?.labelId;
    _isRecurring = habit?.isRecurring ?? true;
    _notify = habit?.notify ?? true;
    _recurrence =
        habit?.recurrence ??
        const Recurrence(unit: RecurUnit.days, interval: 1);
    _oneTimeAt = _minuteOf(
      habit?.oneTimeAt ?? DateTime.now().add(const Duration(hours: 1)),
    );
    _recurringAt = _minuteOf(habit?.anchorAt ?? DateTime.now());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _oneTimeAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: _pickerTheme,
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_oneTimeAt),
      builder: _pickerTheme,
    );
    if (pickedTime == null || !mounted) return;

    setState(() {
      _oneTimeAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });

    if (_oneTimeAt.isBefore(now)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Note: This target time is set in the past.'),
        ),
      );
    }
  }

  Future<void> _pickRecurringDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _recurringAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: _pickerTheme,
    );

    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_recurringAt),
      builder: _pickerTheme,
    );

    if (pickedTime == null || !mounted) return;

    setState(() {
      _recurringAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Widget _pickerTheme(BuildContext context, Widget? child) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme
            .copyWith(primary: AppColors.accent, surface: AppColors.card),
      ),
      child: child!,
    );
  }

  Future<void> _quickCreateLabel() async {
    final nameController = TextEditingController();
    var selectedColor = labelColorPalette.first.toARGB32();

    final result = await showDialog<Object>(
      context: context,
      builder: (ctx) => SafeArea(
        child: StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            scrollable: true,
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text('Create New Label'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Health, Work, Morning',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Color',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: labelColorPalette.map((c) {
                    final isSel = selectedColor == c.toARGB32();
                    return InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          setDialogState(() => selectedColor = c.toARGB32()),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: isSel
                              ? Border.all(color: AppColors.white, width: 2)
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.white),
                ),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.of(ctx)
                        .pop((nameController.text.trim(), selectedColor)),
                child: const Text(
                  'Create',
                  style: TextStyle(color: AppColors.accent),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (result is (String, int) && result.$1.isNotEmpty) {
      final label = await ref
          .read(labelControllerProvider.notifier)
          .addLabel(result.$1, color: result.$2);
      if (mounted) {
        setState(() {
          _selectedLabelId = label.id;
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    final link = Habit.normalizeLink(_linkController.text);
    final now = DateTime.now();
    final oneTimeAt = _minuteOf(_oneTimeAt);
    final recurringAt = _minuteOf(_recurringAt);
    final recurrence = _isRecurring ? _recurrence : null;

    if (_isRecurring && recurrence == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter how often this habit repeats.')),
      );
      return;
    }
    if (!_isRecurring && _notify && !oneTimeAt.isAfter(now)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please choose a reminder time in the future.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      // Request permissions directly from the user's Save action.
      if (_notify) {
        try {
          await NotificationService.instance.ensurePermissions();
        } catch (e) {
          debugPrint('Notification permission error: $e');
        }
      }

      final existing = widget.habit;
      if (existing == null) {
        final habit = Habit.create(
          name: name,
          description: description,
          link: link,
          labelId: _selectedLabelId,
          recurrence: recurrence,
          notify: _notify,
          oneTimeAt: _isRecurring ? null : oneTimeAt,
          anchorAt: _isRecurring ? recurringAt : now,
          now: now,
        );
        await ref.read(habitControllerProvider.notifier).add(habit);
      } else {
        // Compared as a whole so changing only the repeat limit also re-arms
        // the schedule from the current start time.
        final recurrenceChanged = existing.recurrence != recurrence;

        final typeChanged = existing.isRecurring != _isRecurring;
        final anchorChanged =
            _isRecurring && !existing.anchorAt.isAtSameMomentAs(recurringAt);

        // First time a repeat limit is added to an unlimited habit: the old
        // anchor can be far in the past, which would make the new limit look
        // already used up. Start the counted series from the next upcoming
        // occurrence instead (unless the user picked a new start time).
        final countJustSet =
            existing.isRecurring &&
            existing.recurrence != null &&
            existing.recurrence!.count == null &&
            recurrence?.count != null;
        final restartSeries = countJustSet && !anchorChanged;
        final nextOccurrence = restartSeries
            ? existing.recurrence!.nextAfter(existing.anchorAt, now)
            : null;

        final resetSchedule =
            typeChanged || recurrenceChanged || anchorChanged || restartSeries;

        final anchor = !_isRecurring
            ? existing.anchorAt
            : nextOccurrence != null
            ? _minuteOf(nextOccurrence)
            : recurringAt;
        final nextDue = recurrence == null
            ? null
            : (resetSchedule || existing.nextDueAt == null
                  ? recurrence.nextAfter(anchor, now)
                  : existing.nextDueAt);

        final resetDone = typeChanged || restartSeries;
        final updated = existing.copyWith(
          name: name,
          description: () => description.isEmpty ? null : description,
          link: () => link,
          labelId: () => _selectedLabelId,
          recurrence: () => recurrence,
          notify: _notify,
          oneTimeAt: () => _isRecurring ? null : oneTimeAt,
          anchorAt: anchor,
          nextDueAt: () => nextDue,
          isDone: resetDone ? false : existing.isDone,
          completedAt: () => resetDone ? null : existing.completedAt,
          updatedAt: now,
        );
        await ref.read(habitControllerProvider.notifier).updateHabit(updated);
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Habit updated' : 'Habit created')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save habit: $error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final existing = widget.habit;
    if (existing == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => SafeArea(
        child: AlertDialog(
          scrollable: true,
          backgroundColor: AppColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Delete habit?'),
          content: Text(
            '"${existing.name}" will be permanently removed.',
            style: const TextStyle(color: AppColors.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.white),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.white),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _saving = true);
    try {
      await ref.read(habitControllerProvider.notifier).delete(existing.id);
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Habit deleted')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Could not delete habit: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isCompact = mediaQuery.size.width < 420;
    final labelsAsync = ref.watch(labelControllerProvider);
    final labels = labelsAsync.value ?? const <HabitLabel>[];

    return SafeArea(
      child: Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: EdgeInsets.symmetric(
          horizontal: isCompact ? 16 : 24,
          vertical: 24,
        ),
        elevation: 24,
        shadowColor: Colors.black,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                  decoration: const BoxDecoration(color: AppColors.card),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: AppColors.accentGradient,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.2),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(
                          _isEditing
                              ? Icons.edit_note_rounded
                              : Icons.add_task_rounded,
                          color: AppColors.black,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _isEditing ? 'Edit Habit' : 'Create New Habit',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Form Body
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Habit Name
                          const Text(
                            'HABIT TITLE',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _nameController,
                            autofocus: !_isEditing,
                            maxLength: 100,
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 15,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  'e.g. Drink 2L water, Morning run, Read book',
                              hintStyle: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 13.5,
                              ),
                              filled: true,
                              fillColor: AppColors.card,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppColors.accentDeep,
                                  width: 1.4,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please name your habit';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),

                          // Optional note shown on the expanded habit tile
                          const Text(
                            'DESCRIPTION / NOTES (OPTIONAL)',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _descriptionController,
                            minLines: 2,
                            maxLines: 4,
                            maxLength: 300,
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  'Why this matters, or a short reminder note',
                              hintStyle: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                              ),
                              filled: true,
                              fillColor: AppColors.card,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppColors.accentDeep,
                                  width: 1.4,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Optional link shown on the expanded habit tile
                          const Text(
                            'LINK (OPTIONAL)',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _linkController,
                            keyboardType: TextInputType.url,
                            autocorrect: false,
                            maxLength: 500,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              hintText: 'https://example.com',
                              hintStyle: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                              ),
                              prefixIcon: const Icon(
                                Icons.link_rounded,
                                color: AppColors.muted,
                                size: 19,
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                              filled: true,
                              fillColor: AppColors.card,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: AppColors.accentDeep,
                                  width: 1.4,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return null;
                              }
                              if (Habit.normalizeLink(value) == null) {
                                return 'Enter a valid link';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),

                          // Label selection row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'LABEL / GROUP',
                                style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              InkWell(
                                onTap: _quickCreateLabel,
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: 2,
                                    horizontal: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.add_rounded,
                                        size: 14,
                                        color: AppColors.white,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'New Label',
                                        style: TextStyle(
                                          color: AppColors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _labelChip(
                                  labelId: null,
                                  name: 'None',
                                  color: null,
                                  isSelected: _selectedLabelId == null,
                                  onSelect: () =>
                                      setState(() => _selectedLabelId = null),
                                ),
                                for (final l in labels) ...[
                                  const SizedBox(width: 8),
                                  _labelChip(
                                    labelId: l.id,
                                    name: l.name,
                                    color: l.color != null
                                        ? Color(l.color!)
                                        : AppColors.muted,
                                    isSelected: _selectedLabelId == l.id,
                                    onSelect: () =>
                                        setState(() => _selectedLabelId = l.id),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Frequency (Habit Type - Neutral stone black design)
                          const Text(
                            'FREQUENCY',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _TypeSelectionCard(
                                  title: 'Recurring',
                                  subtitle: 'Repeats periodically',
                                  icon: Icons.repeat_rounded,
                                  isSelected: _isRecurring,
                                  onTap: () =>
                                      setState(() => _isRecurring = true),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _TypeSelectionCard(
                                  title: 'One-Time',
                                  subtitle: 'Single target event',
                                  icon: Icons.flag_outlined,
                                  isSelected: !_isRecurring,
                                  onTap: () =>
                                      setState(() => _isRecurring = false),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Time & Schedule Section
                          if (_isRecurring) ...[
                            Container(
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLight,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.repeat_rounded,
                                        size: 15,
                                        color: AppColors.accent,
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'REPEAT',
                                        style: _sectionLabelStyle,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  RecurrencePicker(
                                    initialValue: _recurrence,
                                    onChanged: (value) {
                                      setState(() => _recurrence = value);
                                    },
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.only(top: 14),
                                    child: Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: AppColors.border,
                                    ),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: _pickRecurringDateTime,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.event_rounded,
                                            size: 15,
                                            color: AppColors.accent,
                                          ),
                                          const SizedBox(width: 6),
                                          const Text(
                                            'STARTS',
                                            style: _sectionLabelStyle,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              DateFormat('EEE, d MMM · hh:mm a')
                                                  .format(_recurringAt),
                                              style: const TextStyle(
                                                color: AppColors.white,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.edit_calendar_outlined,
                                            size: 16,
                                            color: AppColors.muted,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            const Text(
                              'SCHEDULED TIME',
                              style: _sectionLabelStyle,
                            ),
                            const SizedBox(height: 8),
                            _DateTimeButton(
                              dateTime: _oneTimeAt,
                              onTap: _pickDateTime,
                            ),
                          ],

                          const SizedBox(height: 18),

                          // Notification Toggle
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color:
                                        (_notify
                                                ? AppColors.white
                                                : AppColors.muted)
                                            .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    _notify
                                        ? Icons.notifications_active_rounded
                                        : Icons.notifications_off_outlined,
                                    color: _notify
                                        ? AppColors.white
                                        : AppColors.muted,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Remind Me',
                                        style: TextStyle(
                                          color: AppColors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        _notify
                                            ? 'Notification will be sent'
                                            : 'No notifications',
                                        style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AppSwitch(
                                  value: _notify,
                                  onChanged: (value) {
                                    setState(() => _notify = value);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Footer Actions
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                  decoration: const BoxDecoration(color: AppColors.card),
                  child: Row(
                    children: [
                      if (_isEditing) ...[
                        IconButton(
                          tooltip: 'Delete Habit',
                          onPressed: _saving ? null : _delete,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.surfaceLight,
                            foregroundColor: AppColors.muted,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: _saving ? null : AppColors.accentGradient,
                            color: _saving ? AppColors.surfaceLight : null,
                            boxShadow: _saving
                                ? null
                                : [
                                    BoxShadow(
                                      color: AppColors.accent.withValues(
                                        alpha: 0.25,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                          ),
                          child: FilledButton(
                            onPressed: _saving ? null : _save,
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              foregroundColor: AppColors.black,
                              disabledForegroundColor: AppColors.faint,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _saving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.muted,
                                    ),
                                  )
                                : Text(
                                    _isEditing
                                        ? 'Save Changes'
                                        : 'Create Habit',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _labelChip({
    required String? labelId,
    required String name,
    required Color? color,
    required bool isSelected,
    required VoidCallback onSelect,
  }) {
    final chipColor = color ?? AppColors.muted;
    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (color ?? AppColors.accent).withValues(alpha: 0.14)
              : AppColors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? (color ?? AppColors.accent).withValues(alpha: 0.55)
                : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (color != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: chipColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              name,
              style: TextStyle(
                color: isSelected ? AppColors.accent : AppColors.muted,
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeSelectionCard extends StatelessWidget {
  const _TypeSelectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.accent.withValues(alpha: 0.08)
              : AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? AppColors.accent.withValues(alpha: 0.45)
                : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected ? AppColors.accent : AppColors.muted,
                ),
                const Spacer(),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 16,
                  color: isSelected ? AppColors.accent : AppColors.muted,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? AppColors.white : AppColors.muted,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateTimeButton extends StatelessWidget {
  const _DateTimeButton({required this.dateTime, required this.onTap});

  final DateTime dateTime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_month_outlined,
              color: AppColors.accent,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                DateFormat('EEE, d MMM yyyy · hh:mm a').format(dateTime),
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
            const Icon(
              Icons.edit_calendar_outlined,
              size: 18,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

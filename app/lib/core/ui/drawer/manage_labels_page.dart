import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:habit_me/core/constants/app_constants.dart';
import 'package:habit_me/core/logic/providers.dart';
import 'package:habit_me/core/theme/app_colors.dart';
import 'package:habit_me/core/theme/label_palette.dart';
import 'package:habit_me/data/models/label.dart';

class ManageLabelsPage extends ConsumerStatefulWidget {
  const ManageLabelsPage({super.key});

  @override
  ConsumerState<ManageLabelsPage> createState() => _ManageLabelsPageState();
}

class _ManageLabelsPageState extends ConsumerState<ManageLabelsPage> {
  final _nameController = TextEditingController();
  int? _selectedColor = AppColors.green.toARGB32();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _createLabel() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    try {
      await ref
          .read(labelControllerProvider.notifier)
          .addLabel(name, color: _selectedColor);
      _nameController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Created label "$name"')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not create label: $e')));
      }
    }
  }

  Future<void> _editLabel(HabitLabel label) async {
    final editController = TextEditingController(text: label.name);
    var color = label.color ?? AppColors.green.toARGB32();

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            scrollable: true,
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text('Edit Label'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: editController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Label Name',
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
                    final isSel = color == c.toARGB32();
                    return InkWell(
                      onTap: () => setDialogState(() => color = c.toARGB32()),
                      child: Container(
                        width: 28,
                        height: 28,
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
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.white),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text(
                  'Save',
                  style: TextStyle(color: AppColors.accent),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (updated == true && editController.text.trim().isNotEmpty) {
      await ref
          .read(labelControllerProvider.notifier)
          .updateLabel(
            label.copyWith(name: editController.text.trim(), color: color),
          );
    }
  }

  Future<void> _deleteLabel(HabitLabel label) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: AlertDialog(
          scrollable: true,
          backgroundColor: AppColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Delete label?'),
          content: Text(
            'Habits with "${label.name}" will remain, but will no longer have this label.',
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
                style: TextStyle(color: AppColors.orange),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await ref.read(labelControllerProvider.notifier).deleteLabel(label.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labelsAsync = ref.watch(labelControllerProvider);
    final labels = labelsAsync.value ?? const <HabitLabel>[];
    final habits = ref.watch(habitControllerProvider).value ?? const [];
    final assignedCounts = <String, int>{};
    for (final habit in habits) {
      final labelId = habit.labelId;
      if (labelId != null) {
        assignedCounts[labelId] = (assignedCounts[labelId] ?? 0) + 1;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Labels')),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.backdropGradient),
        child: SafeArea(
          top: false,
          bottom: true,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppConstants.pagePadding,
              12,
              AppConstants.pagePadding,
              32,
            ),
            children: [
              // Create new label card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'New Label',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nameController,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _createLabel(),
                            style: const TextStyle(color: AppColors.white),
                            decoration: const InputDecoration(
                              hintText: 'e.g. Fitness, Study',
                              hintStyle: TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                              ),
                              fillColor: AppColors.card,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Add Label',
                          onPressed: _createLabel,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: AppColors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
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
                        final isSel = _selectedColor == c.toARGB32();
                        return InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () {
                            setState(() => _selectedColor = c.toARGB32());
                          },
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
              ),
              const SizedBox(height: 22),

              // Labels list header
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'YOUR LABELS',
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${labels.length}',
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (labels.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: AppColors.raisedShadowSmall,
                  ),
                  child: const Text(
                    'No labels created yet.\nCreate your first label above.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 13.5),
                  ),
                )
              else
                for (final label in labels) ...[
                  _LabelRow(
                    label: label,
                    assigned: assignedCounts[label.id] ?? 0,
                    onEdit: () => _editLabel(label),
                    onDelete: () => _deleteLabel(label),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LabelRow extends StatelessWidget {
  const _LabelRow({
    required this.label,
    required this.assigned,
    required this.onEdit,
    required this.onDelete,
  });

  final HabitLabel label;
  final int assigned;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = label.color != null ? Color(label.color!) : AppColors.green;

    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$assigned ${assigned == 1 ? 'habit' : 'habits'} assigned',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            icon: const Icon(
              Icons.edit_outlined,
              size: 18,
              color: AppColors.muted,
            ),
            onPressed: onEdit,
          ),
          const SizedBox(width: 2),
          IconButton(
            tooltip: 'Delete',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: AppColors.orange,
            ),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

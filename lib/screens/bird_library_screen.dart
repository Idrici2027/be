import 'package:flutter/material.dart';

import '../design/tokens.dart';
import '../models/bird_recording.dart';
import '../services/bird_library_store.dart';
import '../widgets/bird_photo_cover.dart';
import 'bird_comparison_screen.dart';
import 'bird_recording_detail_screen.dart';

class BirdLibraryScreen extends StatefulWidget {
  const BirdLibraryScreen({
    super.key,
    this.store,
    this.comparisonScreenBuilder,
  });

  final BirdLibraryStore? store;
  final Widget Function(BirdRecording first, BirdRecording second)?
  comparisonScreenBuilder;

  @override
  State<BirdLibraryScreen> createState() => _BirdLibraryScreenState();
}

class _BirdLibraryScreenState extends State<BirdLibraryScreen> {
  late final Future<BirdLibraryStore> _storeFuture;
  late Future<List<BirdRecording>> _recordsFuture;
  final Set<String> _selectedIds = <String>{};
  final Set<String> _deletingIds = <String>{};

  @override
  void initState() {
    super.initState();
    final store = widget.store;
    _storeFuture = store == null
        ? BirdLibraryStore.open()
        : Future.value(store);
    _recordsFuture = _loadRecords();
  }

  Future<List<BirdRecording>> _loadRecords() async =>
      (await _storeFuture).load();

  void _refresh() => setState(() => _recordsFuture = _loadRecords());

  void _toggleSelection(BirdRecording recording) {
    setState(() {
      if (_selectedIds.contains(recording.id)) {
        _selectedIds.remove(recording.id);
      } else if (_selectedIds.length < 2) {
        _selectedIds.add(recording.id);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اختر تسجيلين فقط للمقارنة.')),
        );
      }
    });
  }

  Future<void> _openDetails(BirdRecording recording) async {
    final store = await _storeFuture;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            BirdRecordingDetailScreen(recording: recording, store: store),
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _confirmDelete(BirdRecording recording) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف التسجيل؟'),
        content: Text(
          'سيُحذف تسجيل «${recording.birdName}» وصورته المحلية من هذا الجهاز.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton.tonal(
            key: Key('confirm-delete-${recording.id}'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    setState(() => _deletingIds.add(recording.id));
    try {
      await (await _storeFuture).deleteRecording(recording.id);
      if (!mounted) return;
      setState(() {
        _selectedIds.remove(recording.id);
        _deletingIds.remove(recording.id);
        _recordsFuture = _loadRecords();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حُذف تسجيل «${recording.birdName}».')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _deletingIds.remove(recording.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حذف التسجيل من التخزين المحلي.')),
      );
    }
  }

  Future<void> _compare(List<BirdRecording> records) async {
    final selected = records
        .where((record) => _selectedIds.contains(record.id))
        .toList(growable: false);
    if (selected.length != 2) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            widget.comparisonScreenBuilder?.call(selected[0], selected[1]) ??
            BirdComparisonScreen(first: selected[0], second: selected[1]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مكتبة التسجيلات'), centerTitle: false),
      body: SafeArea(
        child: FutureBuilder<List<BirdRecording>>(
          future: _recordsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _LibraryMessage(
                icon: Icons.error_outline_rounded,
                title: 'تعذّر فتح المكتبة',
                message: 'تحقق من مساحة التخزين ثم أعد المحاولة.',
                actionLabel: 'إعادة المحاولة',
                onAction: _refresh,
              );
            }
            final records = snapshot.data ?? const <BirdRecording>[];
            if (records.isEmpty) {
              return _LibraryMessage(
                icon: Icons.graphic_eq_rounded,
                title: 'لا توجد تسجيلات محفوظة بعد',
                message:
                    'بعد إيقاف التسجيل، أضف اسماً وصورة اختيارية ليظهر هنا.',
              );
            }
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 18, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${records.length} تسجيل${records.length == 1 ? '' : 'ات'} محفوظة على هذا الجهاز',
                          style: const TextStyle(
                            color: MantiqColors.secondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Text(
                        'للمقارنة ${_selectedIds.length}/2',
                        style: const TextStyle(
                          color: MantiqColors.quiet,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    key: const Key('bird-recording-library'),
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      2,
                      16,
                      14,
                    ),
                    itemCount: records.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final recording = records[index];
                      return _BirdRecordingCard(
                        recording: recording,
                        selected: _selectedIds.contains(recording.id),
                        deleting: _deletingIds.contains(recording.id),
                        onSelect: () => _toggleSelection(recording),
                        onOpen: () => _openDetails(recording),
                        onDelete: () => _confirmDelete(recording),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('compare-birds'),
                      onPressed: _selectedIds.length == 2
                          ? () => _compare(records)
                          : null,
                      icon: const Icon(Icons.compare_arrows_rounded),
                      label: Text(
                        _selectedIds.length == 2
                            ? 'قارن التسجيلين'
                            : 'اختر تسجيلين للمقارنة',
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BirdRecordingCard extends StatelessWidget {
  const _BirdRecordingCard({
    required this.recording,
    required this.selected,
    required this.deleting,
    required this.onSelect,
    required this.onOpen,
    required this.onDelete,
  });

  final BirdRecording recording;
  final bool selected;
  final bool deleting;
  final VoidCallback onSelect;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: MantiqColors.raised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              BirdPhotoCover(
                imagePath: recording.imagePath,
                title: recording.birdName,
                height: 126,
              ),
              PositionedDirectional(
                top: 3,
                end: 4,
                child: Material(
                  color: MantiqColors.canvas.withValues(alpha: 0.78),
                  shape: const CircleBorder(),
                  child: Checkbox(
                    key: Key('select-${recording.id}'),
                    value: selected,
                    onChanged: (_) => onSelect(),
                    semanticLabel: 'اختيار ${recording.birdName} للمقارنة',
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              PositionedDirectional(
                top: 3,
                start: 4,
                child: Material(
                  color: MantiqColors.canvas.withValues(alpha: 0.82),
                  shape: const CircleBorder(),
                  child: IconButton(
                    key: Key('delete-${recording.id}'),
                    tooltip: 'حذف التسجيل',
                    visualDensity: VisualDensity.compact,
                    onPressed: deleting ? null : onDelete,
                    icon: deleting
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.delete_outline_rounded,
                            color: MantiqColors.recording,
                            size: 19,
                          ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _TinyMetric(
                        label: 'المدة',
                        value: _formatDuration(recording.durationMs),
                      ),
                      _TinyMetric(
                        label: 'قمة التردد',
                        value: recording.peakFrequencyHz == null
                            ? 'غير متاح'
                            : '${recording.peakFrequencyHz!.round()} Hz',
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('التفاصيل'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(int milliseconds) {
    final duration = Duration(milliseconds: milliseconds);
    return '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
  }
}

class _TinyMetric extends StatelessWidget {
  const _TinyMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: const TextStyle(color: MantiqColors.quiet, fontSize: 9),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        textDirection: TextDirection.ltr,
        style: const TextStyle(
          color: MantiqColors.ink,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}

class _LibraryMessage extends StatelessWidget {
  const _LibraryMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: MantiqColors.signal, size: 30),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: MantiqColors.ink,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: MantiqColors.secondary,
              fontSize: 12,
              height: 1.65,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}

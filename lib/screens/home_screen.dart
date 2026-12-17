import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'memo_screen.dart';
import 'record_screen.dart';
import 'schedule_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  Future<void> _write(BuildContext context, RecordType type) async {
    if (store.students.isEmpty) {
      showMessage(context, '먼저 학생을 등록해 주세요.');
      onOpenTab(1);
      return;
    }
    final student = await pickStudent(context);
    if (student == null || !context.mounted) return;
    await push<void>(context, RecordEditScreen(student: student, type: type));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(formatDate(DateTime.now()))),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final today = store.schedulesOn(DateTime.now());
        final recent = store.records.take(5).toList();
        final pinned = store.memos.where((m) => m.pinned).take(3).toList();
        return PageBody(
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                _QuickButton(
                  icon: Icons.edit_note,
                  label: '활동 기록',
                  onTap: () => _write(context, RecordType.activity),
                ),
                const SizedBox(width: 10),
                _QuickButton(
                  icon: Icons.forum_outlined,
                  label: '상담 기록',
                  onTap: () => _write(context, RecordType.counsel),
                ),
                const SizedBox(width: 10),
                _QuickButton(
                  icon: Icons.sticky_note_2_outlined,
                  label: '메모',
                  onTap: () => push<void>(context, const MemoEditScreen()),
                ),
              ],
            ),
            SectionTitle(
              '오늘 일정',
              trailing: TextButton.icon(
                onPressed: () => push<void>(
                  context,
                  ScheduleEditScreen(day: DateTime.now()),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('일정 추가'),
              ),
            ),
            if (today.isEmpty) const EmptyNote('오늘은 일정이 없습니다.'),
            for (final s in today)
              ScheduleTile(
                s,
                onTap: () =>
                    push<void>(context, ScheduleEditScreen(schedule: s)),
              ),
            if (pinned.isNotEmpty) ...[
              const SectionTitle('고정한 메모'),
              for (final m in pinned)
                MemoTile(
                  m,
                  onTap: () => push<void>(context, MemoEditScreen(memo: m)),
                ),
            ],
            const SectionTitle('최근 기록'),
            if (recent.isEmpty) const EmptyNote('학생을 등록하고 첫 기록을 남겨 보세요.'),
            for (final r in recent)
              RecordTile(
                r,
                showName: true,
                onTap: () => openRecord(context, r),
              ),
          ],
        );
      },
    ),
  );
}

class _QuickButton extends StatelessWidget {
  const _QuickButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      color: Palette.ink,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(height: 8),
              Text(label, style: const TextStyle(color: Colors.white)),
            ],
          ),
        ),
      ),
    ),
  );
}

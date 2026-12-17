import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app.dart';
import 'models.dart';
import 'theme.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String message = '',
  required String action,
  bool danger = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: message.isEmpty ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: danger
              ? TextButton.styleFrom(foregroundColor: Palette.danger)
              : null,
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// 전화·문자 앱으로 바로 연결한다.
Future<void> contact(BuildContext context, String scheme, String number) async {
  final uri = Uri(
    scheme: scheme,
    path: number.replaceAll(RegExp(r'[^0-9+]'), ''),
  );
  var opened = false;
  try {
    opened = await launchUrl(uri);
  } on PlatformException {
    opened = false;
  }
  if (!opened && context.mounted) {
    showMessage(context, '이 기기에서는 연결할 수 없습니다.');
  }
}

/// 화면이 넓은 iPad에서도 읽기 편하도록 폭을 제한한다.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.bottom = 96});

  final List<Widget> children;
  final double bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth > 760 ? (box.maxWidth - 720) / 2 : 20.0;
      return ListView(
        padding: EdgeInsets.fromLTRB(side, 8, side, bottom),
        children: children,
      );
    },
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Palette.subtle,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Palette.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding ?? const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(color: Palette.subtle, height: 1.5),
    ),
  );
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: strong ? Palette.subtle : Palette.fill,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: strong ? Colors.white : Palette.ink,
      ),
    ),
  );
}

class Avatar extends StatelessWidget {
  const Avatar(this.student, {super.key, this.size = 44});

  final Student student;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initial = Center(
      child: Text(
        student.name.isEmpty ? '?' : student.name.characters.first,
        style: TextStyle(fontSize: size * .38, color: Palette.subtle),
      ),
    );
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: Palette.fill,
        child: student.photo.isEmpty
            ? initial
            : Image.file(
                photos.file(student.photo),
                fit: BoxFit.cover,
                cacheWidth: 400,
                errorBuilder: (_, _, _) => initial,
              ),
      ),
    );
  }
}

class RecordTile extends StatelessWidget {
  const RecordTile(this.record, {super.key, this.onTap, this.showName = false});

  final Record record;
  final VoidCallback? onTap;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final name = showName ? store.student(record.studentId)?.name : null;
    final body = record.title.isEmpty ? '' : record.content.trim();
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Tag(
                '${record.type.label} · ${record.category}',
                strong: record.type == RecordType.counsel,
              ),
              if (record.withGuardian) ...[
                const SizedBox(width: 6),
                const Tag('보호자'),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  formatDate(record.date),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Palette.subtle),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            [?name, record.heading].join('  '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          if (body.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Palette.subtle, height: 1.45),
            ),
          ],
          if (record.photos.isNotEmpty || record.followUp.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              [
                if (record.photos.isNotEmpty) '사진 ${record.photos.length}장',
                if (record.followUp.isNotEmpty) '후속: ${record.followUp}',
              ].join('  ·  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Palette.subtle),
            ),
          ],
        ],
      ),
    );
  }
}

class ScheduleTile extends StatelessWidget {
  const ScheduleTile(this.schedule, {super.key, this.onTap});

  final Schedule schedule;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final student = store.student(schedule.studentId);
    final detail = [
      formatTime(schedule.start),
      ?student?.name,
      if (schedule.memo.isNotEmpty) schedule.memo.split('\n').first,
    ].join('  ·  ');
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(6, 8, 16, 8),
      child: Row(
        children: [
          Checkbox(
            value: schedule.done,
            onChanged: (v) => store.put(schedule.withDone(v ?? false)),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  schedule.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: schedule.done ? Palette.faint : Palette.ink,
                    decoration: schedule.done
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: Palette.subtle),
                ),
              ],
            ),
          ),
          if (schedule.remindMinutes != null)
            const Icon(
              Icons.notifications_none,
              size: 18,
              color: Palette.faint,
            ),
        ],
      ),
    );
  }
}

/// 눌러서 값을 고르는 입력칸 (날짜, 시간, 학생 등).
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
    this.onClear,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Material(
    color: Palette.surface,
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            const SizedBox(width: 14),
            Icon(icon, size: 20, color: Palette.subtle),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            if (onClear != null)
              IconButton(
                tooltip: '지우기',
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 18),
              ),
          ],
        ),
      ),
    ),
  );
}

/// 하나만 고르는 칩 묶음.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

  final Map<T, String> choices;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final e in choices.entries)
        ChoiceChip(
          label: Text(e.value),
          labelStyle: TextStyle(
            color: e.key == value ? Colors.white : Palette.ink,
          ),
          selected: e.key == value,
          onSelected: (_) => onChanged(e.key),
        ),
    ],
  );
}

/// 저장하지 않고 나가려 할 때 한 번 확인한다.
class LeaveGuard extends StatelessWidget {
  const LeaveGuard({super.key, required this.changed, required this.child});

  final bool Function() changed;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final leave =
          !changed() ||
          await confirm(
            context,
            title: '저장하지 않고 나갈까요?',
            message: '지금 쓴 내용이 사라집니다.',
            action: '나가기',
          );
      if (leave && context.mounted) Navigator.of(context).pop();
    },
    child: child,
  );
}

/// 카메라 또는 사진첩에서 사진 한 장을 가져온다.
Future<String?> pickPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.white,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('카메라로 찍기'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('사진첩에서 고르기'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (source == null) return null;
  try {
    return await photos.pick(source);
  } on PlatformException catch (e) {
    if (context.mounted) {
      showMessage(
        context,
        e.code.contains('denied')
            ? '휴대폰 설정에서 카메라·사진 접근을 허용해 주세요.'
            : '사진을 가져오지 못했습니다.',
      );
    }
  } on FileSystemException {
    if (context.mounted) showMessage(context, '사진을 저장하지 못했습니다.');
  }
  return null;
}

/// 학생 한 명을 고르는 창.
Future<Student?> pickStudent(BuildContext context) => showDialog<Student>(
  context: context,
  builder: (context) => const _StudentPicker(),
);

class _StudentPicker extends StatefulWidget {
  const _StudentPicker();

  @override
  State<_StudentPicker> createState() => _StudentPickerState();
}

class _StudentPickerState extends State<_StudentPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final list = store.students.where((s) => s.name.contains(_query)).toList();
    return AlertDialog(
      title: const Text('학생 고르기'),
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      content: SizedBox(
        width: 400,
        height: 420,
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: '이름 검색',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? const EmptyNote('해당하는 학생이 없습니다.')
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Avatar(list[i], size: 36),
                        title: Text(list[i].name),
                        subtitle: list[i].position.isEmpty
                            ? null
                            : Text(list[i].position),
                        onTap: () => Navigator.pop(context, list[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기'),
        ),
      ],
    );
  }
}

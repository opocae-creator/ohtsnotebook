import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

Future<void> openRecord(BuildContext context, Record record) async {
  final student = store.student(record.studentId);
  if (student == null) return;
  await push<void>(
    context,
    RecordEditScreen(student: student, type: record.type, record: record),
  );
}

/// 활동 기록과 상담 기록을 쓰고 고치는 화면.
class RecordEditScreen extends StatefulWidget {
  const RecordEditScreen({
    super.key,
    required this.student,
    required this.type,
    this.record,
  });

  final Student student;
  final RecordType type;
  final Record? record;

  @override
  State<RecordEditScreen> createState() => _RecordEditScreenState();
}

class _RecordEditScreenState extends State<RecordEditScreen> {
  late final _old = widget.record;
  late final _title = TextEditingController(text: _old?.title);
  late final _content = TextEditingController(text: _old?.content);
  late final _followUp = TextEditingController(text: _old?.followUp);
  late String _category = _old?.category ?? widget.type.categories.first;
  late DateTime _date = _old?.date ?? DateTime.now();
  late bool _withGuardian = _old?.withGuardian ?? false;
  late final List<String> _photos = [...?_old?.photos];
  late final String _before;

  bool get _isCounsel => widget.type == RecordType.counsel;

  String get _state => [
    _title.text, _content.text, _followUp.text, _category, _date, //
    _withGuardian, ..._photos,
  ].join('\u0000');

  @override
  void initState() {
    super.initState();
    _before = _state;
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    _followUp.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(
      () => _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute, //
      ),
    );
  }

  Future<void> _addPhoto() async {
    final name = await pickPhoto(context);
    if (name != null && mounted) setState(() => _photos.add(name));
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty && _content.text.trim().isEmpty) {
      showMessage(context, '제목이나 내용을 적어 주세요.');
      return;
    }
    await store.put(
      Record(
        id: _old?.id,
        studentId: widget.student.id,
        type: widget.type,
        category: _category,
        date: _date,
        title: _title.text.trim(),
        content: _content.text.trim(),
        followUp: _followUp.text.trim(),
        withGuardian: _withGuardian,
        photos: [..._photos],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: '이 기록을 지울까요?',
      message: '되돌릴 수 없습니다.',
      action: '지우기',
    );
    if (!ok) return;
    await store.remove(_old!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => LeaveGuard(
    changed: () => _state != _before,
    child: Scaffold(
      appBar: AppBar(
        title: Text('${widget.student.name} · ${widget.type.label} 기록'),
        actions: [
          if (_old != null)
            IconButton(
              tooltip: '기록 지우기',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          TextButton(onPressed: _save, child: const Text('저장')),
          const SizedBox(width: 8),
        ],
      ),
      body: PageBody(
        bottom: 40,
        children: [
          ChoiceRow<String>(
            choices: {
              for (final c in {...widget.type.categories, _category}) c: c,
            },
            value: _category,
            onChanged: (v) => setState(() => _category = v),
          ),
          if (_isCounsel) ...[
            const SizedBox(height: 12),
            ChoiceRow<bool>(
              choices: const {false: '학생 상담', true: '보호자 상담'},
              value: _withGuardian,
              onChanged: (v) => setState(() => _withGuardian = v),
            ),
          ],
          const SizedBox(height: 14),
          PickerField(
            icon: Icons.calendar_today_outlined,
            text: formatDate(_date),
            onTap: _pickDate,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            decoration: const InputDecoration(hintText: '제목'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _content,
            minLines: 8,
            maxLines: null,
            decoration: InputDecoration(
              hintText: _isCounsel ? '상담 내용' : '활동 내용, 관찰한 점',
            ),
          ),
          if (_isCounsel) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _followUp,
              minLines: 2,
              maxLines: null,
              decoration: const InputDecoration(hintText: '후속 조치, 다음에 확인할 일'),
            ),
          ],
          SectionTitle(
            '사진',
            trailing: TextButton.icon(
              onPressed: _addPhoto,
              icon: const Icon(Icons.add_a_photo_outlined, size: 18),
              label: const Text('사진 추가'),
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final name in _photos)
                _PhotoThumb(
                  name,
                  onRemove: () => setState(() => _photos.remove(name)),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb(this.name, {required this.onRemove});

  final String name;
  final VoidCallback onRemove;

  static Widget _missing(BuildContext _, Object _, StackTrace? _) =>
      const ColoredBox(
        color: Palette.surface,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              '다른 기기에 있는 사진입니다',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Palette.subtle),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 104,
    child: Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog.fullscreen(
              backgroundColor: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  InteractiveViewer(
                    maxScale: 5,
                    child: Image.file(
                      photos.file(name),
                      errorBuilder: _missing,
                    ),
                  ),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        tooltip: '닫기',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              photos.file(name),
              fit: BoxFit.cover,
              cacheWidth: 400,
              errorBuilder: _missing,
            ),
          ),
        ),
        Align(
          alignment: Alignment.topRight,
          child: IconButton(
            tooltip: '사진 빼기',
            onPressed: onRemove,
            icon: const CircleAvatar(
              radius: 11,
              backgroundColor: Palette.ink,
              child: Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

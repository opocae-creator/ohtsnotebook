import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'record_screen.dart';
import 'schedule_screen.dart';

class StudentScreen extends StatefulWidget {
  const StudentScreen({super.key});

  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  String _query = '';
  String? _className;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('학생'),
      actions: [
        TextButton.icon(
          onPressed: () => push<void>(context, const RosterScreen()),
          icon: const Icon(Icons.playlist_add),
          label: const Text('여러 명 등록'),
        ),
        const SizedBox(width: 8),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      heroTag: null,
      tooltip: '학생 추가',
      onPressed: () => push<void>(context, const StudentEditScreen()),
      child: const Icon(Icons.person_add_alt),
    ),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final all = store.students;
        final classes = {
          for (final s in all)
            if (s.className.isNotEmpty) s.className,
        };
        final selected = classes.contains(_className) ? _className : null;
        final list = all
            .where((s) => selected == null || s.className == selected)
            .where((s) => s.name.contains(_query))
            .toList();
        return PageBody(
          children: [
            if (all.isNotEmpty)
              TextField(
                decoration: const InputDecoration(
                  hintText: '이름 검색',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            if (classes.length > 1) ...[
              const SizedBox(height: 12),
              ChoiceRow<String?>(
                choices: {null: '전체', for (final c in classes) c: c},
                value: selected,
                onChanged: (v) => setState(() => _className = v),
              ),
            ],
            const SizedBox(height: 12),
            if (all.isEmpty)
              const EmptyNote(
                '아직 등록한 학생이 없습니다.\n'
                '위의 "여러 명 등록"에 명렬표를 붙여 넣으면 한 번에 등록됩니다.',
              )
            else if (list.isEmpty)
              const EmptyNote('찾는 학생이 없습니다.'),
            for (final s in list)
              Panel(
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                onTap: () => push<void>(context, StudentDetailScreen(s.id)),
                child: Row(
                  children: [
                    Avatar(s),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (s.position.isNotEmpty)
                            Text(
                              s.position,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Palette.subtle,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (s.phone.isNotEmpty)
                      IconButton(
                        tooltip: '${s.name}에게 전화',
                        onPressed: () => contact(context, 'tel', s.phone),
                        icon: const Icon(Icons.call_outlined),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

class StudentDetailScreen extends StatefulWidget {
  const StudentDetailScreen(this.studentId, {super.key});

  final String studentId;

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  RecordType? _filter;

  Future<void> _delete(Student student) async {
    final ok = await confirm(
      context,
      title: '${student.name} 학생을 지울까요?',
      message: '이 학생의 활동·상담 기록도 모두 지워집니다. 되돌릴 수 없습니다.',
      action: '지우기',
    );
    if (!ok || !mounted) return;
    Navigator.of(context).pop();
    await store.removeStudent(student);
  }

  Future<void> _copy(Student student, List<Record> records) async {
    await Clipboard.setData(
      ClipboardData(text: recordsAsText(student, records)),
    );
    if (mounted) showMessage(context, '기록 ${records.length}개를 복사했습니다.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final student = store.student(widget.studentId);
      if (student == null) {
        return Scaffold(appBar: AppBar(), body: const EmptyNote('지워진 학생입니다.'));
      }
      final records = store
          .recordsOf(student.id)
          .where((r) => _filter == null || r.type == _filter)
          .toList();
      final now = DateTime.now();
      final upcoming = store.schedules
          .where(
            (s) =>
                s.studentId == student.id &&
                !s.done &&
                (s.start.isAfter(now) || isSameDay(s.start, now)),
          )
          .toList();
      return Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              tooltip: '학생 정보 수정',
              onPressed: () =>
                  push<void>(context, StudentEditScreen(student: student)),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: '학생 지우기',
              onPressed: () => _delete(student),
              icon: const Icon(Icons.delete_outline),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: PageBody(
          bottom: 40,
          children: [
            Row(
              children: [
                Avatar(student, size: 76),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (student.position.isNotEmpty)
                        Text(
                          student.position,
                          style: const TextStyle(color: Palette.subtle),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (student.phone.isNotEmpty)
              _ContactRow(label: '학생', number: student.phone),
            if (student.guardianPhone.isNotEmpty)
              _ContactRow(
                label: student.guardian.isEmpty ? '보호자' : student.guardian,
                number: student.guardianPhone,
              ),
            if (student.note.isNotEmpty)
              Panel(
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    student.note,
                    style: const TextStyle(height: 1.5),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final type in RecordType.values) ...[
                  if (type.index > 0) const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => push<void>(
                        context,
                        RecordEditScreen(student: student, type: type),
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text('${type.label} 기록'),
                    ),
                  ),
                ],
              ],
            ),
            SectionTitle(
              '예정된 일정',
              trailing: TextButton.icon(
                onPressed: () => push<void>(
                  context,
                  ScheduleEditScreen(day: now, student: student),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('일정 추가'),
              ),
            ),
            for (final s in upcoming) ...[
              if (!isSameDay(s.start, now))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    formatDate(s.start),
                    style: const TextStyle(fontSize: 13, color: Palette.subtle),
                  ),
                ),
              ScheduleTile(
                s,
                onTap: () =>
                    push<void>(context, ScheduleEditScreen(schedule: s)),
              ),
            ],
            SectionTitle(
              '기록 ${records.length}개',
              trailing: records.isEmpty
                  ? null
                  : TextButton.icon(
                      onPressed: () => _copy(student, records),
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('글로 복사'),
                    ),
            ),
            ChoiceRow<RecordType?>(
              choices: {
                null: '전체',
                for (final t in RecordType.values) t: t.label,
              },
              value: _filter,
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            if (records.isEmpty) const EmptyNote('아직 기록이 없습니다.'),
            for (final r in records)
              RecordTile(r, onTap: () => openRecord(context, r)),
          ],
        ),
      );
    },
  );
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.label, required this.number});

  final String label;
  final String number;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
    child: Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              text: '$label  ',
              style: const TextStyle(color: Palette.subtle),
              children: [
                TextSpan(
                  text: number,
                  style: const TextStyle(color: Palette.ink),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: '$label 문자',
          onPressed: () => contact(context, 'sms', number),
          icon: const Icon(Icons.sms_outlined),
        ),
        IconButton(
          tooltip: '$label 전화',
          onPressed: () => contact(context, 'tel', number),
          icon: const Icon(Icons.call_outlined),
        ),
      ],
    ),
  );
}

class StudentEditScreen extends StatefulWidget {
  const StudentEditScreen({super.key, this.student});

  final Student? student;

  @override
  State<StudentEditScreen> createState() => _StudentEditScreenState();
}

class _StudentEditScreenState extends State<StudentEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _old = widget.student;
  late final _name = TextEditingController(text: _old?.name);
  late final _grade = TextEditingController(text: _old?.grade?.toString());
  late final _classNo = TextEditingController(text: _old?.classNo?.toString());
  late final _number = TextEditingController(text: _old?.number?.toString());
  late final _phone = TextEditingController(text: _old?.phone);
  late final _guardian = TextEditingController(text: _old?.guardian);
  late final _guardianPhone = TextEditingController(text: _old?.guardianPhone);
  late final _note = TextEditingController(text: _old?.note);
  late String _photo = _old?.photo ?? '';

  late final _fields = [
    _name,
    _grade,
    _classNo,
    _number,
    _phone,
    _guardian,
    _guardianPhone,
    _note, //
  ];
  late final String _before;

  String get _state => [..._fields.map((c) => c.text), _photo].join('\u0000');

  @override
  void initState() {
    super.initState();
    _before = _state;
  }

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final name = await pickPhoto(context);
    if (name != null && mounted) setState(() => _photo = name);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final student = Student(
      id: _old?.id,
      name: _name.text.trim(),
      grade: int.tryParse(_grade.text),
      classNo: int.tryParse(_classNo.text),
      number: int.tryParse(_number.text),
      phone: _phone.text.trim(),
      guardian: _guardian.text.trim(),
      guardianPhone: _guardianPhone.text.trim(),
      note: _note.text.trim(),
      photo: _photo,
    );
    await store.put(student);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _digits(TextEditingController controller, String label) => Expanded(
    child: TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
    ),
  );

  Widget _phoneField(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        keyboardType: TextInputType.phone,
      );

  @override
  Widget build(BuildContext context) => LeaveGuard(
    changed: () => _state != _before,
    child: Scaffold(
      appBar: AppBar(
        title: Text(_old == null ? '학생 추가' : '학생 정보 수정'),
        actions: [
          TextButton(onPressed: _save, child: const Text('저장')),
          const SizedBox(width: 8),
        ],
      ),
      body: Form(
        key: _form,
        child: PageBody(
          bottom: 40,
          children: [
            Center(
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _pickPhoto,
                child: Avatar(
                  Student(id: '', name: _name.text, photo: _photo),
                  size: 96,
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: _pickPhoto,
                  child: Text(_photo.isEmpty ? '사진 넣기' : '사진 바꾸기'),
                ),
                if (_photo.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _photo = ''),
                    child: const Text('사진 빼기'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: '이름'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? '이름을 입력해 주세요.' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _digits(_grade, '학년'),
                const SizedBox(width: 10),
                _digits(_classNo, '반'),
                const SizedBox(width: 10),
                _digits(_number, '번호'),
              ],
            ),
            const SizedBox(height: 12),
            _phoneField(_phone, '학생 전화번호'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _guardian,
              decoration: const InputDecoration(labelText: '보호자 호칭 (예: 어머니)'),
            ),
            const SizedBox(height: 12),
            _phoneField(_guardianPhone, '보호자 전화번호'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: '특이 사항',
                alignLabelWithHint: true,
              ),
              minLines: 4,
              maxLines: null,
            ),
          ],
        ),
      ),
    ),
  );
}

/// 명렬표를 붙여 넣어 한 반을 한 번에 등록한다.
class RosterScreen extends StatefulWidget {
  const RosterScreen({super.key});

  @override
  State<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends State<RosterScreen> {
  final _grade = TextEditingController();
  final _classNo = TextEditingController();
  final _text = TextEditingController();

  @override
  void dispose() {
    _grade.dispose();
    _classNo.dispose();
    _text.dispose();
    super.dispose();
  }

  List<Student> get _parsed => parseRoster(
    _text.text,
    grade: int.tryParse(_grade.text),
    classNo: int.tryParse(_classNo.text),
  );

  Future<void> _save() async {
    await store.putAll(_parsed);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _digits(TextEditingController controller, String label) => Expanded(
    child: TextField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(2),
      ],
      onChanged: (_) => setState(() {}),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final students = _parsed;
    return LeaveGuard(
      changed: () => _text.text.trim().isNotEmpty,
      child: Scaffold(
        appBar: AppBar(title: const Text('여러 명 등록')),
        body: PageBody(
          bottom: 40,
          children: [
            Row(
              children: [
                _digits(_grade, '학년'),
                const SizedBox(width: 10),
                _digits(_classNo, '반'),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 8,
              maxLines: 14,
              decoration: const InputDecoration(
                hintText:
                    '한 줄에 한 명씩 번호, 이름, 학생 전화, 보호자 전화 순서로 '
                    '붙여 넣으세요. 이름만 있어도 됩니다.\n\n'
                    '1 홍길동 010-0000-0000 010-0000-0000\n'
                    '2 성춘향',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: students.isEmpty ? null : _save,
              child: Text(students.isEmpty ? '등록' : '${students.length}명 등록'),
            ),
            if (students.isNotEmpty) const SectionTitle('이렇게 등록됩니다'),
            for (final s in students)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  [
                    s.position,
                    s.name,
                    s.phone,
                    s.guardianPhone,
                  ].where((v) => v.isNotEmpty).join('  ·  '),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  DateTime _day = DateTime.now();
  late DateTime _month = DateTime(_day.year, _day.month);

  void _moveMonth(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('${_month.year}년 ${_month.month}월'),
      actions: [
        TextButton(
          onPressed: () => setState(() {
            _day = DateTime.now();
            _month = DateTime(_day.year, _day.month);
          }),
          child: const Text('오늘'),
        ),
        IconButton(
          tooltip: '이전 달',
          onPressed: () => _moveMonth(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: '다음 달',
          onPressed: () => _moveMonth(1),
          icon: const Icon(Icons.chevron_right),
        ),
        const SizedBox(width: 8),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      heroTag: null,
      tooltip: '일정 추가',
      onPressed: () => push<void>(context, ScheduleEditScreen(day: _day)),
      child: const Icon(Icons.add),
    ),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.schedulesOn(_day);
        return PageBody(
          children: [
            GestureDetector(
              onHorizontalDragEnd: (details) {
                final speed = details.primaryVelocity ?? 0;
                if (speed.abs() > 200) _moveMonth(speed > 0 ? -1 : 1);
              },
              child: _MonthGrid(
                month: _month,
                selected: _day,
                onSelected: (day) => setState(() => _day = day),
              ),
            ),
            SectionTitle(formatDate(_day)),
            if (list.isEmpty) const EmptyNote('이 날은 일정이 없습니다.'),
            for (final s in list)
              ScheduleTile(
                s,
                onTap: () =>
                    push<void>(context, ScheduleEditScreen(schedule: s)),
              ),
          ],
        );
      },
    ),
  );
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.selected,
    required this.onSelected,
  });

  final DateTime month;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final counts = <int, int>{};
    for (final s in store.schedules) {
      if (s.start.year == month.year && s.start.month == month.month) {
        counts[s.start.day] = (counts[s.start.day] ?? 0) + 1;
      }
    }
    // 일요일부터 시작하는 달력
    final blanks = month.weekday % 7;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final weeks = ((blanks + days) / 7).ceil();
    return Column(
      children: [
        Row(
          children: [
            for (final name in ['일', '월', '화', '수', '목', '금', '토'])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: name == '일' ? Palette.danger : Palette.subtle,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (var week = 0; week < weeks; week++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _cell(week * 7 + i - blanks + 1, days, counts, i == 0),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(int day, int days, Map<int, int> counts, bool sunday) {
    if (day < 1 || day > days) return const SizedBox(height: 52);
    final date = DateTime(month.year, month.month, day);
    final isSelected = isSameDay(date, selected);
    final isToday = isSameDay(date, DateTime.now());
    final count = counts[day] ?? 0;
    final color = isSelected
        ? Colors.white
        : sunday
        ? Palette.danger
        : Palette.ink;
    return Semantics(
      button: true,
      selected: isSelected,
      label: '${month.month}월 $day일${count > 0 ? ', 일정 $count개' : ''}',
      excludeSemantics: true,
      onTap: () => onSelected(date),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(date),
        child: SizedBox(
          height: 52,
          child: Center(
            child: Container(
              width: 42,
              height: 46,
              decoration: BoxDecoration(
                color: isSelected
                    ? Palette.ink
                    : isToday
                    ? Palette.fill
                    : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('$day', style: TextStyle(color: color)),
                  const SizedBox(height: 4),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: count == 0
                          ? Colors.transparent
                          : isSelected
                          ? Colors.white
                          : Palette.subtle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ScheduleEditScreen extends StatefulWidget {
  const ScheduleEditScreen({super.key, this.schedule, this.day, this.student});

  final Schedule? schedule;
  final DateTime? day;
  final Student? student;

  @override
  State<ScheduleEditScreen> createState() => _ScheduleEditScreenState();
}

class _ScheduleEditScreenState extends State<ScheduleEditScreen> {
  late final _old = widget.schedule;
  late final _title = TextEditingController(text: _old?.title);
  late final _memo = TextEditingController(text: _old?.memo);
  late DateTime _start = _old?.start ?? _nextHour();
  late int? _remind = _old == null ? 10 : _old.remindMinutes;
  late String _studentId = _old?.studentId ?? widget.student?.id ?? '';
  late final String _before;

  DateTime _nextHour() {
    final now = DateTime.now();
    final day = widget.day ?? now;
    return DateTime(
      day.year,
      day.month,
      day.day, //
      now.hour < 23 ? now.hour + 1 : 23,
    );
  }

  String get _state =>
      [_title.text, _memo.text, _start, _remind, _studentId].join('\u0000');

  @override
  void initState() {
    super.initState();
    _before = _state;
  }

  @override
  void dispose() {
    _title.dispose();
    _memo.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return;
    setState(
      () => _start = DateTime(
        d.year,
        d.month,
        d.day,
        _start.hour,
        _start.minute, //
      ),
    );
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (t == null || !mounted) return;
    setState(
      () => _start = DateTime(
        _start.year,
        _start.month,
        _start.day,
        t.hour,
        t.minute, //
      ),
    );
  }

  Future<void> _pickStudent() async {
    final student = await pickStudent(context);
    if (student != null && mounted) setState(() => _studentId = student.id);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      showMessage(context, '일정 이름을 적어 주세요.');
      return;
    }
    final schedule = Schedule(
      id: _old?.id,
      title: title,
      start: _start,
      remindMinutes: _remind,
      studentId: _studentId,
      memo: _memo.text.trim(),
      // 시간을 바꾸면 다시 할 일로 되돌린다.
      done: (_old?.done ?? false) && _old!.start == _start,
    );
    // 권한이 없는 상태에서 예약하면 알림이 뜨지 않으므로 먼저 묻는다.
    var allowed = true;
    if (_remind != null) {
      try {
        allowed = await notifications.requestPermission();
      } catch (_) {
        allowed = false;
      }
    }
    await store.put(schedule);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    if (!allowed) {
      messenger.showSnackBar(
        const SnackBar(content: Text('휴대폰 설정에서 알림을 허용해야 알려 드릴 수 있습니다.')),
      );
    }
  }

  Future<void> _delete() async {
    final ok = await confirm(context, title: '이 일정을 지울까요?', action: '지우기');
    if (!ok) return;
    await store.remove(_old!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final student = store.student(_studentId);
    return LeaveGuard(
      changed: () => _state != _before,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_old == null ? '일정 추가' : '일정 수정'),
          actions: [
            if (_old != null)
              IconButton(
                tooltip: '일정 지우기',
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
            TextField(
              controller: _title,
              decoration: const InputDecoration(hintText: '일정 이름'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: PickerField(
                    icon: Icons.calendar_today_outlined,
                    text: formatDate(_start),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: PickerField(
                    icon: Icons.schedule,
                    text: formatTime(_start),
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            PickerField(
              icon: Icons.person_outline,
              text: student?.name ?? '관련 학생 (선택)',
              onTap: _pickStudent,
              onClear: student == null
                  ? null
                  : () => setState(() => _studentId = ''),
            ),
            const SectionTitle('알림'),
            ChoiceRow<int?>(
              choices: remindChoices,
              value: _remind,
              onChanged: (v) => setState(() => _remind = v),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _memo,
              minLines: 4,
              maxLines: null,
              decoration: const InputDecoration(hintText: '메모'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 일정 시각이 되었을 때, 또는 하루 첫 실행 때 뜨는 팝업.
class SchedulePopup extends StatelessWidget {
  const SchedulePopup({
    super.key,
    required this.title,
    required this.schedules,
  });

  final String title;
  final List<Schedule> schedules;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 400,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in schedules)
                if (store.schedule(s.id) case final current?) ...[
                  if (!isSameDay(current.start, DateTime.now()))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(formatDate(current.start)),
                    ),
                  ScheduleTile(current),
                  if (store.student(current.studentId) case final student?)
                    _CallButtons(student),
                ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('확인'),
      ),
    ],
  );
}

class _CallButtons extends StatelessWidget {
  const _CallButtons(this.student);

  final Student student;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    children: [
      if (student.phone.isNotEmpty)
        TextButton.icon(
          onPressed: () => contact(context, 'tel', student.phone),
          icon: const Icon(Icons.call_outlined, size: 18),
          label: Text(student.name),
        ),
      if (student.guardianPhone.isNotEmpty)
        TextButton.icon(
          onPressed: () => contact(context, 'tel', student.guardianPhone),
          icon: const Icon(Icons.call_outlined, size: 18),
          label: Text(student.guardian.isEmpty ? '보호자' : student.guardian),
        ),
    ],
  );
}

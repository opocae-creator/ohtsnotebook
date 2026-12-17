// 파일 이름을 바꾸지 마세요. `flutter create`가 같은 이름의 예제 테스트를
// 만들지 않도록 자리를 지키는 역할도 합니다.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oht/models.dart';

Map<String, dynamic> wire(Map<String, dynamic> doc) =>
    jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;

void main() {
  test('저장했다가 읽어도 내용이 같다', () {
    final table = Table()
      ..put(Student(name: '김하늘', grade: 2, classNo: 3, number: 15))
      ..put(Student(name: '지울 학생'));
    table.remove(table.items.keys.last);
    final again = Table()..load(Kind.students, wire(table.toJson()));
    expect(jsonEncode(again.toJson()), jsonEncode(table.toJson()));
    expect((again.items.values.single as Student).position, '2학년 3반 15번');
    expect(again.tombstones.length, 1);
    expect(again.dirty.length, 2);
  });

  test('기록과 일정도 그대로 복원된다', () {
    final record = Record(
      studentId: 's',
      type: RecordType.counsel,
      category: '진로',
      date: DateTime(2026, 12, 17, 14, 5),
      content: '내용',
      followUp: '다음 주 확인',
      withGuardian: true,
      photos: const ['a.jpg'],
    );
    final r = Record.fromJson(wire(record.toJson()));
    expect(jsonEncode(r.toJson()), jsonEncode(record.toJson()));
    expect(r.date, DateTime(2026, 12, 17, 14, 5));
    final s = Schedule.fromJson(
      wire(
        Schedule(
          title: '회의',
          start: DateTime(2026, 12, 18, 9),
          remindMinutes: 30,
        ).toJson(),
      ),
    );
    expect(s.remindAt, DateTime(2026, 12, 18, 8, 30));
    expect(s.withDone(true).remindAt, null);
  });

  test('두 기기 중 나중에 고친 쪽이 남는다', () {
    final old = DateTime(2026, 1, 1);
    final recent = DateTime(2026, 1, 2);
    final phone = Table()..put(Memo(id: 'm', text: '새 글', updatedAt: recent));
    final stale = Table()..put(Memo(id: 'm', text: '옛 글', updatedAt: old));
    expect(phone.merge(Kind.memos, wire(stale.document('m')!)), false);
    expect((phone.items['m']! as Memo).text, '새 글');
    expect(phone.dirty.contains('m'), true);
    expect(stale.merge(Kind.memos, wire(phone.document('m')!)), true);
    expect((stale.items['m']! as Memo).text, '새 글');
    expect(stale.dirty.contains('m'), false);
    // 같은 문서를 다시 받아도 바뀌지 않는다.
    expect(stale.merge(Kind.memos, wire(phone.document('m')!)), false);
  });

  test('지운 자료는 다른 기기에서도 지워지고 내용이 남지 않는다', () {
    final a = Table()
      ..put(Memo(id: 'm', text: '비밀', updatedAt: DateTime(2026, 1, 1)));
    final b = Table()..merge(Kind.memos, wire(a.document('m')!));
    a.remove('m');
    final doc = wire(a.document('m')!);
    expect(jsonEncode(doc).contains('비밀'), false);
    expect(b.merge(Kind.memos, doc), true);
    expect(b.items.isEmpty, true);
  });

  test('명렬표 붙여 넣기', () {
    final list = parseRoster(
      '1 홍길동 010-1234-5678 01087654321\n'
      '2. 성춘향\n'
      '\n'
      '3번\t이몽룡\t010-1111-2222\r\n'
      'Anna Kim\n'
      '5',
      grade: 1,
      classNo: 2,
    );
    expect(list.map((s) => s.name).toList(), ['홍길동', '성춘향', '이몽룡', 'Anna Kim']);
    expect(list.map((s) => s.number).toList(), [1, 2, 3, null]);
    expect(list[0].phone, '010-1234-5678');
    expect(list[0].guardianPhone, '01087654321');
    expect(list[2].phone, '010-1111-2222');
    expect(list[1].position, '1학년 2반 2번');
  });

  test('시각 표시', () {
    expect(formatTime(DateTime(2026, 1, 1, 0, 5)), '오전 12:05');
    expect(formatTime(DateTime(2026, 1, 1, 12)), '오후 12:00');
    expect(formatTime(DateTime(2026, 1, 1, 15, 30)), '오후 3:30');
    expect(formatDate(DateTime(2026, 12, 17)), '2026. 12. 17. (목)');
  });
}

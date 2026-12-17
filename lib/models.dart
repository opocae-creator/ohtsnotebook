/// 앱에서 다루는 모든 자료의 형태.
/// 이 파일은 Flutter에 의존하지 않는 순수 Dart 코드라서 테스트하기 쉽다.
library;

import 'dart:math';

final _random = Random.secure();

/// 시간순으로 정렬되는 고유 아이디.
String newId() {
  final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final tail = List.generate(6, (_) => _random.nextInt(36).toRadixString(36));
  return '$time${tail.join()}';
}

String _str(Object? value) => value is String ? value : '';

int? _int(Object? value) => value is num ? value.toInt() : null;

DateTime _date(Object? value) =>
    DateTime.tryParse(_str(value))?.toLocal() ??
    DateTime.fromMillisecondsSinceEpoch(0);

/// 저장되는 모든 자료의 공통 부분.
abstract class Entity {
  Entity({String? id, DateTime? updatedAt})
    : id = id ?? newId(),
      updatedAt = updatedAt ?? DateTime.now();

  final String id;

  /// 마지막으로 고친 시각. 기기 간 동기화에서 더 최근 것이 이긴다.
  final DateTime updatedAt;

  Map<String, dynamic> toJson();

  Map<String, dynamic> base() => {
    'id': id,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
}

/// 자료 종류. [key]는 저장소와 서버에서 쓰는 이름이므로 바꾸지 않는다.
enum Kind {
  students('students'),
  records('records'),
  schedules('schedules'),
  memos('memos');

  const Kind(this.key);
  final String key;
}

Entity entityFromJson(Kind kind, Map<String, dynamic> json) => switch (kind) {
  Kind.students => Student.fromJson(json),
  Kind.records => Record.fromJson(json),
  Kind.schedules => Schedule.fromJson(json),
  Kind.memos => Memo.fromJson(json),
};

class Student extends Entity {
  Student({
    super.id,
    super.updatedAt,
    required this.name,
    this.grade,
    this.classNo,
    this.number,
    this.phone = '',
    this.guardian = '',
    this.guardianPhone = '',
    this.note = '',
    this.photo = '',
  });

  factory Student.fromJson(Map<String, dynamic> j) => Student(
    id: _str(j['id']),
    updatedAt: _date(j['updatedAt']),
    name: _str(j['name']),
    grade: _int(j['grade']),
    classNo: _int(j['classNo']),
    number: _int(j['number']),
    phone: _str(j['phone']),
    guardian: _str(j['guardian']),
    guardianPhone: _str(j['guardianPhone']),
    note: _str(j['note']),
    photo: _str(j['photo']),
  );

  final String name;
  final int? grade;
  final int? classNo;
  final int? number;
  final String phone;

  /// 보호자 호칭 (예: 어머니)
  final String guardian;
  final String guardianPhone;
  final String note;

  /// 사진 파일 이름. 사진 자체는 기기 안에만 있다.
  final String photo;

  /// "2학년 3반"
  String get className => [
    if (grade != null) '$grade학년',
    if (classNo != null) '$classNo반',
  ].join(' ');

  /// "2학년 3반 15번"
  String get position => [
    if (className.isNotEmpty) className,
    if (number != null) '$number번',
  ].join(' ');

  @override
  Map<String, dynamic> toJson() => {
    ...base(),
    'name': name,
    'grade': grade,
    'classNo': classNo,
    'number': number,
    'phone': phone,
    'guardian': guardian,
    'guardianPhone': guardianPhone,
    'note': note,
    'photo': photo,
  };
}

int compareStudents(Student a, Student b) {
  int by(int? x, int? y) => (x ?? 999).compareTo(y ?? 999);
  for (final result in [
    by(a.grade, b.grade),
    by(a.classNo, b.classNo),
    by(a.number, b.number),
  ]) {
    if (result != 0) return result;
  }
  return a.name.compareTo(b.name);
}

enum RecordType {
  activity('활동', ['수업', '수행평가', '동아리', '자율·진로', '봉사', '독서', '행사', '기타']),
  counsel('상담', ['학업', '진로', '교우 관계', '생활', '가정', '정서', '기타']);

  const RecordType(this.label, this.categories);
  final String label;
  final List<String> categories;
}

/// 학생 한 명에 대한 활동 기록 또는 상담 기록.
class Record extends Entity {
  Record({
    super.id,
    super.updatedAt,
    required this.studentId,
    required this.type,
    required this.category,
    required this.date,
    this.title = '',
    this.content = '',
    this.followUp = '',
    this.withGuardian = false,
    this.photos = const [],
  });

  factory Record.fromJson(Map<String, dynamic> j) => Record(
    id: _str(j['id']),
    updatedAt: _date(j['updatedAt']),
    studentId: _str(j['studentId']),
    type: j['type'] == 'counsel' ? RecordType.counsel : RecordType.activity,
    category: _str(j['category']),
    date: _date(j['date']),
    title: _str(j['title']),
    content: _str(j['content']),
    followUp: _str(j['followUp']),
    withGuardian: j['withGuardian'] == true,
    photos: [
      if (j['photos'] case final List<dynamic> list)
        ...list.whereType<String>(),
    ],
  );

  final String studentId;
  final RecordType type;
  final String category;
  final DateTime date;
  final String title;
  final String content;

  /// 상담 후 이어서 할 일
  final String followUp;

  /// 보호자 상담인지 여부
  final bool withGuardian;
  final List<String> photos;

  String get heading =>
      title.isNotEmpty ? title : content.split('\n').first.trim();

  @override
  Map<String, dynamic> toJson() => {
    ...base(),
    'studentId': studentId,
    'type': type.name,
    'category': category,
    'date': date.toUtc().toIso8601String(),
    'title': title,
    'content': content,
    'followUp': followUp,
    'withGuardian': withGuardian,
    'photos': photos,
  };
}

class Schedule extends Entity {
  Schedule({
    super.id,
    super.updatedAt,
    required this.title,
    required this.start,
    this.remindMinutes,
    this.studentId = '',
    this.memo = '',
    this.done = false,
  });

  factory Schedule.fromJson(Map<String, dynamic> j) => Schedule(
    id: _str(j['id']),
    updatedAt: _date(j['updatedAt']),
    title: _str(j['title']),
    start: _date(j['start']),
    remindMinutes: _int(j['remindMinutes']),
    studentId: _str(j['studentId']),
    memo: _str(j['memo']),
    done: j['done'] == true,
  );

  final String title;
  final DateTime start;

  /// 몇 분 전에 알릴지. null이면 알리지 않는다.
  final int? remindMinutes;
  final String studentId;
  final String memo;
  final bool done;

  DateTime? get remindAt {
    final minutes = remindMinutes;
    if (minutes == null || done) return null;
    return start.subtract(Duration(minutes: minutes));
  }

  Schedule withDone(bool value) => Schedule(
    id: id,
    title: title,
    start: start,
    remindMinutes: remindMinutes,
    studentId: studentId,
    memo: memo,
    done: value,
  );

  @override
  Map<String, dynamic> toJson() => {
    ...base(),
    'title': title,
    'start': start.toUtc().toIso8601String(),
    'remindMinutes': remindMinutes,
    'studentId': studentId,
    'memo': memo,
    'done': done,
  };
}

const remindChoices = <int?, String>{
  null: '알림 없음',
  0: '정시',
  5: '5분 전',
  10: '10분 전',
  30: '30분 전',
  60: '1시간 전',
  1440: '하루 전',
};

class Memo extends Entity {
  Memo({super.id, super.updatedAt, required this.text, this.pinned = false});

  factory Memo.fromJson(Map<String, dynamic> j) => Memo(
    id: _str(j['id']),
    updatedAt: _date(j['updatedAt']),
    text: _str(j['text']),
    pinned: j['pinned'] == true,
  );

  final String text;
  final bool pinned;

  String get heading => text.trim().split('\n').first;

  String get rest {
    final lines = text.trim().split('\n');
    return lines.skip(1).join('\n').trim();
  }

  @override
  Map<String, dynamic> toJson() => {...base(), 'text': text, 'pinned': pinned};
}

/// 한 종류의 자료를 담는 표. 삭제한 자료는 내용 없이 "지워짐" 표시만 남겨서
/// 다른 기기에서도 지워지게 한다.
class Table {
  final Map<String, Entity> items = {};

  /// 지운 자료의 아이디 → 지운 시각
  final Map<String, DateTime> tombstones = {};

  /// 아직 서버에 올리지 않은 아이디
  final Set<String> dirty = {};

  void put(Entity entity) {
    items[entity.id] = entity;
    tombstones.remove(entity.id);
    dirty.add(entity.id);
  }

  void remove(String id) {
    if (items.remove(id) == null) return;
    tombstones[id] = DateTime.now();
    dirty.add(id);
  }

  DateTime? stampOf(String id) => items[id]?.updatedAt ?? tombstones[id];

  /// 서버에 올릴 문서.
  Map<String, dynamic>? document(String id) {
    final item = items[id];
    if (item != null) return {...item.toJson(), 'deleted': false};
    final deletedAt = tombstones[id];
    if (deletedAt == null) return null;
    return {
      'id': id,
      'updatedAt': deletedAt.toUtc().toIso8601String(),
      'deleted': true,
    };
  }

  /// 서버에서 받은 문서를 합친다. 더 최근에 고친 쪽이 남는다.
  /// 이 기기의 자료가 바뀌었으면 true.
  bool merge(Kind kind, Map<String, dynamic> doc) {
    final id = _str(doc['id']);
    if (id.isEmpty) return false;
    final remote = _date(doc['updatedAt']);
    final local = stampOf(id);
    if (local != null && !remote.isAfter(local)) return false;
    if (doc['deleted'] == true) {
      items.remove(id);
      tombstones[id] = remote;
    } else {
      items[id] = entityFromJson(kind, doc);
      tombstones.remove(id);
    }
    dirty.remove(id);
    return true;
  }

  Map<String, dynamic> toJson() => {
    'items': [for (final item in items.values) item.toJson()],
    'tombstones': {
      for (final e in tombstones.entries)
        e.key: e.value.toUtc().toIso8601String(),
    },
    'dirty': dirty.toList(),
  };

  void load(Kind kind, Map<String, dynamic> json) {
    items.clear();
    tombstones.clear();
    dirty.clear();
    for (final raw in json['items'] as List<dynamic>) {
      final entity = entityFromJson(kind, raw as Map<String, dynamic>);
      items[entity.id] = entity;
    }
    for (final e in (json['tombstones'] as Map<String, dynamic>).entries) {
      tombstones[e.key] = _date(e.value);
    }
    dirty.addAll((json['dirty'] as List<dynamic>).cast<String>());
  }
}

final _phonePattern = RegExp(r'^\+?[\d\-]{9,}$');

/// 명렬표를 붙여 넣은 글을 학생 목록으로 바꾼다.
/// 한 줄에 한 명: 번호, 이름, 학생 전화, 보호자 전화 (이름만 있어도 된다)
List<Student> parseRoster(String text, {int? grade, int? classNo}) {
  final result = <Student>[];
  for (final line in text.split('\n')) {
    final parts = line
        .split(RegExp(r'[\s,]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    int? number;
    final names = <String>[];
    final phones = <String>[];
    for (final part in parts) {
      if (_phonePattern.hasMatch(part)) {
        phones.add(part);
      } else if (number == null &&
          names.isEmpty &&
          _rosterNumber(part) != null) {
        number = _rosterNumber(part);
      } else {
        names.add(part);
      }
    }
    if (names.isEmpty) continue;
    result.add(
      Student(
        name: names.join(' '),
        grade: grade,
        classNo: classNo,
        number: number,
        phone: phones.isNotEmpty ? phones[0] : '',
        guardianPhone: phones.length > 1 ? phones[1] : '',
      ),
    );
  }
  return result;
}

int? _rosterNumber(String part) =>
    int.tryParse(part.replaceFirst(RegExp(r'[번.)]$'), ''));

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

String formatDate(DateTime d) =>
    '${d.year}. ${d.month}. ${d.day}. (${_weekdays[d.weekday - 1]})';

String formatTime(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '${d.hour < 12 ? '오전' : '오후'} $hour:$minute';
}

/// 한 학생의 기록을 날짜순 글로 정리한다 (생활기록부 작성 참고용 복사).
String recordsAsText(Student student, Iterable<Record> records) {
  final sorted = records.toList()..sort((a, b) => a.date.compareTo(b.date));
  final out = StringBuffer(
    [student.position, student.name].where((s) => s.isNotEmpty).join(' '),
  );
  for (final r in sorted) {
    out.write('\n\n[${r.type.label}·${r.category}] ${formatDate(r.date)}');
    if (r.title.isNotEmpty) out.write('\n${r.title}');
    if (r.content.isNotEmpty) out.write('\n${r.content}');
    if (r.followUp.isNotEmpty) out.write('\n후속 조치: ${r.followUp}');
  }
  return out.toString();
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// 앱의 모든 자료. 화면은 이 객체를 지켜보다가 바뀌면 다시 그린다.
class AppStore extends ChangeNotifier {
  AppStore(this._prefs);

  final SharedPreferencesAsync _prefs;
  final Map<Kind, Table> tables = {for (final k in Kind.values) k: Table()};

  bool dailyPopup = true;
  String _lastDailyPopup = '';

  /// 자료를 손으로 고쳤을 때 불린다 (서버 동기화 예약용).
  VoidCallback? onEdited;

  /// 읽지 못한 자료가 있었는지. 원본은 따로 보관한다.
  bool loadFailed = false;

  static String _key(Kind kind) => 'oht.${kind.key}';

  Future<void> load() async {
    for (final kind in Kind.values) {
      final raw = await _prefs.getString(_key(kind));
      if (raw == null) continue;
      try {
        tables[kind]!.load(kind, jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // 덮어써서 잃어버리지 않도록 읽지 못한 원본을 남겨 둔다.
        loadFailed = true;
        tables[kind] = Table();
        await _prefs.setString('${_key(kind)}.broken', raw);
      }
    }
    dailyPopup = await _prefs.getBool('oht.dailyPopup') ?? true;
    _lastDailyPopup = await _prefs.getString('oht.lastDailyPopup') ?? '';
  }

  Future<void> _writes = Future.value();

  /// 저장은 순서대로 하나씩 처리한다.
  Future<void> save(Iterable<Kind> kinds) {
    final data = {
      for (final k in kinds) _key(k): jsonEncode(tables[k]!.toJson()),
    };
    final result = _writes.then((_) async {
      for (final e in data.entries) {
        await _prefs.setString(e.key, e.value);
      }
    });
    _writes = result.catchError((Object _) {});
    return result;
  }

  Iterable<T> _all<T extends Entity>(Kind kind) =>
      tables[kind]!.items.values.cast<T>();

  List<Student> get students =>
      _all<Student>(Kind.students).toList()..sort(compareStudents);

  List<Record> get records =>
      _all<Record>(Kind.records).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  List<Schedule> get schedules =>
      _all<Schedule>(Kind.schedules).toList()
        ..sort((a, b) => a.start.compareTo(b.start));

  List<Memo> get memos => _all<Memo>(Kind.memos).toList()
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });

  Student? student(String id) => tables[Kind.students]!.items[id] as Student?;

  Schedule? schedule(String id) =>
      tables[Kind.schedules]!.items[id] as Schedule?;

  List<Record> recordsOf(String studentId) =>
      records.where((r) => r.studentId == studentId).toList();

  List<Schedule> schedulesOn(DateTime day) =>
      schedules.where((s) => isSameDay(s.start, day)).toList();

  static Kind _kindOf(Entity entity) => switch (entity) {
    Student() => Kind.students,
    Record() => Kind.records,
    Schedule() => Kind.schedules,
    _ => Kind.memos,
  };

  Future<void> _edited(Set<Kind> kinds) async {
    notifyListeners();
    await save(kinds);
    onEdited?.call();
  }

  Future<void> put(Entity entity) => putAll([entity]);

  Future<void> putAll(Iterable<Entity> entities) {
    final kinds = <Kind>{};
    for (final entity in entities) {
      final kind = _kindOf(entity);
      tables[kind]!.put(entity);
      kinds.add(kind);
    }
    return _edited(kinds);
  }

  Future<void> remove(Entity entity) {
    final kind = _kindOf(entity);
    tables[kind]!.remove(entity.id);
    return _edited({kind});
  }

  /// 학생을 지우면 그 학생의 기록도 함께 지우고, 일정에서는 연결만 끊는다.
  Future<void> removeStudent(Student student) {
    for (final record in recordsOf(student.id)) {
      tables[Kind.records]!.remove(record.id);
    }
    for (final s in schedules.where((s) => s.studentId == student.id)) {
      tables[Kind.schedules]!.put(
        Schedule(
          id: s.id,
          title: s.title,
          start: s.start,
          remindMinutes: s.remindMinutes,
          memo: s.memo,
          done: s.done,
        ),
      );
    }
    tables[Kind.students]!.remove(student.id);
    return _edited({Kind.students, Kind.records, Kind.schedules});
  }

  /// 모든 자료를 지우고, 지웠다는 표시를 남겨 서버와 다른 기기에서도 지워지게 한다.
  Future<void> removeEverything() {
    for (final table in tables.values) {
      for (final id in table.items.keys.toList()) {
        table.remove(id);
      }
    }
    return _edited(Kind.values.toSet());
  }

  /// 이 기기에서만 비운다. 서버 자료는 그대로다.
  Future<void> clearDevice() async {
    for (final kind in Kind.values) {
      tables[kind] = Table();
      await _prefs.remove('${_key(kind)}.broken');
    }
    loadFailed = false;
    notifyListeners();
    await save(Kind.values);
  }

  /// 동기화로 바뀐 내용을 저장하고 화면에 알린다.
  Future<void> syncedChanges(Iterable<Kind> kinds) async {
    notifyListeners();
    await save(kinds);
  }

  Set<String> get usedPhotos => {
    for (final s in _all<Student>(Kind.students))
      if (s.photo.isNotEmpty) s.photo,
    for (final r in _all<Record>(Kind.records)) ...r.photos,
  };

  Future<void> setDailyPopup(bool value) async {
    dailyPopup = value;
    notifyListeners();
    await _prefs.setBool('oht.dailyPopup', value);
  }

  /// 오늘 처음 연 것이면 true. 하루에 한 번만 true가 된다.
  bool takeDailyPopup() {
    final now = DateTime.now();
    final today = '${now.year}-${now.month}-${now.day}';
    if (!dailyPopup || _lastDailyPopup == today) return false;
    _lastDailyPopup = today;
    unawaited(_prefs.setString('oht.lastDailyPopup', today));
    return true;
  }
}

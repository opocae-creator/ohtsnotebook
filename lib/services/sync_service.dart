import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../store.dart';

/// Firebase 접속 정보. GitHub Secrets에 넣은 설정 파일에서 빌드할 때 채워진다.
abstract final class FirebaseConfig {
  static const _projectId = String.fromEnvironment('FB_PROJECT_ID');
  static const _senderId = String.fromEnvironment('FB_SENDER_ID');
  static const _bucket = String.fromEnvironment('FB_BUCKET');
  static const _androidKey = String.fromEnvironment('FB_ANDROID_API_KEY');
  static const _androidApp = String.fromEnvironment('FB_ANDROID_APP_ID');
  static const _iosKey = String.fromEnvironment('FB_IOS_API_KEY');
  static const _iosApp = String.fromEnvironment('FB_IOS_APP_ID');
  static const _iosBundle = String.fromEnvironment('FB_IOS_BUNDLE_ID');

  static FirebaseOptions? get options {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final apiKey = ios ? _iosKey : _androidKey;
    final appId = ios ? _iosApp : _androidApp;
    if (apiKey.isEmpty || appId.isEmpty || _projectId.isEmpty) return null;
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      storageBucket: _bucket.isEmpty ? null : _bucket,
      iosBundleId: ios ? _iosBundle : null,
    );
  }
}

/// 사용자에게 그대로 보여 줄 수 있는 오류.
class SyncException implements Exception {
  SyncException(this.message);
  final String message;
}

/// 로그인과 서버 동기화.
///
/// 원본은 항상 휴대폰 안에 있고, 로그인했을 때만 서버와 맞춘다.
/// Firebase를 설정하지 않으면 [available]이 false이고 나머지 기능은 그대로 쓸 수 있다.
class SyncService extends ChangeNotifier {
  SyncService(this._store, this._prefs);

  final AppStore _store;
  final SharedPreferencesAsync _prefs;

  bool available = false;
  bool syncing = false;
  String? error;
  DateTime? lastSync;
  Timer? _timer;

  static const _ownerKey = 'oht.sync.owner';
  static const _cursorKey = 'oht.sync.cursor';
  static const _timeout = Duration(seconds: 40);

  User? get _user => available ? FirebaseAuth.instance.currentUser : null;

  bool get signedIn => _user != null;

  String get email => _user?.email ?? '';

  Future<void> init() async {
    final options = FirebaseConfig.options;
    if (options == null) return;
    try {
      await Firebase.initializeApp(options: options);
      // 휴대폰 저장은 앱이 직접 하므로 같은 내용을 이중으로 남기지 않는다.
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: false,
      );
      // 저장된 로그인 상태를 불러올 때까지 기다린다.
      await FirebaseAuth.instance.authStateChanges().first.timeout(
        const Duration(seconds: 5),
      );
      available = true;
    } catch (e) {
      debugPrint('Firebase 시작 실패: $e');
      available = Firebase.apps.isNotEmpty;
    }
    notifyListeners();
    if (signedIn) unawaited(sync());
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
      throw SyncException(_message(e.code));
    } on TimeoutException {
      throw SyncException('서버 응답이 없습니다. 인터넷 연결을 확인해 주세요.');
    }
  }

  static String _message(String code) => switch (code) {
    'invalid-email' => '이메일 주소 형식을 확인해 주세요.',
    'invalid-credential' ||
    'user-not-found' ||
    'wrong-password' => '이메일 또는 비밀번호가 맞지 않습니다.',
    'email-already-in-use' => '이미 가입된 이메일입니다.',
    'weak-password' => '비밀번호를 더 길고 복잡하게 정해 주세요.',
    'too-many-requests' => '시도가 너무 많았습니다. 잠시 후 다시 해 주세요.',
    'network-request-failed' || 'unavailable' => '인터넷 연결을 확인해 주세요.',
    'permission-denied' => '서버 접근이 거부되었습니다. Firestore 보안 규칙을 확인해 주세요.',
    'operation-not-allowed' => 'Firebase 콘솔에서 이메일/비밀번호 로그인을 켜 주세요.',
    _ => '문제가 생겼습니다. ($code)',
  };

  Future<void> signIn(String email, String password, {bool create = false}) =>
      _guard(() async {
        final auth = FirebaseAuth.instance;
        if (create) {
          await auth.createUserWithEmailAndPassword(
            email: email,
            password: password,
          );
        } else {
          await auth.signInWithEmailAndPassword(
            email: email,
            password: password,
          );
        }
        final owner = await _prefs.getString(_ownerKey);
        final hasData = _store.tables.values.any((t) => t.items.isNotEmpty);
        if (owner != null && owner != _user!.uid) {
          if (hasData) {
            await auth.signOut();
            throw SyncException(
              '이 기기에는 다른 계정의 자료가 있습니다. '
              '섞이지 않도록 "이 기기 자료 비우기"를 먼저 해 주세요.',
            );
          }
          await _prefs.remove(_cursorKey);
        }
        if (owner != _user!.uid) {
          // 처음 연결하는 계정: 이 기기의 자료를 모두 올릴 대상으로 표시한다.
          for (final table in _store.tables.values) {
            table.dirty.addAll(table.items.keys);
          }
          await _store.save(Kind.values);
          await _prefs.setString(_ownerKey, _user!.uid);
        }
        notifyListeners();
        unawaited(sync());
      });

  Future<void> resetPassword(String email) =>
      _guard(() => FirebaseAuth.instance.sendPasswordResetEmail(email: email));

  Future<void> signOut() async {
    _timer?.cancel();
    await FirebaseAuth.instance.signOut();
    error = null;
    lastSync = null;
    notifyListeners();
  }

  /// 로그아웃한 뒤 이 기기의 자료만 비운다.
  Future<void> clearDevice() async {
    if (signedIn) await signOut();
    await _store.clearDevice();
    await _prefs.remove(_ownerKey);
    await _prefs.remove(_cursorKey);
  }

  /// 자료를 고친 뒤 잠시 기다렸다가 한 번에 올린다.
  void scheduleSync() {
    if (!signedIn) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 4), () => unawaited(sync()));
  }

  bool _again = false;

  Future<void> sync() async {
    final user = _user;
    if (user == null) return;
    if (syncing) {
      _again = true;
      return;
    }
    syncing = true;
    error = null;
    notifyListeners();
    try {
      await _guard(() async {
        await _pull(user.uid);
        await _push(user.uid);
      });
      lastSync = DateTime.now();
    } on SyncException catch (e) {
      error = e.message;
    } catch (e) {
      error = '동기화하지 못했습니다. ($e)';
    } finally {
      syncing = false;
      notifyListeners();
    }
    if (_again) {
      _again = false;
      scheduleSync();
    }
  }

  /// 동기화 도중에 로그아웃했거나 계정이 바뀌었으면 멈춘다.
  void _ensureSame(String uid) {
    if (_user?.uid != uid) throw SyncException('동기화를 멈췄습니다.');
  }

  CollectionReference<Map<String, dynamic>> _collection(String uid, Kind k) =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection(k.key);

  /// 지난번 이후 서버에서 바뀐 것만 받는다.
  Future<void> _pull(String uid) async {
    final cursor = await _prefs.getInt(_cursorKey);
    var newest = cursor ?? 0;
    final changed = <Kind>{};
    for (final kind in Kind.values) {
      Query<Map<String, dynamic>> query = _collection(uid, kind);
      if (cursor != null) {
        // 거의 동시에 저장된 문서를 놓치지 않도록 5분을 겹쳐 읽는다.
        final since = cursor - const Duration(minutes: 5).inMilliseconds;
        query = query.where(
          'syncedAt',
          isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(since),
        );
      }
      final snapshot = await query
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);
      _ensureSame(uid);
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['syncedAt'] case final Timestamp at) {
          if (at.millisecondsSinceEpoch > newest) {
            newest = at.millisecondsSinceEpoch;
          }
        }
        if (_store.tables[kind]!.merge(kind, data)) changed.add(kind);
      }
    }
    if (changed.isNotEmpty) await _store.syncedChanges(changed);
    if (newest > 0) await _prefs.setInt(_cursorKey, newest);
  }

  /// 이 기기에서 고친 것만 올린다.
  Future<void> _push(String uid) async {
    for (final kind in Kind.values) {
      final table = _store.tables[kind]!;
      final ids = table.dirty.toList();
      for (var i = 0; i < ids.length; i += 400) {
        final batch = FirebaseFirestore.instance.batch();
        final sent = <String, DateTime?>{};
        for (final id in ids.skip(i).take(400)) {
          final doc = table.document(id);
          if (doc == null) continue;
          sent[id] = table.stampOf(id);
          batch.set(_collection(uid, kind).doc(id), {
            ...doc,
            'syncedAt': FieldValue.serverTimestamp(),
          });
        }
        _ensureSame(uid);
        await batch.commit().timeout(_timeout);
        _ensureSame(uid);
        for (final e in sent.entries) {
          // 올리는 사이에 다시 고친 자료는 다음 번에 또 올린다.
          if (table.stampOf(e.key) == e.value) table.dirty.remove(e.key);
        }
      }
      if (ids.isNotEmpty) await _store.save([kind]);
    }
  }
}

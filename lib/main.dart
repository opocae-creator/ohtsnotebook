import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'models.dart';
import 'screens/home_screen.dart';
import 'screens/memo_screen.dart';
import 'screens/schedule_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/student_screen.dart';
import 'services/notification_service.dart';
import 'services/photo_service.dart';
import 'services/sync_service.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = SharedPreferencesAsync();
  store = AppStore(prefs);
  notifications = NotificationService();
  sync = SyncService(store, prefs);
  photos = await PhotoService.open();
  await store.load();
  store.onEdited = sync.scheduleSync;
  runApp(const OhtApp());
}

class OhtApp extends StatelessWidget {
  const OhtApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ohtsnotebook',
    debugShowCheckedModeBanner: false,
    navigatorKey: navigatorKey,
    theme: buildTheme(),
    locale: const Locale('ko', 'KR'),
    supportedLocales: const [Locale('ko', 'KR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const Shell(),
  );
}

/// 아래쪽 탭과 일정 팝업을 담당하는 첫 화면.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _clock;
  DateTime _checkedUntil = DateTime.now();
  bool _popupOpen = false;
  String _scheduleSignature = '';

  static const _tabs = [
    (Icons.today_outlined, Icons.today, '오늘'),
    (Icons.people_outline, Icons.people, '학생'),
    (Icons.calendar_month_outlined, Icons.calendar_month, '일정'),
    (Icons.sticky_note_2_outlined, Icons.sticky_note_2, '메모'),
    (Icons.settings_outlined, Icons.settings, '설정'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_refreshNotifications);
    _clock = Timer.periodic(const Duration(seconds: 15), (_) => _checkDue());
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    notifications.onOpen = _openSchedule;
    String? launchedFrom;
    try {
      launchedFrom = await notifications.init();
    } catch (error) {
      debugPrint('알림 준비 실패: $error');
    }
    _refreshNotifications();
    if (!store.loadFailed) {
      unawaited(photos.cleanUp(store.usedPhotos).catchError((Object _) {}));
    }
    unawaited(sync.init());
    if (!mounted) return;
    if (store.loadFailed) {
      showMessage(context, '일부 자료를 읽지 못했습니다. 원본은 기기에 따로 보관했습니다.');
    }
    if (launchedFrom != null) {
      _openSchedule(launchedFrom);
    } else {
      await _showToday();
    }
  }

  /// 일정이 바뀌었을 때만 알림을 다시 예약한다.
  void _refreshNotifications() {
    final list = store.schedules;
    final signature = list
        .map(
          (s) => '${s.id}|${s.title}|${s.start}|${s.remindMinutes}|${s.done}',
        )
        .join('\n');
    if (signature == _scheduleSignature) return;
    _scheduleSignature = signature;
    unawaited(notifications.reschedule(list));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // 꺼져 있던 동안의 알림은 휴대폰 알림으로 이미 떴으므로 건너뛴다.
    // 날짜가 바뀌었을 수 있으므로 화면도 다시 그린다.
    setState(() => _checkedUntil = DateTime.now());
    _showToday();
    unawaited(sync.sync());
  }

  /// 앱을 보고 있을 때 알림 시각이 되면 화면 가운데에 팝업을 띄운다.
  void _checkDue() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (_popupOpen || (state != null && state != AppLifecycleState.resumed)) {
      return;
    }
    final now = DateTime.now();
    final due = [
      for (final s in store.schedules)
        if (s.remindAt case final at?)
          if (at.isAfter(_checkedUntil) && !at.isAfter(now)) s,
    ];
    _checkedUntil = now;
    if (due.isNotEmpty) _popup('일정 알림', due);
  }

  Future<void> _showToday() async {
    if (_popupOpen) return;
    final today = store
        .schedulesOn(DateTime.now())
        .where((s) => !s.done)
        .toList();
    if (today.isEmpty || !store.takeDailyPopup()) return;
    await _popup('오늘 일정 ${today.length}개', today);
  }

  void _openSchedule(String id) {
    final schedule = store.schedule(id);
    if (schedule != null && !_popupOpen) _popup('일정 알림', [schedule]);
  }

  Future<void> _popup(String title, List<Schedule> list) async {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    _popupOpen = true;
    await showDialog<void>(
      context: context,
      builder: (_) => SchedulePopup(title: title, schedules: list),
    );
    _popupOpen = false;
  }

  @override
  void dispose() {
    _clock?.cancel();
    store.removeListener(_refreshNotifications);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 700 && size.height >= 500;
    final body = IndexedStack(
      index: _tab,
      children: [
        HomeScreen(onOpenTab: (i) => setState(() => _tab = i)),
        const StudentScreen(),
        const ScheduleScreen(),
        const MemoScreen(),
        const SettingsScreen(),
      ],
    );
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              child: NavigationRail(
                backgroundColor: Colors.white,
                indicatorColor: Palette.fill,
                labelType: NavigationRailLabelType.all,
                selectedIndex: _tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                destinations: [
                  for (final (icon, selected, label) in _tabs)
                    NavigationRailDestination(
                      icon: Icon(icon),
                      selectedIcon: Icon(selected),
                      label: Text(label),
                    ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Palette.line)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            for (final (icon, selected, label) in _tabs)
              NavigationDestination(
                icon: Icon(icon),
                selectedIcon: Icon(selected),
                label: label,
              ),
          ],
        ),
      ),
    );
  }
}

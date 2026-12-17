import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import '../services/sync_service.dart';
import '../theme.dart';
import '../widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _clearDevice(BuildContext context) async {
    final ok = await confirm(
      context,
      title: '이 기기의 자료를 비울까요?',
      message: sync.signedIn
          ? '로그아웃하고 이 기기의 자료와 사진을 지웁니다. '
                '서버에 올라간 글은 남아 있어서 다시 로그인하면 돌아오지만, 사진은 돌아오지 않습니다.'
          : '이 기기의 자료와 사진이 모두 사라집니다. 되돌릴 수 없습니다.',
      action: '비우기',
    );
    if (!ok) return;
    await sync.clearDevice();
    await photos.cleanUp(store.usedPhotos);
    if (context.mounted) showMessage(context, '이 기기의 자료를 비웠습니다.');
  }

  Future<void> _removeEverything(BuildContext context) async {
    final ok = await confirm(
      context,
      title: '모든 자료를 지울까요?',
      message:
          '학생, 기록, 일정, 메모, 사진이 이 기기와 서버, '
          '같은 계정의 다른 기기에서 모두 지워집니다. 되돌릴 수 없습니다.',
      action: '모두 지우기',
    );
    if (!ok) return;
    await store.removeEverything();
    await photos.cleanUp(store.usedPhotos);
    await sync.sync();
    if (!context.mounted) return;
    showMessage(
      context,
      sync.error == null
          ? '모든 자료를 지웠습니다.'
          : '이 기기에서는 지웠습니다. 서버는 다음 동기화 때 지워집니다.',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('설정')),
    body: ListenableBuilder(
      listenable: Listenable.merge([store, sync]),
      builder: (context, _) => PageBody(
        bottom: 40,
        children: [
          const SectionTitle('일정'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('하루 첫 실행 때 오늘 일정 팝업'),
            value: store.dailyPopup,
            onChanged: store.setDailyPopup,
          ),
          const SectionTitle('서버 동기화'),
          if (!sync.available)
            const Text(
              'Firebase가 연결되지 않아 이 기기에만 저장합니다.\n'
              '연결하는 방법은 함께 받은 README에 있습니다.',
              style: TextStyle(color: Palette.subtle, height: 1.5),
            )
          else if (sync.signedIn)
            const _Account()
          else
            const _SignInForm(),
          const SectionTitle('자료 지우기'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('이 기기 자료 비우기'),
            subtitle: const Text('휴대폰을 바꾸거나 다른 사람에게 넘길 때'),
            onTap: () => _clearDevice(context),
          ),
          if (sync.signedIn)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                '모든 자료 지우기',
                style: TextStyle(color: Palette.danger),
              ),
              subtitle: const Text('학년이 끝나 서버 자료까지 없앨 때'),
              onTap: () => _removeEverything(context),
            ),
        ],
      ),
    ),
  );
}

class _Account extends StatelessWidget {
  const _Account();

  @override
  Widget build(BuildContext context) {
    final last = sync.lastSync;
    final status = sync.syncing
        ? '동기화하는 중…'
        : sync.error ??
              (last == null
                  ? '아직 동기화하지 않았습니다.'
                  : '${formatDate(last)} ${formatTime(last)}에 동기화했습니다.');
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sync.email,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            status,
            style: TextStyle(
              color: sync.error == null ? Palette.subtle : Palette.danger,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton(
                onPressed: sync.syncing ? null : sync.sync,
                child: const Text('지금 동기화'),
              ),
              OutlinedButton(
                onPressed: sync.signOut,
                child: const Text('로그아웃'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SignInForm extends StatefulWidget {
  const _SignInForm();

  @override
  State<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<_SignInForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    String? message = done;
    try {
      await action();
    } on SyncException catch (e) {
      message = e.message;
    } catch (e) {
      message = '문제가 생겼습니다. ($e)';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) showMessage(context, message);
  }

  void _submit({required bool create}) {
    final email = _email.text.trim();
    if (email.isEmpty || _password.text.isEmpty) {
      showMessage(context, '이메일과 비밀번호를 입력해 주세요.');
      return;
    }
    _run(() => sync.signIn(email, _password.text, create: create));
  }

  void _reset() {
    final email = _email.text.trim();
    if (email.isEmpty) {
      showMessage(context, '이메일을 먼저 입력해 주세요.');
      return;
    }
    _run(() => sync.resetPassword(email), done: '비밀번호를 다시 정하는 메일을 보냈습니다.');
  }

  @override
  Widget build(BuildContext context) => AutofillGroup(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '로그인하면 글로 쓴 자료가 선생님의 Firebase 서버에 저장되고, '
          '같은 계정의 다른 기기와 맞춰집니다. 사진은 올리지 않습니다.',
          style: TextStyle(color: Palette.subtle, height: 1.5),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          decoration: const InputDecoration(labelText: '이메일'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _password,
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(labelText: '비밀번호'),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton(
              onPressed: _busy ? null : () => _submit(create: false),
              child: const Text('로그인'),
            ),
            OutlinedButton(
              onPressed: _busy ? null : () => _submit(create: true),
              child: const Text('계정 만들기'),
            ),
            TextButton(
              onPressed: _busy ? null : _reset,
              child: const Text('비밀번호 찾기'),
            ),
          ],
        ),
      ],
    ),
  );
}

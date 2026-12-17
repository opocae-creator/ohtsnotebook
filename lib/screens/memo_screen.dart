import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class MemoScreen extends StatefulWidget {
  const MemoScreen({super.key});

  @override
  State<MemoScreen> createState() => _MemoScreenState();
}

class _MemoScreenState extends State<MemoScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('메모')),
    floatingActionButton: FloatingActionButton(
      heroTag: null,
      tooltip: '메모 쓰기',
      onPressed: () => push<void>(context, const MemoEditScreen()),
      child: const Icon(Icons.edit_outlined),
    ),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final all = store.memos;
        final list = all.where((m) => m.text.contains(_query)).toList();
        return PageBody(
          children: [
            if (all.isNotEmpty) ...[
              TextField(
                decoration: const InputDecoration(
                  hintText: '메모 검색',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
              const SizedBox(height: 14),
            ],
            if (list.isEmpty)
              EmptyNote(all.isEmpty ? '아직 메모가 없습니다.' : '찾는 메모가 없습니다.'),
            for (final m in list)
              MemoTile(
                m,
                onTap: () => push<void>(context, MemoEditScreen(memo: m)),
              ),
          ],
        );
      },
    ),
  );
}

class MemoTile extends StatelessWidget {
  const MemoTile(this.memo, {super.key, this.onTap});

  final Memo memo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                memo.heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (memo.pinned)
              const Icon(Icons.push_pin, size: 16, color: Palette.subtle),
          ],
        ),
        if (memo.rest.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            memo.rest,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Palette.subtle, height: 1.45),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          formatDate(memo.updatedAt),
          style: const TextStyle(fontSize: 12, color: Palette.subtle),
        ),
      ],
    ),
  );
}

class MemoEditScreen extends StatefulWidget {
  const MemoEditScreen({super.key, this.memo});

  final Memo? memo;

  @override
  State<MemoEditScreen> createState() => _MemoEditScreenState();
}

class _MemoEditScreenState extends State<MemoEditScreen> {
  late final _old = widget.memo;
  late final _text = TextEditingController(text: _old?.text);
  late bool _pinned = _old?.pinned ?? false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_text.text.trim().isEmpty) {
      showMessage(context, '메모 내용을 적어 주세요.');
      return;
    }
    await store.put(
      Memo(id: _old?.id, text: _text.text.trim(), pinned: _pinned),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: '이 메모를 지울까요?',
      message: '되돌릴 수 없습니다.',
      action: '지우기',
    );
    if (!ok) return;
    await store.remove(_old!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => LeaveGuard(
    changed: () =>
        _text.text != (_old?.text ?? '') || _pinned != (_old?.pinned ?? false),
    child: Scaffold(
      appBar: AppBar(
        title: const Text('메모'),
        actions: [
          IconButton(
            tooltip: _pinned ? '고정 풀기' : '위에 고정',
            onPressed: () => setState(() => _pinned = !_pinned),
            icon: Icon(_pinned ? Icons.push_pin : Icons.push_pin_outlined),
          ),
          if (_old != null)
            IconButton(
              tooltip: '메모 지우기',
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
            controller: _text,
            autofocus: _old == null,
            minLines: 12,
            maxLines: null,
            decoration: const InputDecoration(hintText: '첫 줄이 제목이 됩니다.'),
          ),
        ],
      ),
    ),
  );
}

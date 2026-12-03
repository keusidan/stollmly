import 'package:flutter/material.dart';

import '../app_state.dart';
import '../expression.dart';
import '../models.dart';
import 'chat_common.dart';
import 'memory_page.dart';
import 'portrait.dart';
import 'talks_page.dart';
import 'widgets.dart';

/// ソウル: キャラクターと 1 対 1 で話す画面。
class SoulPage extends StatefulWidget {
  const SoulPage({super.key});

  @override
  State<SoulPage> createState() => _SoulPageState();
}

class _SoulPageState extends State<SoulPage> with ChatActions<SoulPage> {
  String? _characterId;

  Character? _character(AppState state) => state.characterById(_characterId) ?? state.characters.firstOrNull;

  @override
  ChatSession? currentSession(AppState state) {
    final c = _character(state);
    return c == null ? null : state.latestSoulSession(c);
  }

  /// 分岐したトークは最新になるので、描き直すだけで切り替わる。
  @override
  void openSession(String sessionId) => setState(resetComposer);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final character = _character(state);
    final s = currentSession(state);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ソウル'),
        actions: [
          IconButton(
            tooltip: 'トーク一覧',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TalksPage())),
          ),
          if (s != null)
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'memory':
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => MemoryPage(sessionId: s.id)));
                  case 'note':
                    await editUserNote(state, s);
                  case 'persona':
                    await choosePersona(state, s);
                  case 'new':
                    openSession(state.newSession([character!]).id);
                  case 'delete':
                    if (await confirm(context, 'トークを削除', 'このトークを削除しますか？', ok: '削除')) state.deleteSession(s);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'memory', child: Text('記憶')),
                PopupMenuItem(value: 'note', child: Text('ユーザーノート')),
                PopupMenuItem(value: 'persona', child: Text('トークプロフィール')),
                PopupMenuItem(value: 'new', child: Text('新しいトーク')),
                PopupMenuItem(value: 'delete', child: Text('トークを削除')),
              ],
            ),
        ],
      ),
      body: SoulBackdrop(
        child: character == null
            ? const SoulEmptyState(icon: Icons.favorite_outline, title: 'キャラクターがいません', message: 'スタジオで作成してください。')
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    children: [
                      _selector(state, character),
                      if (s == null)
                        Expanded(child: _start(state, character))
                      else ...[
                        Expanded(
                          child: ChatTimeline(session: s, onAction: (m, a) => onMessageAction(state, s, m, a)),
                        ),
                        composerArea(state, s),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _selector(AppState state, Character selected) {
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final c in state.characters)
            Semantics(
              button: true,
              selected: c.id == selected.id,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() {
                  _characterId = c.id;
                  resetComposer();
                }),
                child: SizedBox(
                  width: 76,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            width: 2.5,
                            color: c.id == selected.id ? Theme.of(context).colorScheme.primary : Colors.transparent,
                          ),
                        ),
                        child: MiniPortrait(character: c, mood: Mood.neutral, size: 52),
                      ),
                      Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _start(AppState state, Character c) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 200,
              child: Portrait(character: c, mood: Mood.happy),
            ),
            const SizedBox(height: 12),
            Text(c.name, style: Theme.of(context).textTheme.titleLarge),
            if (c.tagline.isNotEmpty) Text(c.tagline, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => setState(() => state.newSession([c])),
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('話しかける'),
            ),
          ],
        ),
      ),
    );
  }
}

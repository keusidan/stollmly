import 'package:flutter/material.dart';

import '../app_state.dart';
import '../expression.dart';
import '../models.dart';
import 'chat_common.dart';
import 'memory_page.dart';
import 'portrait.dart';
import 'widgets.dart';

/// 物語画面。立ち絵と台詞のドラマ表示と、読み返せるノベル表示を切り替える。
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.sessionId});

  final String sessionId;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with ChatActions<ChatPage> {
  @override
  void initState() {
    super.initState();
    // 開いたトークの記憶を追いつかせる (既存の長いトークは初回にまとめて作られる)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      final s = currentSession(state);
      if (s != null) state.scheduleMemory(s, delay: const Duration(seconds: 1));
    });
  }

  @override
  ChatSession? currentSession(AppState state) => state.sessions.where((s) => s.id == widget.sessionId).firstOrNull;

  @override
  void openSession(String sessionId) =>
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ChatPage(sessionId: sessionId)));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = currentSession(state);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('このトークは削除されました')),
      );
    }
    final cast = s.characterIds.map(state.characterById).nonNulls.toList();
    final novel = s.novelMode;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.title, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
            Text(
              [
                if (s.parentTitle != null) '分岐',
                'プロフィール: ${state.personaFor(s)?.name ?? '未設定'}',
                ?state.settings.model,
              ].join(' · '),
              style: Theme.of(context).textTheme.labelSmall,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: novel ? 'ドラマ表示に切替' : 'ノベル表示に切替',
            icon: Icon(novel ? Icons.theater_comedy_outlined : Icons.menu_book_outlined),
            onPressed: () {
              s.novelMode = !novel;
              state.commit();
            },
          ),
          IconButton(
            tooltip: 'ユーザーノート',
            icon: Icon(s.userNote.trim().isEmpty ? Icons.sticky_note_2_outlined : Icons.sticky_note_2),
            onPressed: () => editUserNote(state, s),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              switch (v) {
                case 'memory':
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => MemoryPage(sessionId: s.id)));
                case 'persona':
                  await choosePersona(state, s);
                case 'new':
                  openSession(state.newSession(cast).id);
                case 'rename':
                  await renameSession(state, s);
                case 'delete':
                  if (await confirm(context, 'トークを削除', 'このトークを削除しますか？', ok: '削除') && context.mounted) {
                    Navigator.pop(context);
                    state.deleteSession(s);
                  }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'memory',
                child: ListTile(leading: Icon(Icons.psychology_outlined), title: Text('記憶')),
              ),
              PopupMenuItem(
                value: 'persona',
                child: ListTile(leading: Icon(Icons.badge_outlined), title: Text('トークプロフィール')),
              ),
              PopupMenuItem(
                value: 'new',
                child: ListTile(leading: Icon(Icons.add_comment), title: Text('新しいトーク')),
              ),
              PopupMenuItem(
                value: 'rename',
                child: ListTile(leading: Icon(Icons.edit), title: Text('タイトル変更')),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(leading: Icon(Icons.delete_outline), title: Text('トークを削除')),
              ),
            ],
          ),
        ],
      ),
      body: SoulBackdrop(
        child: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                children: [
                  _MemoryIndicator(session: s),
                  Expanded(
                    child: novel
                        ? ChatTimeline(session: s, onAction: (m, a) => onMessageAction(state, s, m, a))
                        : _Stage(session: s, onAction: (m, a) => onMessageAction(state, s, m, a)),
                  ),
                  composerArea(state, s),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 長期記憶を参照・整理していることを知らせる。
class _MemoryIndicator extends StatelessWidget {
  const _MemoryIndicator({required this.session});

  final ChatSession session;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final count = state.recalled[session.id] ?? 0;
    final busy = state.isMemoryBusy(session);
    if (!busy && count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: SoulBadge(icon: Icons.psychology_outlined, label: busy ? '記憶を整理中…' : '記憶 $count 件を思い出しました'),
    );
  }
}

/// ドラマ表示: 大きな立ち絵と、その下の台詞ボックス。
class _Stage extends StatelessWidget {
  const _Stage({required this.session, required this.onAction});

  final ChatSession session;
  final void Function(Message message, MessageAction action) onAction;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final line = session.messages.reversed.where((m) => m.role == MessageRole.character).firstOrNull;
    final last = session.messages.lastOrNull;
    final speaker = state.characterById(line?.characterId ?? session.characterIds.firstOrNull);
    final generating = state.isGenerating(session);
    // 生成中の発言がまだ一覧にない場合や、最後が自分の発言の場合
    final mine = last?.role == MessageRole.user ? last : null;
    final expression = expressionOf(line?.content ?? '');

    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Portrait(character: speaker, mood: Mood.of(expression)),
            ),
          ),
          if (mine != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(48, 4, 16, 0),
              child: Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onLongPress: () => _menu(context, mine),
                  onSecondaryTap: () => _menu(context, mine),
                  child: SoulBadge(
                    label: _short(mine.content),
                    icon: Icons.person_outline,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.52),
            child: _DialogueBox(
              session: session,
              line: line,
              speaker: speaker,
              expression: expression,
              generating: generating,
              onAction: onAction,
            ),
          ),
        ],
      ),
    );
  }

  static String _short(String text) {
    final line = text.replaceAll('\n', ' ').trim();
    return line.characters.length <= 28 ? line : '${line.characters.take(28)}…';
  }

  Future<void> _menu(BuildContext context, Message m) async {
    final action = await showMessageMenu(context, m);
    if (action != null) onAction(m, action);
  }
}

class _DialogueBox extends StatelessWidget {
  const _DialogueBox({
    required this.session,
    required this.line,
    required this.speaker,
    required this.expression,
    required this.generating,
    required this.onAction,
  });

  final ChatSession session;
  final Message? line;
  final Character? speaker;
  final String expression;
  final bool generating;
  final void Function(Message message, MessageAction action) onAction;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = soulPalette(context);
    final m = line;
    final isLast = m != null && session.messages.lastOrNull?.id == m.id;
    final waiting = generating && (!isLast || m.content.isEmpty);
    final text = m == null ? (speaker?.tagline ?? '') : displayText(m.content, streaming: generating);
    final canSpeak = m != null && !generating && text.trim().isNotEmpty && state.settings.ttsBaseUrl.trim().isNotEmpty;
    final speaking = m != null && state.ttsMessageId == m.id;
    final canRedo = isLast && !generating && session.messages.any((x) => x.role == MessageRole.user);

    Widget action(String tooltip, IconData icon, VoidCallback? onPressed) =>
        IconButton(tooltip: tooltip, visualDensity: VisualDensity.compact, icon: Icon(icon), onPressed: onPressed);

    return GlassPanel(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [soulColor(p.primary), soulColor(p.secondary)]),
                    borderRadius: BorderRadius.circular(p.radiusMd),
                  ),
                  child: Text(
                    speaker?.name ?? '???',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onPrimary),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SoulBadge(label: Mood.of(expression).label, icon: Icons.auto_awesome_rounded),
            ],
          ),
          const SizedBox(height: 8),
          Flexible(
            child: GestureDetector(
              onLongPress: m == null || generating ? null : () => _menu(context, m),
              onSecondaryTap: m == null || generating ? null : () => _menu(context, m),
              child: SingleChildScrollView(
                // 生成中は末尾を追いかける
                reverse: generating,
                child: SizedBox(
                  width: double.infinity,
                  child: waiting
                      ? const Align(alignment: Alignment.centerLeft, child: TypingDots())
                      : RoleplayText(text, style: const TextStyle(fontSize: 16)),
                ),
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (canRedo && m.alternates.length > 1) ...[
                action('前の候補', Icons.chevron_left, () => onAction(m, MessageAction.previous)),
                Text('${m.selected + 1} / ${m.alternates.length}', style: Theme.of(context).textTheme.labelSmall),
                action('次の候補', Icons.chevron_right, () => onAction(m, MessageAction.next)),
              ],
              if (canSpeak)
                action(
                  speaking ? '読み上げを停止' : '音声で読み上げる',
                  speaking ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
                  () => onAction(m, MessageAction.speak),
                ),
              if (canRedo) action('再生成', Icons.refresh, () => onAction(m, MessageAction.regenerate)),
              if (m != null && !generating) ...[
                action('編集', Icons.edit_outlined, () => onAction(m, MessageAction.edit)),
                action('ここから巻き戻す', Icons.restore, () => onAction(m, MessageAction.rewind)),
                action('その他の操作', Icons.more_horiz, () => _menu(context, m)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _menu(BuildContext context, Message m) async {
    final isLast = session.messages.lastOrNull?.id == m.id;
    final action = await showMessageMenu(context, m, canContinue: isLast);
    if (action != null) onAction(m, action);
  }
}

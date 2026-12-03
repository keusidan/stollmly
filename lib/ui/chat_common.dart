import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../expression.dart';
import '../models.dart';
import 'composer_keys.dart';
import 'connect_page.dart';
import 'personas_page.dart';
import 'portrait.dart';
import 'widgets.dart';

/// 物語画面とソウル画面で共通の、入力欄と発言に対する操作。
mixin ChatActions<T extends StatefulWidget> on State<T> {
  final input = TextEditingController();
  // Enter で送信、Shift+Enter で改行 (ハードウェアキーボード)
  late final focus = composerFocusNode(controller: input, onSend: _sendFromKeyboard);
  List<String> suggestions = const [];
  bool suggesting = false;

  /// グループトークで次に話させるキャラ。null なら順番に自動。
  String? nextSpeakerId;

  /// 表示中のトーク。
  ChatSession? currentSession(AppState state);

  /// 分岐などで別のトークに移る。
  void openSession(String sessionId);

  @override
  void dispose() {
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  /// トークを切り替えたときに、前のトーク向けの入力を持ち越さない。
  void resetComposer() {
    input.clear();
    suggestions = const [];
    nextSpeakerId = null;
  }

  Future<void> run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> send(AppState state, ChatSession s) async {
    final text = input.text;
    // 空のまま送っても何もしない (応答だけ欲しいときは「応答を生成」ボタン)
    if (state.isGenerating(s) || text.trim().isEmpty) return;
    input.clear();
    setState(() => suggestions = const []);
    await run(() => state.sendUserMessage(s, text, speaker: state.characterById(nextSpeakerId)));
  }

  void _sendFromKeyboard() {
    final state = AppScope.read(context);
    final s = currentSession(state);
    if (s != null) send(state, s);
  }

  Future<void> suggest(AppState state, ChatSession s) async {
    setState(() => suggesting = true);
    try {
      final list = await state.suggestReplies(s);
      if (mounted) setState(() => suggestions = list);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => suggesting = false);
    }
  }

  /// 未接続の案内、応答の生成ボタン、選択肢、話者の指定、入力欄。
  Widget composerArea(AppState state, ChatSession s) {
    final generating = state.isGenerating(s);
    final cast = s.characterIds.map(state.characterById).nonNulls.toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (state.connection != ConnectionStatus.connected)
          ListTile(
            dense: true,
            leading: const Icon(Icons.link_off),
            title: Text(state.connection == ConnectionStatus.connecting ? 'LLM ホストに接続しています…' : 'LLM ホストに接続されていません'),
            trailing: TextButton(onPressed: () => showConnectionSheet(context), child: const Text('接続する')),
          ),
        if (!generating && s.messages.isNotEmpty && s.messages.last.role == MessageRole.user)
          TextButton.icon(
            onPressed: () => run(() => state.sendUserMessage(s, '', speaker: state.characterById(nextSpeakerId))),
            icon: const Icon(Icons.play_arrow),
            label: const Text('応答を生成'),
          ),
        if (suggestions.isNotEmpty) _choices(),
        if (s.isGroup) _speakerPicker(cast),
        _composer(state, s, generating),
      ],
    );
  }

  Widget _choices() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 168),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        children: [
          for (final text in suggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SoulChip(
                label: text,
                onTap: () {
                  input.text = text;
                  setState(() => suggestions = const []);
                  focus.requestFocus();
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _speakerPicker(List<Character> cast) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: const Text('順番に'),
              selected: nextSpeakerId == null,
              onSelected: (_) => setState(() => nextSpeakerId = null),
            ),
          ),
          for (final c in cast)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                avatar: CharacterAvatar(c, radius: 10),
                label: Text(c.name),
                selected: nextSpeakerId == c.id,
                onSelected: (_) => setState(() => nextSpeakerId = c.id),
              ),
            ),
        ],
      ),
    );
  }

  Widget _composer(AppState state, ChatSession s, bool generating) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            tooltip: '返答のおすすめ',
            icon: suggesting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.bolt),
            onPressed: (suggesting || generating) ? null : () => suggest(state, s),
          ),
          IconButton(
            tooltip: '描写 (*…*) を挿入',
            icon: const Icon(Icons.format_italic),
            onPressed: () {
              final sel = input.selection;
              final text = input.text;
              final start = sel.isValid ? sel.start : text.length;
              final end = sel.isValid ? sel.end : text.length;
              input.value = TextEditingValue(
                text: '${text.substring(0, start)}*${text.substring(start, end)}*${text.substring(end)}',
                selection: TextSelection.collapsed(offset: end + 1),
              );
              focus.requestFocus();
            },
          ),
          Expanded(
            child: TextField(
              controller: input,
              focusNode: focus,
              minLines: 1,
              maxLines: 6,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: 'メッセージ',
                filled: true,
                fillColor: scheme.surfaceContainerHighest,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 4),
          generating
              ? IconButton.filledTonal(
                  tooltip: '停止',
                  icon: const Icon(Icons.stop),
                  onPressed: () => state.stopGeneration(s),
                )
              : IconButton.filled(tooltip: '送信', icon: const Icon(Icons.send), onPressed: () => send(state, s)),
        ],
      ),
    );
  }

  Future<void> onMessageAction(AppState state, ChatSession s, Message m, MessageAction action) async {
    switch (action) {
      case MessageAction.copy:
        await Clipboard.setData(ClipboardData(text: displayText(m.content)));
        if (mounted) showInfo(context, 'コピーしました');
      case MessageAction.edit:
        final edited = await editText(context, 'メッセージを編集', m.content);
        if (edited != null && edited.trim().isNotEmpty) state.editMessage(s, m, edited.trim());
      case MessageAction.editResend:
        final edited = await editText(
          context,
          '編集して送り直す',
          m.content,
          help: 'この発言を書き換えて、ここから会話をやり直します。以降の発言は消えます (残したい場合は先に「分岐」してください)。',
        );
        if (edited != null && edited.trim().isNotEmpty) {
          await run(() => state.editAndResend(s, m, edited, speaker: state.characterById(nextSpeakerId)));
        }
      case MessageAction.rewind:
        if (await confirm(context, 'ここから削除', 'このメッセージ以降をすべて削除して、ここから会話をやり直しますか？', ok: '削除')) {
          state.rewindTo(s, m);
        }
      case MessageAction.branch:
        final branch = state.branchSession(s, m);
        if (mounted) openSession(branch.id);
      case MessageAction.regenerate:
        await run(() => state.regenerate(s));
      case MessageAction.continueText:
        await run(() => state.continueLast(s));
      case MessageAction.previous:
        if (m.selected > 0) state.selectAlternate(s, m, m.selected - 1);
      case MessageAction.next:
        if (m.selected < m.alternates.length - 1) {
          state.selectAlternate(s, m, m.selected + 1);
        } else {
          // 最後の候補でさらに進めたら再生成する
          await run(() => state.regenerate(s));
        }
      case MessageAction.speak:
        await run(() => state.toggleSpeakMessage(m));
    }
  }

  Future<void> editUserNote(AppState state, ChatSession s) async {
    final text = await editText(
      context,
      'ユーザーノート',
      s.userNote,
      help: 'このトークで AI に毎回渡す備忘録です。忘れてほしくない設定や出来事、呼び方などを書いておきます。',
    );
    if (text != null) {
      s.userNote = text;
      state.commit();
    }
  }

  Future<void> renameSession(AppState state, ChatSession s) async {
    final text = await editText(context, 'タイトル', s.title, maxLines: 1);
    if (text != null && text.trim().isNotEmpty) {
      s.title = text.trim();
      state.commit();
    }
  }

  Future<void> choosePersona(AppState state, ChatSession s) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          const ListTile(title: Text('このトークで使うトークプロフィール')),
          for (final p in state.personas)
            ListTile(
              leading: Icon(state.personaFor(s)?.id == p.id ? Icons.radio_button_checked : Icons.radio_button_off),
              title: Text(p.name.isEmpty ? '(名前なし)' : p.name),
              subtitle: Text(p.description, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(context, p.id),
            ),
          ListTile(
            leading: const Icon(Icons.manage_accounts),
            title: const Text('トークプロフィールを管理'),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(this.context, MaterialPageRoute(builder: (_) => const PersonasPage()));
            },
          ),
        ],
      ),
    );
    if (chosen != null) {
      s.personaId = chosen;
      state.commit();
    }
  }
}

Future<String?> editText(BuildContext context, String title, String initial, {String? help, int maxLines = 12}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (help != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(help)),
            TextField(
              controller: controller,
              autofocus: true,
              minLines: maxLines == 1 ? 1 : 4,
              maxLines: maxLines,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('キャンセル')),
        FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('保存')),
      ],
    ),
  );
  controller.dispose();
  return result;
}

enum MessageAction { copy, edit, editResend, rewind, branch, regenerate, continueText, previous, next, speak }

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.session,
    required this.message,
    required this.isLast,
    required this.generating,
    required this.onAction,
  });

  final ChatSession session;
  final Message message;
  final bool isLast;
  final bool generating;
  final ValueChanged<MessageAction> onAction;

  Future<void> _openMenu(BuildContext context) async {
    final action = await showMessageMenu(context, message);
    if (action != null) onAction(action);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.role == MessageRole.user;
    final character = isUser ? null : state.characterById(message.characterId);
    // イントロ (まだ自分が一度も話していない段階) は作り直しの対象にしない
    final hasUserMessage = session.messages.any((m) => m.role == MessageRole.user);
    final showControls = !isUser && isLast && !generating && hasUserMessage;
    final showTtsButton =
        !isUser && !generating && message.content.trim().isNotEmpty && state.settings.ttsBaseUrl.trim().isNotEmpty;
    final isThisTts = state.ttsMessageId == message.id;
    final isTtsLoading = isThisTts && state.ttsLoading;
    final isTtsPlaying = isThisTts && state.ttsPlaying;

    final p = soulPalette(context);
    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          soulColor(isUser ? p.primary : p.secondary).withValues(alpha: isUser ? 0.22 : 0.12),
          soulColor(p.card),
        ),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isUser ? 18 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 18),
        ),
      ),
      child: message.content.isEmpty && generating
          ? const TypingDots()
          : RoleplayText(
              isUser ? message.content : displayText(message.content, streaming: generating),
              style: TextStyle(fontSize: 15, height: 1.55, color: scheme.onSurface),
            ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            MiniPortrait(character: character, mood: Mood.of(expressionOf(message.content))),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (!isUser)
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 2),
                      child: Text(character?.name ?? '???', style: Theme.of(context).textTheme.labelMedium),
                    ),
                  GestureDetector(
                    onLongPress: generating ? null : () => _openMenu(context),
                    onSecondaryTap: generating ? null : () => _openMenu(context),
                    onHorizontalDragEnd: showControls
                        ? (d) {
                            final v = d.primaryVelocity ?? 0;
                            if (v < -200) onAction(MessageAction.next);
                            if (v > 200) onAction(MessageAction.previous);
                          }
                        : null,
                    child: bubble,
                  ),
                  if (showControls || showTtsButton)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showControls) ...[
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.chevron_left),
                            onPressed: message.selected > 0 ? () => onAction(MessageAction.previous) : null,
                          ),
                          Text(
                            '${message.selected + 1} / ${message.alternates.length}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: message.selected < message.alternates.length - 1 ? '次の候補' : '別の応答を生成',
                            icon: const Icon(Icons.chevron_right),
                            onPressed: () => onAction(MessageAction.next),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: '再生成',
                            icon: const Icon(Icons.refresh),
                            onPressed: () => onAction(MessageAction.regenerate),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: '続きを書く',
                            icon: const Icon(Icons.more_horiz),
                            onPressed: () => onAction(MessageAction.continueText),
                          ),
                        ],
                        if (showTtsButton)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: isThisTts ? '読み上げを停止' : '音声で読み上げる',
                            icon: isTtsLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : Icon(isTtsPlaying ? Icons.stop_circle_outlined : Icons.volume_up_outlined),
                            onPressed: () => onAction(MessageAction.speak),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<MessageAction?> showMessageMenu(BuildContext context, Message message, {bool canContinue = false}) {
  final state = AppScope.read(context);
  final canSpeak =
      message.role == MessageRole.character &&
      message.content.trim().isNotEmpty &&
      state.settings.ttsBaseUrl.trim().isNotEmpty;
  final isActiveTts = state.ttsMessageId == message.id;
  return showModalBottomSheet<MessageAction>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canSpeak)
              ListTile(
                leading: Icon(isActiveTts ? Icons.stop_circle_outlined : Icons.volume_up_outlined),
                title: Text(isActiveTts ? '読み上げを停止' : '音声で読み上げる'),
                onTap: () => Navigator.pop(context, MessageAction.speak),
              ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('コピー'),
              onTap: () => Navigator.pop(context, MessageAction.copy),
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('編集'),
              onTap: () => Navigator.pop(context, MessageAction.edit),
            ),
            if (message.role == MessageRole.user)
              ListTile(
                leading: const Icon(Icons.replay),
                title: const Text('編集して送り直す'),
                onTap: () => Navigator.pop(context, MessageAction.editResend),
              ),
            if (canContinue)
              ListTile(
                leading: const Icon(Icons.more_horiz),
                title: const Text('続きを書く'),
                onTap: () => Navigator.pop(context, MessageAction.continueText),
              ),
            ListTile(
              leading: const Icon(Icons.call_split),
              title: const Text('ここまでで分岐 (新しいトーク)'),
              onTap: () => Navigator.pop(context, MessageAction.branch),
            ),
            ListTile(
              leading: Icon(Icons.restore, color: Theme.of(context).colorScheme.error),
              title: const Text('ここから削除 (巻き戻し)'),
              onTap: () => Navigator.pop(context, MessageAction.rewind),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 発言の一覧 (新しいものが下)。
class ChatTimeline extends StatelessWidget {
  const ChatTimeline({super.key, required this.session, required this.onAction});

  final ChatSession session;
  final void Function(Message message, MessageAction action) onAction;

  @override
  Widget build(BuildContext context) {
    final generating = AppScope.of(context).isGenerating(session);
    final messages = session.messages;
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      itemCount: messages.length,
      itemBuilder: (context, i) {
        final index = messages.length - 1 - i;
        final m = messages[index];
        return MessageBubble(
          key: ValueKey(m.id),
          session: session,
          message: m,
          isLast: index == messages.length - 1,
          generating: generating && index == messages.length - 1,
          onAction: (action) => onAction(m, action),
        );
      },
    );
  }
}

/// 返答を待っているときの 3 つの点。
class TypingDots extends StatefulWidget {
  const TypingDots({super.key});

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: '入力中',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                child: CircleAvatar(
                  radius: 4,
                  backgroundColor: color.withValues(alpha: 0.3 + 0.7 * ((_controller.value * 3 - i) % 3 < 1 ? 1 : 0)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 接続先の一覧を下から出す。
Future<void> showConnectionSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  clipBehavior: Clip.antiAlias,
  builder: (context) => const FractionallySizedBox(heightFactor: 0.88, child: ConnectPage()),
);

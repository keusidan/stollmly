import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../models.dart';
import 'composer_keys.dart';
import 'widgets.dart';
import 'package:stollmly_base/stollmly_base.dart';

/// A chat session page.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.sessionId});

  final String sessionId;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final String sessionId;
  late AppState state;
  late ScrollController _scrollController;
  final _textController = TextEditingController();
  late FocusNode _focusNode;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    sessionId = widget.sessionId;
    _focusNode = FocusNode();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      state = AppScope.of(context);
      // Listen for session updates if needed
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Sends the current user message.
  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    setState(() => _isSending = true);
    try {
      await state.sendUserMessage(sessionId, text);
      _textController.clear();
    } finally {
      setState(() => _isSending = false);
    }
  }

  /// Requests regeneration of the last assistant message.
  Future<void> _regenerate() async {
    setState(() => _isSending = true);
    try {
      await state.regenerateLast(sessionId);
    } finally {
      setState(() => _isSending = false);
    }
  }

  /// Copies the last assistant message text to the clipboard.
  Future<void> _copyLast() async {
    final last = state.lastAssistantMessage(sessionId);
    if (last != null) {
      await Clipboard.setData(ClipboardData(text: last));
    }
  }

  Widget _buildMessageBubble(Message message) {
    final p = soulPalette(context);
    final strips = ExpressionTagParser().parse(message.content);
    final content = strips.strippedText;
    final tags = strips.tags;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
      child: Align(
        alignment: message.role == Role.user
            ? Alignment.centerRight
            : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: message.role == Role.user
                ? soulColor(p.primary)
                : soulColor(p.card),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: message.role == Role.user ? Radius.circular(16) : Radius.zero,
              bottomRight: message.role == User ? Radius.zero : Radius.circular(16),
            ),
            boxShadow: [
              BoxShadow(
                color: soulColor(p.primary).withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: SelectableText.rich(
            TextStyle(color: soulColor(p.text)),
            _buildRichText(content, tags),
          ),
        ),
      ),
    );
  }

  Widget _buildRichText(String text, List<ExpressionTag> tags) {
    final baseStyle = TextStyle(color: soulColor(soulPalette(context).text), height: 1.5);
    final spans = <InlineSpan>[];
    int last = 0;

    for (final tag in tags) {
      // Find tag positions in original text, but use strippedText ordering
      // For simplicity, we apply tag styling based on detected tags
    }

    // Default: just return the stripped text
    return TextSpan(
      text: text,
      style: baseStyle,
    );
  }

  TextSpan _buildRichText(String text, List<ExpressionTag> tags) {
    final baseStyle = TextStyle(color: soulPalette(context).text, height: 1.5, fontSize: 14);
    final spans = <TextSpan>[];
    int last = 0;

    // Use expression parser tag styles - simplified approach
    for (int i = 0; i < tags.length; i++) {
      final tag = tags[i];
      // Apply styling per tag type
      if (tag.tagName == 'emphasis' || tag.tagName == 'strong') {
        // handle emphasis
      } else if (tag.tagName == 'character') {
        // character name highlight
      } else if (tag.tagName == 'scene') {
        // scene description
      }
    }

    // Append the full stripped text as a single span for now
    spans.add(TextSpan(text: text, style: baseStyle));

    return TextSpan(children: spans);
  }

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    state = AppScope.of(context);

    return SoulBackdrop(
      child: Scaffold(
        appBar: AppBar(
          title: Text('Session $sessionId'),
          backgroundColor: Colors.transparent,
          foregroundColor: soulColor(p.text),
          elevation: 0,
        ),
        body: Column(
          children: [
            Expanded(
              child: Scrollbar(
                controller: _scrollController,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  child: state.sessions[sessionId] != null
                      ? _buildMessageList()
                      : const SoulEmptyState(
                          icon: Icons.chat_bubble_outline,
                          title: 'セッションが見つかりません',
                          message: '指定されたセッションIDが見つかりません。',
                        ),
                ),
              ),
            ),
            _buildComposer(),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    final session = state.sessions[sessionId];
    if (session == null || session.messages.isEmpty) {
      return const Center(child: Text('メッセージがありません'));
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: session.messages.length,
      itemBuilder: (ctx, idx) {
        final msg = session.messages[idx];
        return _buildMessageBubble(msg);
      },
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: soulColor(soulPalette(context).card),
        boxShadow: [
          BoxShadow(
            color: soulColor(soulPalette(context).primary).withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              focusNode: _focusNode,
              decoration: InputDecoration(
                hintText: 'メッセージを入力...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              maxLines: null,
              onSubmitted: (_) => _isSending ? null : _sendMessage(),
            ),
          ),
          const SizedBox(width: 12),
          Row(
            children: [
              FilledButton(
                onPressed: _isSending ? null : _sendMessage,
                child: _isSending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('送信'),
              ),
              if (!_isSending) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _regenerate,
                  child: const Text('再生成'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

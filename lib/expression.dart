import 'package:stollmly_base/stollmly_base.dart' show ExpressionTagParser;

/// 応答中の `[happy]` などの表情タグの扱い。
final _parser = ExpressionTagParser();

/// 生成の途中で末尾に残る書きかけのタグ (`[hap` など)。
final _partialTag = RegExp(r'\[[A-Za-z0-9_-]*$');

/// 画面・読み上げに出す本文。表情タグを取り除く。
String displayText(String content, {bool streaming = false}) {
  final text = streaming ? content.replaceFirst(_partialTag, '') : content;
  return _parser.extract(text).isEmpty ? text : _parser.strip(text);
}

/// 本文で最後に指定された表情。無ければ `neutral`。
String expressionOf(String content) => _parser.extract(content).lastOrNull ?? 'neutral';

/// 立ち絵が描き分ける表情。
enum Mood {
  neutral('ふつう'),
  happy('うれしい'),
  shy('てれ'),
  surprised('おどろき'),
  sad('かなしい'),
  angry('むっ'),
  thinking('考え中');

  const Mood(this.label);
  final String label;

  static Mood of(String expression) => switch (expression) {
    'happy' || 'smile' || 'laugh' || 'excited' || 'proud' || 'relieved' || 'smug' => Mood.happy,
    'shy' || 'blush' || 'embarrassed' => Mood.shy,
    'surprised' || 'scared' => Mood.surprised,
    'sad' || 'cry' || 'worried' => Mood.sad,
    'angry' || 'serious' => Mood.angry,
    'thinking' || 'confused' => Mood.thinking,
    _ => Mood.neutral,
  };
}

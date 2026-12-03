import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stollmly/card_v2.dart';
import 'package:stollmly/expression.dart';
import 'package:stollmly/models.dart';

void main() {
  test('キャラクターカード V2 を書き出して読み直しても内容が変わらない', () {
    final original = Character(
      name: 'ミオ',
      tagline: '幼なじみ',
      description: '紹介文',
      prompt: '性格: 世話焼き',
      intro: 'やっと来た！',
      exampleDialogue: '{{char}}: べつに',
      tags: ['学園'],
      lore: [
        LoreEntry(title: '砦', keywords: ['砦'], content: '北の砦', alwaysOn: true),
      ],
      avatar: '🌸',
      colorValue: 0xFFE91E63,
      tempo: StoryTempo.fast,
    );
    final card = jsonDecode(jsonEncode(toCharacterCard(original))) as Map<String, dynamic>;
    expect(card['spec'], 'chara_card_v2');
    final read = fromCharacterCard(card);
    Map<String, dynamic> content(Character c) =>
        c.toShareJson()..['lore'] = [for (final l in c.lore) l.toJson()..remove('id')];
    expect(content(read), content(original));
  });

  test('他のアプリのカードは性格と状況を設定にまとめる', () {
    final c = fromCharacterCard({
      'spec': 'chara_card_v2',
      'data': {
        'name': 'A',
        'description': 'd',
        'personality': 'p',
        'scenario': 's',
        'first_mes': 'hi',
        'mes_example': '<START>\n{{char}}: x',
      },
    });
    expect(c.prompt, 'd\n\n性格: p\n\n状況: s');
    expect(c.exampleDialogue, '{{char}}: x');
  });

  test('名前のないカードは読み込まない', () {
    expect(() => fromCharacterCard({'spec': 'chara_card_v2', 'data': <String, dynamic>{}}), throwsFormatException);
  });

  test('表情タグは表示から除き、最後の指定を使う', () {
    expect(displayText('[happy] やあ'), 'やあ');
    expect(displayText('やあ [sh', streaming: true), 'やあ ');
    expect(displayText('[メモ] そのまま'), '[メモ] そのまま');
    expect(expressionOf('[happy] a [sad] b'), 'sad');
    expect(expressionOf('なし'), 'neutral');
    expect(Mood.of('blush'), Mood.shy);
  });
}

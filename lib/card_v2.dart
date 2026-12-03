import 'models.dart';

/// キャラクターカード V2 (`chara_card_v2`) の JSON との変換。
/// アプリ固有の項目は `extensions.stollmly` に入れて、書き出して読み直しても失われないようにする。

bool isCharacterCard(Map<String, dynamic> json) =>
    json['spec'] == 'chara_card_v2' || (json['name'] is String && json.containsKey('first_mes'));

Map<String, dynamic> toCharacterCard(Character c) => {
  'spec': 'chara_card_v2',
  'spec_version': '2.0',
  'data': {
    'name': c.name,
    'description': c.prompt,
    'personality': '',
    'scenario': '',
    'first_mes': c.intro,
    'mes_example': c.exampleDialogue,
    'creator_notes': c.description,
    'system_prompt': '',
    'post_history_instructions': '',
    'alternate_greetings': <String>[],
    'tags': c.tags,
    'creator': '',
    'character_version': '',
    if (c.lore.isNotEmpty)
      'character_book': {
        'extensions': <String, dynamic>{},
        'entries': [
          for (final (i, e) in c.lore.indexed)
            {
              'keys': e.keywords,
              'content': e.content,
              'name': e.title,
              'comment': e.title,
              'constant': e.alwaysOn,
              'enabled': true,
              'insertion_order': i,
              'extensions': <String, dynamic>{},
            },
        ],
      },
    'extensions': {
      'stollmly': {
        'tagline': c.tagline,
        'avatar': c.avatar,
        'color': c.colorValue,
        'pov': c.pov.name,
        'tempo': c.tempo.name,
        'openness': c.openness.name,
        'replyLength': c.replyLength.name,
      },
    },
  },
};

/// V2 と V1 (項目が最上位にある旧形式) を読み込む。
Character fromCharacterCard(Map<String, dynamic> json) {
  final data = json['data'] is Map ? (json['data'] as Map).cast<String, dynamic>() : json;
  String text(String key) => data[key] is String ? data[key] as String : '';
  List<String> strings(Object? value) => value is List ? [for (final v in value) '$v'] : const [];

  final name = text('name').trim();
  if (name.isEmpty) throw const FormatException('キャラクターカードに名前がありません');

  final prompt = [
    text('description'),
    if (text('personality').trim().isNotEmpty) '性格: ${text('personality')}',
    if (text('scenario').trim().isNotEmpty) '状況: ${text('scenario')}',
  ].where((s) => s.trim().isNotEmpty).join('\n\n');

  final book = data['character_book'];
  final entries = book is Map && book['entries'] is List ? book['entries'] as List : const [];
  final ext = data['extensions'];
  final own = ext is Map && ext['stollmly'] is Map
      ? (ext['stollmly'] as Map).cast<String, dynamic>()
      : const <String, dynamic>{};

  return Character.fromJson({
    ...own,
    'name': name,
    'description': text('creator_notes'),
    'prompt': prompt,
    'intro': text('first_mes'),
    'exampleDialogue': text('mes_example').replaceAll(RegExp(r'<START>\s*', caseSensitive: false), '').trim(),
    'tags': strings(data['tags']),
    'lore': [
      for (final e in entries)
        if (e is Map && e['enabled'] != false)
          {
            'title': '${e['name'] ?? e['comment'] ?? ''}',
            'keywords': strings(e['keys']),
            'content': '${e['content'] ?? ''}',
            'alwaysOn': e['constant'] == true,
          },
    ],
  });
}

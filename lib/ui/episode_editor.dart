import 'package:flutter/material.dart';
import 'package:stollmly_base/stollmly_base.dart' show Episode;

import '../app_state.dart';
import 'widgets.dart';

/// エピソード作成・編集。[original] が null なら新規作成。
class EpisodeEditorPage extends StatefulWidget {
  const EpisodeEditorPage({super.key, this.original});

  final Episode? original;

  @override
  State<EpisodeEditorPage> createState() => _EpisodeEditorPageState();
}

class _EpisodeEditorPageState extends State<EpisodeEditorPage> {
  late final Episode _draft = widget.original == null ? Episode() : Episode.fromJson(widget.original!.toJson());
  late final _title = TextEditingController(text: _draft.title);
  late final _summary = TextEditingController(text: _draft.summary);
  late final _scenario = TextEditingController(text: _draft.scenario);
  late final _opening = TextEditingController(text: _draft.openingMessage);
  late String? _characterId = _draft.characterId;
  late bool _novel = _draft.tags.contains(AppState.novelTag);

  @override
  void dispose() {
    for (final c in [_title, _summary, _scenario, _opening]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final state = AppScope.read(context);
    final character = state.characterById(_characterId) ?? state.characters.firstOrNull;
    if (_title.text.trim().isEmpty || character == null) {
      showError(context, 'タイトルとキャラクターを指定してください');
      return;
    }
    _draft
      ..title = _title.text.trim()
      ..summary = _summary.text.trim()
      ..scenario = _scenario.text.trim()
      ..openingMessage = _opening.text.trim()
      ..characterId = character.id
      ..tags = [..._draft.tags.where((t) => t != AppState.novelTag), if (_novel) AppState.novelTag];
    state.upsertEpisode(_draft);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final selected = state.characterById(_characterId) ?? state.characters.firstOrNull;
    Widget field(TextEditingController controller, String label, {int lines = 1, String? hint}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines * 3,
        decoration: InputDecoration(labelText: label, hintText: hint, alignLabelWithHint: true),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.original == null ? 'エピソードを作る' : 'エピソードを編集'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(onPressed: _save, child: const Text('保存')),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              field(_title, 'タイトル *'),
              DropdownButtonFormField<String>(
                initialValue: selected?.id,
                decoration: const InputDecoration(labelText: 'キャラクター *'),
                items: [for (final c in state.characters) DropdownMenuItem(value: c.id, child: Text(c.name))],
                onChanged: (v) => _characterId = v,
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('ドラマ'), icon: Icon(Icons.theater_comedy_outlined)),
                  ButtonSegment(value: true, label: Text('ノベル'), icon: Icon(Icons.menu_book_outlined)),
                ],
                selected: {_novel},
                onSelectionChanged: (v) => setState(() => _novel = v.first),
              ),
              const SizedBox(height: 12),
              field(_summary, 'あらすじ (一覧に表示)', lines: 2),
              field(_scenario, '状況設定 (AI に毎回渡す)', lines: 3, hint: '例: 文化祭の前日。教室には二人きり。'),
              field(_opening, '冒頭の場面 (最初の発言。空ならキャラのイントロ)', lines: 4),
            ],
          ),
        ),
      ),
    );
  }
}

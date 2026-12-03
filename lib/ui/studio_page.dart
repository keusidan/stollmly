import 'package:flutter/material.dart';
import 'package:stollmly_base/stollmly_base.dart' show Episode;

import '../models.dart';
import 'character_editor.dart';
import 'characters_page.dart';
import 'chat_page.dart';
import 'episode_editor.dart';
import 'output_format_page.dart';
import 'portrait.dart';
import '../expression.dart';
import 'widgets.dart';

/// スタジオ: キャラクター・エピソード・ロアブック・出力形式を作る。
class StudioPage extends StatelessWidget {
  const StudioPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('スタジオ'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            tabs: [
              Tab(text: 'キャラクター'),
              Tab(text: 'エピソード'),
              Tab(text: 'ロアブック'),
              Tab(text: '出力形式'),
            ],
          ),
        ),
        body: const TabBarView(children: [CharactersView(), _EpisodesTab(), _LoreTab(), OutputFormatView()]),
      ),
    );
  }
}

class _EpisodesTab extends StatelessWidget {
  const _EpisodesTab();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    void edit([Episode? e]) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => EpisodeEditorPage(original: e)));
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'episode',
        onPressed: state.characters.isEmpty ? null : edit,
        icon: const Icon(Icons.add),
        label: const Text('エピソードを作る'),
      ),
      body: state.episodes.isEmpty
          ? const SoulEmptyState(
              icon: Icons.auto_stories_outlined,
              title: 'エピソードはまだありません',
              message: '冒頭の場面と状況を決めておくと、ホームから何度でも始められます。',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              itemCount: state.episodes.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final e = state.episodes[i];
                final c = state.characterById(e.characterId);
                return Card(
                  child: ListTile(
                    leading: MiniPortrait(character: c, mood: Mood.neutral),
                    title: Text(e.title.isEmpty ? '(無題)' : e.title),
                    subtitle: Text(
                      [c?.name ?? 'キャラクターが削除されています', if (e.summary.isNotEmpty) e.summary].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => edit(e),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'はじめる',
                          icon: const Icon(Icons.play_arrow_rounded),
                          onPressed: c == null
                              ? null
                              : () {
                                  final s = state.startEpisode(e)!;
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(sessionId: s.id)));
                                },
                        ),
                        IconButton(
                          tooltip: '削除',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirm(context, '削除', '「${e.title}」を削除しますか？ トークは残ります。', ok: '削除')) {
                              state.deleteEpisode(e);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// ロアブロックはキャラクターごとに持つので、持ち主別に並べて編集画面を開く。
class _LoreTab extends StatelessWidget {
  const _LoreTab();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (state.characters.isEmpty) {
      return const SoulEmptyState(icon: Icons.menu_book_outlined, title: 'キャラクターがいません');
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Padding(padding: EdgeInsets.all(4), child: Text('キーワードが会話に出てきたときだけ AI に渡る設定です。キャラクターごとに登録します。')),
        for (final Character c in state.characters)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Card(
              child: ListTile(
                leading: MiniPortrait(character: c, mood: Mood.neutral),
                title: Text(c.name),
                subtitle: Text(
                  c.lore.isEmpty
                      ? 'ロアブロックなし'
                      : '${c.lore.length} 件: ${c.lore.map((l) => l.title.isEmpty ? '(無題)' : l.title).join('、')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => CharacterEditorPage(original: c))),
              ),
            ),
          ),
      ],
    );
  }
}

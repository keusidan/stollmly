import 'package:flutter/material.dart';
import 'package:stollmly_base/stollmly_base.dart' show Episode;

import '../app_state.dart';
import '../expression.dart';
import '../models.dart';
import 'chat_common.dart';
import 'chat_page.dart';
import 'portrait.dart';
import 'talks_page.dart';
import 'update_page.dart';
import 'widgets.dart';

enum _Filter { all, drama, novel }

/// ホーム: 続きから遊ぶ、物語を選ぶ。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

/// ホームに並べる 1 枚。[episode] が無ければキャラクターのイントロから始める。
class _Featured {
  const _Featured(this.character, [this.episode]);
  final Character character;
  final Episode? episode;

  bool get novel => episode?.tags.contains(AppState.novelTag) ?? false;
}

class _HomePageState extends State<HomePage> {
  _Filter _filter = _Filter.all;

  List<_Featured> _featured(AppState state) {
    final all = [
      for (final e in state.episodes)
        if (state.characterById(e.characterId) case final c?) _Featured(c, e),
      for (final c in state.characters) _Featured(c),
    ];
    return [
      for (final f in all)
        if (_filter == _Filter.all || (f.novel == (_filter == _Filter.novel))) f,
    ];
  }

  void _open(String sessionId) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(sessionId: sessionId)));

  void _play(AppState state, _Featured f) {
    final episode = f.episode;
    final session = episode == null ? state.newSession([f.character]) : state.startEpisode(episode);
    if (session != null) _open(session.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final latest = state.sessionsByRecent.firstOrNull;
    final featured = _featured(state);
    final theme = Theme.of(context);

    Widget heading(String text, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          ?trailing,
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'stollmly',
          style: TextStyle(fontWeight: FontWeight.w700, color: theme.colorScheme.primary),
        ),
        actions: [ConnectionChip(onTap: () => showConnectionSheet(context))],
      ),
      body: SoulBackdrop(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const _UpdateBanner(),
                if (latest != null) _ContinueBanner(session: latest, onTap: () => _open(latest.id)),
                heading(
                  'ピックアップ',
                  trailing: TextButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TalksPage())),
                    icon: const Icon(Icons.history, size: 18),
                    label: const Text('トーク一覧'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final (filter, label) in const [
                        (_Filter.all, 'すべて'),
                        (_Filter.drama, 'ドラマ'),
                        (_Filter.novel, 'ノベル'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _filter == filter,
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (featured.isEmpty)
                  const SoulEmptyState(
                    icon: Icons.auto_stories_outlined,
                    title: 'まだ物語がありません',
                    message: 'スタジオでキャラクターやエピソードを作れます。',
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 680;
                      if (!wide) {
                        return SizedBox(
                          height: 320,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: featured.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 12),
                            itemBuilder: (context, i) => SizedBox(
                              width: 232,
                              child: _EpisodeCard(featured: featured[i], onTap: () => _play(state, featured[i])),
                            ),
                          ),
                        );
                      }
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 270,
                          mainAxisExtent: 320,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                        itemCount: featured.length,
                        itemBuilder: (context, i) =>
                            _EpisodeCard(featured: featured[i], onTap: () => _play(state, featured[i])),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final release = state.availableUpdate;
    final (icon, text) = switch (state.updatePhase) {
      UpdatePhase.available => (Icons.system_update, '新しいバージョンがあります (${release?.tag})'),
      UpdatePhase.downloading => (Icons.downloading, '更新をダウンロード中… ${(state.updateProgress * 100).round()}%'),
      UpdatePhase.ready => (Icons.install_desktop, '更新の準備ができました'),
      UpdatePhase.failed when release != null => (Icons.error_outline, '更新に失敗しました'),
      _ => (null, ''),
    };
    if (icon == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Card(
        child: ListTile(
          leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
          title: Text(text),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdatePage())),
        ),
      ),
    );
  }
}

class _ContinueBanner extends StatelessWidget {
  const _ContinueBanner({required this.session, required this.onTap});

  final ChatSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = soulPalette(context);
    final last = session.messages.lastOrNull;
    final speakerId = session.messages.reversed.map((m) => m.characterId).nonNulls.firstOrNull;
    final character = state.characterById(speakerId ?? session.characterIds.firstOrNull);
    final preview = displayText(last?.content ?? '').replaceAll('*', '').replaceAll('\n', ' ').trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(p.radiusLg),
          child: Ink(
            height: 156,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(p.radiusLg),
              gradient: LinearGradient(
                colors: [
                  Color.alphaBlend(soulColor(p.primary).withValues(alpha: 0.34), soulColor(p.card)),
                  Color.alphaBlend(soulColor(p.secondary).withValues(alpha: 0.30), soulColor(p.card)),
                ],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SoulBadge(label: '続きからプレイ', icon: Icons.play_arrow_rounded),
                        const SizedBox(height: 8),
                        Text(
                          session.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (preview.isNotEmpty) Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 8),
                  child: Portrait(character: character, mood: Mood.of(expressionOf(last?.content ?? ''))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EpisodeCard extends StatelessWidget {
  const _EpisodeCard({required this.featured, required this.onTap});

  final _Featured featured;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = featured.character;
    final e = featured.episode;
    final title = (e?.title.trim().isNotEmpty ?? false) ? e!.title : c.name;
    final summary = e?.summary.trim().isNotEmpty ?? false
        ? e!.summary
        : (c.tagline.trim().isNotEmpty ? c.tagline : c.description);
    final color = Color(c.colorValue);
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [color.withValues(alpha: 0.30), color.withValues(alpha: 0.08)],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      top: 12,
                      child: Portrait(character: c, mood: Mood.happy),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: SoulBadge(
                        label: e == null ? 'キャラクター' : (featured.novel ? 'ノベル' : 'ドラマ'),
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    height: 34,
                    child: Text(
                      summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

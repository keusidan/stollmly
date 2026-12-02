import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import 'character_editor.dart';
import 'chat_page.dart';
import 'widgets.dart';

/// Home screen: the landing surface for "home + play".
///
/// Shows a greeting, recent conversations to continue, and a character
/// roster for starting a new play session.
class HomePage extends StatelessWidget {
  const HomePage({super.key, this.onOpenCharacters});

  /// Optional callback to switch the shell tab to Characters.
  final VoidCallback? onOpenCharacters;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final characters = state.characters;
    final recentSessions = _recentSessions(state);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 140,
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            surfaceTintColor: Colors.transparent,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 16),
              title: Text(
                'Stollmly',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                  letterSpacing: -0.5,
                ),
              ),
              background: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      scheme.primaryContainer.withValues(alpha: 0.55),
                      scheme.secondaryContainer.withValues(alpha: 0.35),
                      Theme.of(context).scaffoldBackgroundColor,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(
                '物語をはじめましょう',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ),
          if (recentSessions.isNotEmpty) ...[
            _SectionHeader(
              title: 'つづきから',
              trailing: recentSessions.length > 3
                  ? Text(
                      '${recentSessions.length}件',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    )
                  : null,
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 132,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: recentSessions.length.clamp(0, 10),
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, i) {
                    final session = recentSessions[i];
                    final char = session.characterIds.isEmpty
                        ? null
                        : state.characterById(session.characterIds.first);
                    return _RecentSessionCard(
                      session: session,
                      character: char,
                      onTap: char == null
                          ? null
                          : () => _openSession(context, session.id),
                    );
                  },
                ),
              ),
            ),
          ],
          _SectionHeader(
            title: 'キャラクター',
            trailing: TextButton.icon(
              onPressed: () {
                if (onOpenCharacters != null) {
                  onOpenCharacters!();
                } else {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: const Text('キャラクター')),
                        body: const _AllCharactersBody(),
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: const Text('すべて見る'),
            ),
          ),
          if (characters.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _EmptyHomeState(
                  onCreate: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const CharacterEditorPage()),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.82,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final c = characters[i];
                    return _CharacterCard(
                      character: c,
                      onTap: () => _startPlay(context, c),
                    );
                  },
                  childCount: characters.length,
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  static List<ChatSession> _recentSessions(AppState state) {
    final sessions = state.sessions.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return sessions;
  }

  static void _startPlay(BuildContext context, Character character) {
    final state = AppScope.of(context);
    final existing = state.sessions
        .where((s) => s.characterIds.length == 1 && s.characterIds.first == character.id)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final session = existing.isNotEmpty ? existing.first : state.newSession([character]);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatPage(sessionId: session.id),
      ),
    );
  }

  static void _openSession(BuildContext context, String sessionId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatPage(sessionId: sessionId),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _RecentSessionCard extends StatelessWidget {
  const _RecentSessionCard({
    required this.session,
    required this.character,
    required this.onTap,
  });

  final ChatSession session;
  final Character? character;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = character?.name ?? '不明なキャラクター';
    final last = session.messages.lastOrNull?.content;
    final preview = (last == null || last.trim().isEmpty)
        ? (session.title.isEmpty ? '新しい会話' : session.title)
        : last.replaceAll('\n', ' ').trim();

    return SizedBox(
      width: 240,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Avatar(name: title, colorValue: character?.colorValue ?? 0xFF7C4DFF, radius: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            _timeLabel(session.updatedAt.millisecondsSinceEpoch),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.play_circle_outline_rounded, color: scheme.primary),
                  ],
                ),
                const Spacer(),
                Text(
                  preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _timeLabel(int epochMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'たった今';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分前';
    if (diff.inHours < 24) return '${diff.inHours}時間前';
    if (diff.inDays < 7) return '${diff.inDays}日前';
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$m/$d';
  }
}

class _CharacterCard extends StatelessWidget {
  const _CharacterCard({required this.character, required this.onTap});

  final Character character;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final charColor = Color(character.colorValue);
    final summary = character.tagline.trim().isNotEmpty
        ? character.tagline.trim()
        : character.intro.replaceAll('\n', ' ').trim();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      charColor.withValues(alpha: 0.28),
                      scheme.secondaryContainer.withValues(alpha: 0.25),
                    ],
                  ),
                ),
                child: Center(
                  child: _Avatar(name: character.name, colorValue: character.colorValue, radius: 34),
                ),
              ),
            ),
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      character.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        summary,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded, size: 14, color: scheme.primary),
                        const SizedBox(width: 4),
                        Text(
                          'はじめる',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHomeState extends StatelessWidget {
  const _EmptyHomeState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, size: 40, color: scheme.primary),
            const SizedBox(height: 12),
            Text(
              'キャラクターがいません',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '最初のキャラクターを作って、会話を始めましょう。',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('キャラクターを作成'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.colorValue, required this.radius});

  final String name;
  final int colorValue;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = Color(colorValue);
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first;
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.2),
      foregroundColor: color,
      child: Text(
        initial,
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: radius * 0.8),
      ),
    );
  }
}

/// Simple body used when "すべて見る" is pushed as its own route.
class _AllCharactersBody extends StatelessWidget {
  const _AllCharactersBody();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final characters = state.characters;
    if (characters.isEmpty) {
      return const Center(child: Text('キャラクターがいません'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.82,
      ),
      itemCount: characters.length,
      itemBuilder: (context, i) {
        final c = characters[i];
        return _CharacterCard(
          character: c,
          onTap: () => HomePage._startPlay(context, c),
        );
      },
    );
  }
}


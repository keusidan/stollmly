import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import 'character_editor.dart';
import 'widgets.dart';

/// Characters browsing page.
class CharactersPage extends StatelessWidget {
  const CharactersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final state = AppScope.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('キャラクター', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.85,
                  ),
                  itemCount: state.characters.length,
                  itemBuilder: (context, idx) {
                    final character = state.characters[idx];
                    return _CharacterCard(character: character);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final c = Character(
            id: newId(),
            name: '',
            avatarColor: soulColor(p.primary).value,
            lorebook: '',
            systemPrompt: '',
          );
          state.upsertCharacter(c);
          final saved = await Navigator.push<Character>(
            context,
            MaterialPageRoute(builder: (_) => CharacterEditor(character: c)),
          );
          if (!context.mounted) return;
          if (saved != null) {
            state.upsertCharacter(saved);
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _CharacterCard extends StatelessWidget {
  const _CharacterCard({required this.character});
  final Character character;

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final state = AppScope.of(context);

    return GestureDetector(
      onTap: () async {
        final saved = await Navigator.push<Character>(
          context,
          MaterialPageRoute(builder: (_) => CharacterEditor(character: character)),
        );
        if (!context.mounted) return;
        if (saved != null) {
          state.upsertCharacter(saved);
        }
      },
      child: GlassPanel(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                soulColor(p.surface).withValues(alpha: 0.95),
                soulColor(p.surfaceContainer).withValues(alpha: 0.9),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CharacterAvatar(character: character, size: 44),
                  const Spacer(),
                  PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'delete') {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'キャラクターを削除',
                          message: '${character.displayName}を削除しますか？',
                        );
                        if (ok == true && context.mounted) {
                          state.deleteCharacter(character.id);
                        }
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'delete', child: Text('削除')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                character.displayName,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  character.tagline.isNotEmpty ? character.tagline : (character.systemPrompt.isNotEmpty ? character.systemPrompt : '説明なし'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: soulColor(p.text).withValues(alpha: 0.7),
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


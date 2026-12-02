import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import 'widgets.dart';
import 'package:stollmly_base/stollmly_base.dart';
import 'chat_page.dart';

/// Characters browsing page.
class CharactersPage extends StatelessWidget {
  const CharactersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = soulPalette(context);
    final state = AppScope.of(context);

    return SoulBackdrop(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Characters'),
          backgroundColor: Colors.transparent,
          foregroundColor: soulColor(p.text),
          elevation: 0,
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: state.personas.length,
            itemBuilder: (ctx, idx) {
              final character = state.personas.values.elementAt(idx);
              return _CharacterCard(character: character);
            },
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            // Add a new character and open it
            final c = Character(
              id: newId(),
              name: '',
              avatarColor: soulColor(p.primary).value,
              lorebook: '',
              systemPrompt: '',
            );
            state.upsertPersona(c);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatPage(sessionId: 'new'),
              ),
            );
          },
          child: const Icon(Icons.add),
        ),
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

    return GlassPanel(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: soulColor(p.card),
          borderRadius: BorderRadius.circular(p.radiusMd),
          border: Border.all(color: soulColor(p.primary).withValues(alpha: 0.15)),
        ),
        child: InkWell(
          onTap: () {
            // Start or continue chat with this character
            // For now, navigate to a chat session page
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatPage(sessionId: 'session-${character.id}'),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      character.name.isNotEmpty ? character.name : '無名',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: soulColor(p.text),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              CharacterAvatar(character: character, radius: 32),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      character.name.isNotEmpty ? character.name : '無名',
                      style: TextStyle(
                        fontSize: 12,
                        color: soulColor(p.text).withValues(alpha: 0.7),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final confirmed = await confirm(
                            context,
                            message: 'このキャラクターを削除してもよろしいですか？',
                          );
                          if (confirmed) {
                            state.deleteCharacter(character);
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

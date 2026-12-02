import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import 'widgets.dart';
import 'package:stollmly_base/stollmly_base.dart' as stollmly_base;
import 'character_editor.dart';

/// Characters management page.
class PersonasPage extends StatelessWidget {
  const PersonasPage({super.key});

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
        body: state.personas.isEmpty
            ? SoulEmptyState(
                icon: Icons.person_outline,
                title: 'キャラクターがいません',
                message: '新しいキャラクターを追加して会話を開始できます。',
              )
            : GridView.builder(
                padding: const EdgeInsets.all(16),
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
        floatingActionButton: FloatingActionButton(
          onPressed: () => state.upsertPersona(Character(
            id: newId(),
            name: '',
            avatarColor: soulColor(p.primary).value,
            lorebook: '',
            systemPrompt: '',
          )),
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

    return GlassPanel(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: soulColor(p.card),
          borderRadius: BorderRadius.circular(p.radiusMd),
          border: Border.all(color: soulColor(p.primary).withValues(alpha: 0.15)),
        ),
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
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'edit') {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CharacterEditor(
                            character: character,
                            onSaved: () => Navigator.pop(context),
                          ),
                        ),
                      );
                      if (result == true) {
                        // Re-fetch
                        if (mounted) setState(() {});
                      }
                    } else if (value == 'delete') {
                      final confirmed = await confirm(
                        context,
                        message: 'このキャラクターを削除してもよろしいですか？',
                      );
                      if (confirmed) {
                        state.deleteCharacter(character);
                        if (mounted) setState(() {});
                      }
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [Icon(Icons.edit), Text(' 編集')],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [Icon(Icons.delete), Text(' 削除')],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Spacer(),
            Row(
              children: [
                CharacterAvatar(character: character, radius: 28),
                const SizedBox(width: 12),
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}

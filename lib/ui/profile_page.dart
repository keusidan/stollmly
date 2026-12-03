import 'package:flutter/material.dart';

import '../app_state.dart';
import '../net/tts_client.dart';
import '../update/updater.dart';
import 'chat_common.dart';
import 'personas_page.dart';
import 'update_page.dart';
import 'widgets.dart';

/// プロフィール: 自分の設定と、アプリの設定。
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final settings = state.settings;
    final persona = state.personaById(settings.defaultPersonaId);

    Widget header(String text) => _header(context, text);

    return Scaffold(
      appBar: AppBar(title: const Text('プロフィール')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(child: Text((persona?.name.characters.firstOrNull) ?? '?')),
                    title: Text(persona?.name ?? '未設定'),
                    subtitle: Text(
                      (persona?.description.trim().isNotEmpty ?? false)
                          ? persona!.description
                          : '主人公 (あなた) の設定を切り替え・編集',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonasPage())),
                  ),
                ),
              ),
              header('LLM'),
              ListTile(
                leading: const Icon(Icons.lan),
                title: const Text('接続先ホスト'),
                subtitle: Text(switch (state.connection) {
                  ConnectionStatus.connected =>
                    '${state.activeHost?.name} (${state.activeHost?.address}) · ${settings.model ?? 'モデル未選択'}',
                  ConnectionStatus.connecting => '接続中…',
                  _ => '未接続 — タップしてホストを選ぶ',
                }),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showConnectionSheet(context),
              ),
              ListTile(
                leading: const Icon(Icons.thermostat),
                title: Text('創造性 (temperature): ${settings.temperature.toStringAsFixed(2)}'),
                subtitle: Slider(
                  value: settings.temperature,
                  min: 0,
                  max: 1.5,
                  divisions: 30,
                  onChanged: (v) {
                    settings.temperature = v;
                    state.commit();
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.memory),
                title: Text('直近の会話を渡す上限: 約 ${settings.contextChars} 文字'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Slider(
                      value: settings.contextChars.toDouble(),
                      min: 2000,
                      max: 64000,
                      divisions: 31,
                      onChanged: (v) {
                        settings.contextChars = v.round();
                        state.commit();
                      },
                    ),
                    const Text(
                      '直近の会話をそのまま AI に渡す量の上限です。古い内容は長期記憶が受け持ちます。'
                      'モデルのコンテキスト長を超えると失敗するので、大きくしすぎないでください。',
                    ),
                  ],
                ),
              ),
              header('音声合成 (TTS)'),
              ListTile(
                leading: const Icon(Icons.record_voice_over_outlined),
                title: const Text('TTS サーバー URL'),
                subtitle: Text(settings.ttsBaseUrl.trim().isEmpty ? '未設定 (Colab などの URL を入力)' : settings.ttsBaseUrl),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () async {
                  final value = await _askString(
                    context,
                    title: 'TTS サーバー URL',
                    initial: settings.ttsBaseUrl,
                    hint: 'https://xxxx.trycloudflare.com',
                    helper: 'speech.cpp serve や OpenAI 互換 Audio API のベース URL を入力します。空にすると無効になります。',
                  );
                  if (value != null) {
                    settings.ttsBaseUrl = value.trim();
                    state.commit();
                  }
                },
              ),
              ListTile(
                leading: const SizedBox(width: 24),
                title: const Text('ボイス'),
                subtitle: Text(settings.ttsVoice.trim().isEmpty ? 'none' : settings.ttsVoice),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () async {
                  final value = await _askString(
                    context,
                    title: 'ボイス',
                    initial: settings.ttsVoice,
                    hint: 'none',
                    helper: 'Drama 3 の既定は none です。--add-voice で登録した名前も指定できます。',
                  );
                  if (value != null) {
                    final trimmed = value.trim();
                    settings.ttsVoice = trimmed.isEmpty ? 'none' : trimmed;
                    state.commit();
                  }
                },
              ),
              ListTile(
                leading: const SizedBox(width: 24),
                title: const Text('API キー (任意)'),
                subtitle: Text(settings.ttsApiKey.trim().isEmpty ? '未設定' : '設定済み'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () async {
                  final value = await _askString(
                    context,
                    title: 'API キー (任意)',
                    initial: settings.ttsApiKey,
                    helper: 'Bearer 認証が必要なサーバーのみ入力してください。',
                    obscure: true,
                  );
                  if (value != null) {
                    settings.ttsApiKey = value.trim();
                    state.commit();
                  }
                },
              ),
              SwitchListTile(
                secondary: const SizedBox(width: 24),
                title: const Text('台詞のみ読み上げる'),
                subtitle: const Text('*描写* を除いて台詞だけ読み上げます'),
                value: settings.ttsSpeakDialogueOnly,
                onChanged: (v) {
                  settings.ttsSpeakDialogueOnly = v;
                  state.commit();
                },
              ),
              ListTile(
                leading: const Icon(Icons.network_check),
                title: const Text('接続テスト'),
                subtitle: const Text('設定した TTS サーバーの /health を確認します'),
                onTap: () async {
                  try {
                    final res = await TtsClient(settings.ttsBaseUrl, apiKey: settings.ttsApiKey).checkHealth();
                    if (!context.mounted) return;
                    final modelsText = res.models.isEmpty ? 'OK' : 'OK (モデル: ${res.models.join(', ')})';
                    showInfo(context, 'TTS サーバーに接続できました: $modelsText');
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                },
              ),
              header('長期記憶'),
              ListTile(
                leading: const Icon(Icons.psychology_outlined),
                title: const Text('長期記憶の設定'),
                subtitle: Text(settings.memoryEnabled ? '使う (${settings.memoryInterval} 往復ごとに整理)' : '使わない'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showMemorySheet(context),
              ),
              header('表示'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'system', label: Text('自動'), icon: Icon(Icons.brightness_auto)),
                    ButtonSegment(value: 'light', label: Text('ライト'), icon: Icon(Icons.light_mode)),
                    ButtonSegment(value: 'dark', label: Text('ダーク'), icon: Icon(Icons.dark_mode)),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (s) {
                    settings.themeMode = s.first;
                    state.commit();
                  },
                ),
              ),
              header('アップデート'),
              ListTile(
                leading: const Icon(Icons.system_update),
                title: const Text('アプリの更新'),
                subtitle: Text('現在のバージョン: $appVersion'),
                trailing: state.availableUpdate != null
                    ? Badge(label: const Text('NEW'), child: const Icon(Icons.chevron_right))
                    : const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdatePage())),
              ),
              header('このアプリについて'),
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: const Text('データの保存場所'),
                subtitle: SelectableText(state.dataPath),
              ),
              const ListTile(
                leading: Icon(Icons.shield_outlined),
                title: Text('プライバシー'),
                subtitle: Text(
                  '会話データはこの端末と、あなたの LAN 上の LLM ホストにしか送られません。'
                  'アップデートの確認とダウンロードのときだけ GitHub に接続します。',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('オープンソースライセンス'),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Stollmly',
                  applicationVersion: appVersion,
                  applicationLegalese: '© 2026 keusidan — MIT License\n個人による非営利の実験的プロジェクトです。',
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _header(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
  child: Text(
    text,
    style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary),
  ),
);

Future<void> _showMemorySheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => const FractionallySizedBox(heightFactor: 0.85, child: _MemorySettings()),
);

class _MemorySettings extends StatelessWidget {
  const _MemorySettings();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final settings = state.settings;
    Widget header(String text) => _header(context, text);
    return ListView(
      children: [
        header('長期記憶'),
        SwitchListTile(
          secondary: const Icon(Icons.psychology_outlined),
          title: const Text('長期記憶を使う'),
          subtitle: const Text('重要メモ・あらすじ・過去の発言の検索で、長いトークでも大事なことを忘れないようにします'),
          value: settings.memoryEnabled,
          onChanged: (v) {
            settings.memoryEnabled = v;
            state.commit();
          },
        ),
        if (settings.memoryEnabled) ...[
          _IntSlider(
            label: (v) => '整理する間隔: $v 往復ごと',
            value: settings.memoryInterval,
            min: 5,
            max: 50,
            step: 5,
            onChanged: (v) {
              settings.memoryInterval = v;
              state.commit();
            },
          ),
          _IntSlider(
            label: (v) => '重要メモの上限: 約 $v 字',
            value: settings.memoryFactsMaxChars,
            min: 1000,
            max: 6000,
            step: 500,
            onChanged: (v) {
              settings.memoryFactsMaxChars = v;
              state.commit();
            },
          ),
          _IntSlider(
            label: (v) => 'あらすじの長さ: 約 $v 字',
            value: settings.memorySynopsisChars,
            min: 500,
            max: 3000,
            step: 250,
            onChanged: (v) {
              settings.memorySynopsisChars = v;
              state.commit();
            },
          ),
          _IntSlider(
            label: (v) => 'そのまま渡す直近の会話: $v 往復',
            value: settings.recentTurns,
            min: 2,
            max: 20,
            step: 1,
            onChanged: (v) {
              settings.recentTurns = v;
              state.commit();
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.manage_search),
            title: const Text('過去の発言を検索して差し込む'),
            subtitle: Text('ホストの embedding モデル (${settings.embedModel}) を使います。無ければ自動で無効になります'),
            value: settings.retrievalEnabled,
            onChanged: (v) {
              settings.retrievalEnabled = v;
              state.memory.resetRetrieval();
              state.commit();
            },
          ),
          if (settings.retrievalEnabled)
            ListTile(
              leading: const Icon(Icons.hub_outlined),
              title: const Text('embedding モデル'),
              subtitle: Text(settings.embedModel),
              onTap: () async {
                final controller = TextEditingController(text: settings.embedModel);
                final value = await showDialog<String>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('embedding モデル'),
                    content: TextField(
                      controller: controller,
                      decoration: const InputDecoration(helperText: 'ホストで pull 済みのモデル名 (例: bge-m3)'),
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('キャンセル')),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, controller.text.trim()),
                        child: const Text('保存'),
                      ),
                    ],
                  ),
                );
                controller.dispose();
                if (value != null && value.isNotEmpty) {
                  settings.embedModel = value;
                  state.memory.resetRetrieval();
                  state.commit();
                }
              },
            ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

class _IntSlider extends StatelessWidget {
  const _IntSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  final String Function(int value) label;
  final int value;
  final int min;
  final int max;
  final int step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(min, max);
    return ListTile(
      // アイコン付きのほかの項目と左端を揃える
      leading: const SizedBox(width: 24),
      title: Text(label(v)),
      subtitle: Slider(
        value: v.toDouble(),
        min: min.toDouble(),
        max: max.toDouble(),
        divisions: (max - min) ~/ step,
        onChanged: (d) => onChanged((d / step).round() * step),
      ),
    );
  }
}

Future<String?> _askString(
  BuildContext context, {
  required String title,
  required String initial,
  String? hint,
  String? helper,
  bool obscure = false,
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        obscureText: obscure,
        decoration: InputDecoration(hintText: hint, helperText: helper, helperMaxLines: 3),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('キャンセル')),
        FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('保存')),
      ],
    ),
  );
  controller.dispose();
  return result;
}

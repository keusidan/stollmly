import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../update/updater.dart';
import 'widgets.dart';

/// アプリ内の更新: 確認、ダウンロード、検証、インストール。
class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      // ダウンロード済みや失敗の表示は消さない
      if (state.updatePhase == UpdatePhase.idle || state.updatePhase == UpdatePhase.upToDate) _check(state);
    });
  }

  Future<void> _check(AppState state) async {
    try {
      await state.checkForUpdate();
    } catch (_) {
      // 理由は state.updateError に入り、画面に出る
    }
  }

  Future<void> _install(AppState state) async {
    final outcome = await state.installUpdate();
    if (!mounted) return;
    if (outcome == InstallOutcome.needsPermission) {
      showInfo(context, '「この提供元のアプリを許可」をオンにしてから、もう一度「インストール」を押してください。');
    }
  }

  Future<void> _downloadAndInstall(AppState state) async {
    await state.downloadUpdate();
    if (state.updatePhase == UpdatePhase.ready) await _install(state);
  }

  Future<void> _editToken(AppState state) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('GitHub トークン'),
        content: SizedBox(
          width: 480,
          child: TextField(
            controller: controller,
            autofocus: true,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              helperText: '非公開リポジトリのリリースを読むためのトークン (Contents: read のみ)。この端末の安全な保存領域に保存します。',
              helperMaxLines: 4,
            ),
          ),
        ),
        actions: [
          if (state.hasGithubToken) TextButton(onPressed: () => Navigator.pop(context, ''), child: const Text('削除')),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('キャンセル')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('保存')),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    try {
      await state.setGithubToken(value);
      await _check(state);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final settings = state.settings;
    final release = state.availableUpdate;
    final phase = state.updatePhase;
    final theme = Theme.of(context);
    final busy = phase == UpdatePhase.checking || phase == UpdatePhase.downloading || phase == UpdatePhase.installing;

    return Scaffold(
      appBar: AppBar(title: const Text('アップデート')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                title: const Text('現在のバージョン'),
                subtitle: const Text(appVersion),
                trailing: TextButton.icon(
                  onPressed: busy ? null : () => _check(state),
                  icon: const Icon(Icons.refresh),
                  label: const Text('確認'),
                ),
              ),
              const Divider(),
              if (phase == UpdatePhase.checking || phase == UpdatePhase.installing)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (phase == UpdatePhase.upToDate)
                const ListTile(
                  leading: Icon(Icons.check_circle, color: Colors.green),
                  title: Text('最新版です'),
                ),
              if (state.updateError != null)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.error_outline, color: theme.colorScheme.error),
                    title: Text(state.updateError!),
                  ),
                ),
              if (release != null) ...[
                const SizedBox(height: 8),
                Text('新しいバージョン', style: theme.textTheme.labelLarge),
                Text(release.tag, style: theme.textTheme.headlineSmall),
                if (release.publishedAt != null) Text('公開: ${release.publishedAt!.toLocal()}'),
                const SizedBox(height: 12),
                if (release.body.trim().isNotEmpty)
                  Card(
                    child: Padding(padding: const EdgeInsets.all(12), child: Text(release.body.trim())),
                  ),
                const SizedBox(height: 16),
                if (phase == UpdatePhase.downloading) ...[
                  LinearProgressIndicator(value: state.updateProgress == 0 ? null : state.updateProgress),
                  const SizedBox(height: 4),
                  Text('ダウンロード中… ${(state.updateProgress * 100).toStringAsFixed(0)}%'),
                ],
                if (!Updater.canSelfInstall)
                  FilledButton.icon(
                    onPressed: () => Updater.openReleasePage(release),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('リリースページを開く'),
                  )
                else if (phase == UpdatePhase.ready)
                  FilledButton.icon(
                    onPressed: () => _install(state),
                    icon: const Icon(Icons.install_desktop),
                    label: const Text('インストール'),
                  )
                else if (!busy)
                  FilledButton.icon(
                    onPressed: () => _downloadAndInstall(state),
                    icon: const Icon(Icons.download),
                    label: Text(phase == UpdatePhase.failed ? '再試行 (続きから)' : 'ダウンロードして更新する'),
                  ),
                const SizedBox(height: 8),
                Text(
                  Platform.isIOS
                      ? 'iOS ではアプリ自身による更新ができないため、AltStore / SideStore などで .ipa を入れ直してください。'
                      : Platform.isAndroid
                      ? 'ダウンロードと検証のあと Android のインストーラーが開きます。初回は「この提供元のアプリを許可」が必要です。'
                      : 'ダウンロードと検証のあとアプリを置き換えて、自動で再起動します。',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const Divider(height: 32),
              SwitchListTile(
                title: const Text('新しいバージョンを自動で確認する'),
                subtitle: const Text('起動時と、起動中は 12 時間ごと'),
                value: settings.checkUpdatesOnStart,
                onChanged: (v) {
                  settings.checkUpdatesOnStart = v;
                  state.commit();
                },
              ),
              if (Updater.canSelfInstall)
                SwitchListTile(
                  title: const Text('自動でインストールする'),
                  subtitle: const Text('自動の確認で見つけたら、ダウンロードしてインストールまで進めます'),
                  value: settings.autoInstallUpdate,
                  onChanged: (v) {
                    settings.autoInstallUpdate = v;
                    state.commit();
                  },
                ),
              SwitchListTile(
                title: const Text('main 以外のブランチのビルドも受け取る'),
                subtitle: const Text('開発中の変更を試せます。不安定なことがあります。'),
                value: settings.updateFromAllBranches,
                onChanged: (v) {
                  settings.updateFromAllBranches = v;
                  state.commit();
                  unawaited(state.checkForUpdate(silent: true));
                },
              ),
              ListTile(
                title: const Text('GitHub トークン'),
                subtitle: Text(state.hasGithubToken ? '設定済み' : '未設定 (非公開リポジトリでは必要です)'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editToken(state),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

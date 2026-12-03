import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// CI で `--dart-define=APP_VERSION=alpha-20261002T120000Z` のように埋め込まれる。
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: 'dev');

/// 更新を取りに行く GitHub リポジトリ (owner/name)。
const updateRepo = String.fromEnvironment('UPDATE_REPO', defaultValue: 'keusidan/stollmly');

const _tagPrefix = 'alpha-';

class ReleaseAsset {
  ReleaseAsset({required this.name, required this.url, required this.size, this.apiUrl});

  /// トークンを使うときの取得先 (非公開リポジトリは [url] では取れない)。
  final Uri? apiUrl;

  final String name;
  final Uri url;
  final int size;
}

class ReleaseInfo {
  ReleaseInfo({
    required this.tag,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.publishedAt,
    required this.assets,
    this.prerelease = false,
  });

  final String tag;
  final String name;
  final String body;
  final Uri htmlUrl;
  final DateTime? publishedAt;
  final List<ReleaseAsset> assets;

  /// main 以外のブランチのビルド (CI が prerelease として公開する)。
  final bool prerelease;

  ReleaseAsset? get assetForThisPlatform {
    final wanted = Updater.assetNameForPlatform;
    if (wanted == null) return null;
    for (final a in assets) {
      if (a.name == wanted) return a;
    }
    return null;
  }
}

enum InstallOutcome {
  /// インストーラーを起動した / 再起動して置き換える
  started,

  /// Android:「提供元不明のアプリ」の許可画面を開いた。許可後にもう一度実行してもらう
  needsPermission,

  /// 自動インストールできないのでブラウザでリリースページを開いた (iOS など)
  openedInBrowser,
}

const _offlineMessage = 'GitHub に接続できませんでした。ネットワーク接続を確認してから再試行してください。';

class UpdateException implements Exception {
  UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 再試行しても結果が変わる可能性がある失敗 (通信断・混雑)。
class _Transient extends UpdateException {
  _Transient(super.message);
}

/// GitHub Releases の確認と、検証つきのダウンロード。
class ReleaseClient {
  ReleaseClient({
    String? token,
    Uri? apiBase,
    this.attempts = 3,
    this.retryDelay = const Duration(seconds: 2),
    this.stallTimeout = const Duration(seconds: 30),
  }) : token = (token?.trim().isEmpty ?? true) ? null : token!.trim(),
       apiBase = apiBase ?? Uri.https('api.github.com');

  final String? token;
  final Uri apiBase;
  final int attempts;
  final Duration retryDelay;
  final Duration stallTimeout;

  final HttpClient _http = HttpClient()..connectionTimeout = const Duration(seconds: 10);

  void close() => _http.close(force: true);

  /// リダイレクトは自分で追う。トークンは API のホストにだけ送り、転送先には渡さない。
  Future<HttpClientResponse> _open(Uri uri, {required String accept, int rangeStart = 0}) async {
    var current = uri;
    for (var hop = 0; hop < 6; hop++) {
      final HttpClientResponse response;
      try {
        final request = await _http.getUrl(current);
        request.followRedirects = false;
        request.headers
          ..set(HttpHeaders.userAgentHeader, 'stollmly-updater')
          ..set(HttpHeaders.acceptHeader, accept);
        if (token != null && current.origin == apiBase.origin) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
        if (rangeStart > 0) request.headers.set(HttpHeaders.rangeHeader, 'bytes=$rangeStart-');
        response = await request.close().timeout(stallTimeout);
      } on IOException {
        throw _Transient(_offlineMessage);
      } on TimeoutException {
        throw _Transient(_offlineMessage);
      }
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (response.isRedirect && location != null) {
        await response.drain<void>();
        current = current.resolve(location);
        continue;
      }
      return response;
    }
    throw UpdateException('リダイレクトが多すぎます');
  }

  UpdateException _statusError(int status) {
    if (status == 401) return UpdateException('GitHub トークンが無効か期限切れです。設定し直してください。');
    if (status == 403 || status == 429) {
      return _Transient('GitHub に拒否されました (レート制限か権限不足)。しばらくしてから再試行してください。');
    }
    if (status == 404) {
      return UpdateException(
        token == null
            ? 'リリースが見つかりません (404)。非公開リポジトリの場合は GitHub トークン (Contents: read) を設定してください。'
            : 'リリースが見つかりません (404)。トークンにこのリポジトリの Contents: read 権限があるか確認してください。',
      );
    }
    final message = '取得できませんでした ($status)';
    return status >= 500 ? _Transient(message) : UpdateException(message);
  }

  Future<T> _retry<T>(Future<T> Function() action) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await action();
      } on _Transient {
        if (attempt >= attempts) rethrow;
      } on IOException {
        if (attempt >= attempts) throw UpdateException(_offlineMessage);
      } on TimeoutException {
        if (attempt >= attempts) throw UpdateException(_offlineMessage);
      }
      await Future<void>.delayed(retryDelay * attempt);
    }
  }

  /// [includeBranches] が false なら main のビルドだけを対象にする。
  Future<ReleaseInfo?> fetchLatest({bool includeBranches = false, String? assetName}) async {
    final uri = apiBase.replace(path: '/repos/$updateRepo/releases', queryParameters: {'per_page': '50'});
    final body = await _retry(() async {
      final response = await _open(uri, accept: 'application/vnd.github+json');
      if (response.statusCode != 200) {
        await response.drain<void>();
        throw _statusError(response.statusCode);
      }
      return utf8.decodeStream(response).timeout(stallTimeout);
    });

    final releases = <ReleaseInfo>[];
    for (final r in jsonDecode(body) as List<dynamic>) {
      final m = r as Map<String, dynamic>;
      final tag = m['tag_name'] as String? ?? '';
      if (m['draft'] == true || !tag.startsWith(_tagPrefix)) continue;
      releases.add(
        ReleaseInfo(
          tag: tag,
          name: m['name'] as String? ?? tag,
          body: m['body'] as String? ?? '',
          htmlUrl: Uri.parse(m['html_url'] as String),
          publishedAt: DateTime.tryParse(m['published_at'] as String? ?? ''),
          prerelease: m['prerelease'] == true,
          assets: [
            for (final a in m['assets'] as List<dynamic>? ?? const [])
              // アップロード途中のアセットは state が uploaded でない
              if ((a as Map<String, dynamic>)['state'] == 'uploaded')
                ReleaseAsset(
                  name: a['name'] as String,
                  url: Uri.parse(a['browser_download_url'] as String),
                  size: a['size'] as int? ?? 0,
                  apiUrl: Uri.tryParse(a['url'] as String? ?? ''),
                ),
          ],
        ),
      );
    }
    return Updater.pickLatest(releases, assetName, includeBranches: includeBranches);
  }

  Uri _assetUri(ReleaseAsset asset) => token != null ? (asset.apiUrl ?? asset.url) : asset.url;

  Future<String> _expectedSha(ReleaseInfo release, ReleaseAsset asset) async {
    final checksum = release.assets.where((a) => a.name == '${asset.name}.sha256').firstOrNull;
    if (checksum == null) {
      throw UpdateException('検証用ファイル (${asset.name}.sha256) がまだありません。しばらくしてから再試行してください。');
    }
    final text = await _retry(() async {
      final response = await _open(_assetUri(checksum), accept: 'application/octet-stream');
      if (response.statusCode != 200) {
        await response.drain<void>();
        throw _statusError(response.statusCode);
      }
      return utf8.decodeStream(response).timeout(stallTimeout);
    });
    final digest = text.trim().split(RegExp(r'\s+')).first.toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) throw UpdateException('検証用ファイルの形式が不正です');
    return digest;
  }

  static Future<String> sha256Of(File file) {
    final path = file.path;
    return Isolate.run(() async => (await sha256.bind(File(path).openRead()).first).toString());
  }

  /// `root/タグ/` にダウンロードして SHA-256 を確かめる。途中で切れた分は `.part` から再開する。
  Future<File> download(
    ReleaseInfo release,
    ReleaseAsset asset,
    Directory root, {
    void Function(double progress)? onProgress,
  }) async {
    final expected = await _expectedSha(release, asset);
    final dir = Directory('${root.path}${Platform.pathSeparator}${release.tag}');
    await dir.create(recursive: true);
    final file = File('${dir.path}${Platform.pathSeparator}${asset.name}');
    final part = File('${file.path}.part');
    if (await file.exists()) {
      if (await sha256Of(file) == expected) return file;
      await file.delete();
    }
    await _retry(() => _fetchInto(part, asset, onProgress));
    if (await sha256Of(part) != expected) {
      await part.delete();
      throw UpdateException('ダウンロードしたファイルが検証に失敗しました (SHA-256 不一致)。インストールしません。');
    }
    return part.rename(file.path);
  }

  Future<void> _fetchInto(File part, ReleaseAsset asset, void Function(double)? onProgress) async {
    var have = await part.exists() ? await part.length() : 0;
    if (asset.size > 0 && have == asset.size) return;
    if (asset.size > 0 && have > asset.size) {
      await part.delete();
      have = 0;
    }
    final response = await _open(_assetUri(asset), accept: 'application/octet-stream', rangeStart: have);
    if (response.statusCode == 416) {
      await response.drain<void>();
      await part.delete();
      throw _Transient('続きから取得できませんでした');
    }
    if (response.statusCode != 200 && response.statusCode != 206) {
      await response.drain<void>();
      throw _statusError(response.statusCode);
    }
    final resumed =
        response.statusCode == 206 &&
        (response.headers.value(HttpHeaders.contentRangeHeader)?.startsWith('bytes $have-') ?? false);
    if (response.statusCode == 206 && !resumed) {
      await response.drain<void>();
      await part.delete();
      throw _Transient('続きから取得できませんでした');
    }
    var received = resumed ? have : 0;
    final total = asset.size > 0 ? asset.size : received + response.contentLength;
    final sink = part.openWrite(mode: resumed ? FileMode.append : FileMode.write);
    try {
      await for (final chunk in response.timeout(stallTimeout)) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call((received / total).clamp(0, 1));
      }
    } finally {
      await sink.close();
    }
    if (asset.size > 0 && received != asset.size) {
      throw _Transient('ダウンロードが途中で切れました ($received / ${asset.size} bytes)');
    }
  }
}

class Updater {
  static const _installer = MethodChannel('stollmly/installer');

  /// このプラットフォーム向けのリリースアセット名。.github/workflows/release.yml と揃えること。
  static String? get assetNameForPlatform {
    if (Platform.isAndroid) return 'stollmly-android.apk';
    if (Platform.isWindows) return 'stollmly-windows-x64.zip';
    if (Platform.isLinux) return 'stollmly-linux-x64.tar.gz';
    if (Platform.isMacOS) return 'stollmly-macos.zip';
    if (Platform.isIOS) return 'stollmly-ios-unsigned.ipa';
    return null;
  }

  /// iOS は署名の都合でアプリ自身による置き換えができない。
  static bool get canSelfInstall => !Platform.isIOS;

  /// `alpha-YYYYMMDDTHHMMSSZ` は辞書順 = 時刻順なので文字列比較でよい。
  static bool isNewer(String tag, String current) {
    if (!tag.startsWith(_tagPrefix)) return false;
    if (!current.startsWith(_tagPrefix)) return true; // dev ビルドなど
    return tag.compareTo(current) > 0;
  }

  /// ダウンロード置き場。
  static Future<Directory> downloadRoot() async =>
      Directory('${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}updates');

  /// 置き換えに失敗したとき、置き換えスクリプトが理由を書くファイル。
  static File errorFile(Directory root) => File('${root.path}${Platform.pathSeparator}update-error.txt');

  /// 起動時の後片付け。今のバージョン以前のダウンロードを消し、前回の失敗があれば返す。
  static Future<String?> cleanUp(Directory root, {String current = appVersion}) async {
    if (!await root.exists()) return null;
    String? failure;
    final error = errorFile(root);
    if (await error.exists()) {
      failure = (await error.readAsString()).trim();
      await error.delete();
    }
    await for (final entry in root.list()) {
      final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entry is Directory && name.startsWith(_tagPrefix) && current.startsWith(_tagPrefix)) {
        if (name.compareTo(current) <= 0) await entry.delete(recursive: true);
      }
    }
    return failure;
  }

  /// 差分ビルドのため 1 つのリリースに全プラットフォームが揃うとは限らない。
  /// [assetName] を含むリリースのうち最新のものを返す。
  static ReleaseInfo? pickLatest(List<ReleaseInfo> releases, String? assetName, {bool includeBranches = false}) {
    final candidates = [
      for (final r in releases)
        if ((includeBranches || !r.prerelease) && (assetName == null || r.assets.any((a) => a.name == assetName))) r,
    ]..sort((a, b) => b.tag.compareTo(a.tag));
    return candidates.firstOrNull;
  }

  /// ダウンロード済みのファイルでアプリを置き換える。
  /// デスクトップでは置き換えスクリプトを起動したあと [exitApp] が呼ばれ、スクリプトが再起動する。
  static Future<InstallOutcome> install(
    File file,
    ReleaseInfo release, {
    required Future<void> Function() exitApp,
  }) async {
    final root = await downloadRoot();
    if (Platform.isAndroid) {
      final result = await _installer.invokeMethod<String>('installApk', {'path': file.path});
      return result == 'needs_permission' ? InstallOutcome.needsPermission : InstallOutcome.started;
    }
    if (Platform.isWindows) {
      await _runWindowsSwap(file, errorFile(root));
    } else if (Platform.isLinux) {
      await _runLinuxSwap(file, errorFile(root));
    } else if (Platform.isMacOS) {
      await _runMacSwap(file, errorFile(root));
    } else {
      await launchUrl(release.htmlUrl, mode: LaunchMode.externalApplication);
      return InstallOutcome.openedInBrowser;
    }
    await exitApp();
    return InstallOutcome.started;
  }

  static Future<void> openReleasePage(ReleaseInfo release) =>
      launchUrl(release.htmlUrl, mode: LaunchMode.externalApplication);

  static Future<void> _ensureWritable(Directory dir) async {
    final probe = File('${dir.path}${Platform.pathSeparator}.stollmly-write-test');
    try {
      await probe.writeAsString('ok');
      await probe.delete();
    } catch (_) {
      throw UpdateException(
        '${dir.path} に書き込めないため自動更新できません。'
        'ユーザーが書き込めるフォルダにアプリを置くか、リリースページから手動で更新してください。',
      );
    }
  }

  static String _sq(String s) => "'${s.replaceAll("'", "'\\''")}'";

  static Future<void> _startDetachedSh(String script) async {
    final dir = (await getTemporaryDirectory()).path;
    final file = File('$dir/stollmly-update.sh');
    await file.writeAsString(script);
    await Process.start('/bin/sh', [file.path], mode: ProcessStartMode.detached);
  }

  /// Linux の置き換えスクリプト。失敗しても理由を残して元のアプリを起動し直す。
  static String linuxSwapScript({
    required int waitFor,
    required String archive,
    required String installDir,
    required String executable,
    required String errorFile,
  }) {
    final staging = '${File(archive).parent.path}/staging';
    return '''
#!/bin/sh
set -e
finish() {
  status=\$?
  if [ \$status -ne 0 ]; then
    echo '更新の置き換えに失敗しました。' > ${_sq(errorFile)}
  fi
  rm -rf ${_sq(staging)}
  nohup ${_sq(executable)} >/dev/null 2>&1 &
}
while kill -0 $waitFor 2>/dev/null; do sleep 0.3; done
trap finish EXIT
rm -rf ${_sq(staging)}
mkdir -p ${_sq(staging)}
tar -xzf ${_sq(archive)} -C ${_sq(staging)}
cp -a --remove-destination ${_sq(staging)}/. ${_sq(installDir)}/
rm -f ${_sq(archive)}
''';
  }

  static Future<void> _runLinuxSwap(File archive, File error) async {
    final installDir = File(Platform.resolvedExecutable).parent;
    await _ensureWritable(installDir);
    await _startDetachedSh(
      linuxSwapScript(
        waitFor: pid,
        archive: archive.path,
        installDir: installDir.path,
        executable: Platform.resolvedExecutable,
        errorFile: error.path,
      ),
    );
  }

  static Future<void> _runMacSwap(File archive, File error) async {
    // .../stollmly.app/Contents/MacOS/stollmly → .../stollmly.app
    final appDir = File(Platform.resolvedExecutable).parent.parent.parent;
    if (!appDir.path.endsWith('.app')) {
      throw UpdateException('アプリの場所を特定できませんでした: ${appDir.path}');
    }
    await _ensureWritable(appDir.parent);
    final staging = '${archive.parent.path}/staging';
    await _startDetachedSh('''
#!/bin/sh
set -e
finish() {
  status=\$?
  if [ \$status -ne 0 ]; then
    echo '更新の置き換えに失敗しました。' > ${_sq(error.path)}
  fi
  rm -rf ${_sq(staging)}
  open ${_sq(appDir.path)}
}
while kill -0 $pid 2>/dev/null; do sleep 0.3; done
trap finish EXIT
rm -rf ${_sq(staging)}
mkdir -p ${_sq(staging)}
ditto -x -k ${_sq(archive.path)} ${_sq(staging)}
NEW_APP=\$(find ${_sq(staging)} -maxdepth 1 -name '*.app' | head -n 1)
[ -n "\$NEW_APP" ]
rm -rf ${_sq('${appDir.path}.old')}
mv ${_sq(appDir.path)} ${_sq('${appDir.path}.old')}
mv "\$NEW_APP" ${_sq(appDir.path)} || { mv ${_sq('${appDir.path}.old')} ${_sq(appDir.path)}; exit 1; }
rm -rf ${_sq('${appDir.path}.old')}
xattr -dr com.apple.quarantine ${_sq(appDir.path)} 2>/dev/null || true
rm -f ${_sq(archive.path)}
''');
  }

  static Future<void> _runWindowsSwap(File archive, File error) async {
    final installDir = File(Platform.resolvedExecutable).parent;
    await _ensureWritable(installDir);
    String ps(String s) => "'${s.replaceAll("'", "''")}'";
    final staging = '${archive.parent.path}\\staging';
    final script = File('${archive.parent.path}\\stollmly-update.ps1');
    await script.writeAsString('''
\$ErrorActionPreference = 'Stop'
Wait-Process -Id $pid -Timeout 60 -ErrorAction SilentlyContinue
try {
if (Test-Path ${ps(staging)}) { Remove-Item ${ps(staging)} -Recurse -Force }
Expand-Archive -LiteralPath ${ps(archive.path)} -DestinationPath ${ps(staging)} -Force
Copy-Item -Path (Join-Path ${ps(staging)} '*') -Destination ${ps(installDir.path)} -Recurse -Force
Remove-Item ${ps(staging)} -Recurse -Force
} catch {
  Set-Content -LiteralPath ${ps(error.path)} -Value '更新の置き換えに失敗しました。' -Encoding UTF8
}
Start-Process -FilePath ${ps(Platform.resolvedExecutable)}
''');
    await Process.start('powershell.exe', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-WindowStyle',
      'Hidden',
      '-File',
      script.path,
    ], mode: ProcessStartMode.detached);
  }
}

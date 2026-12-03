import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stollmly/update/updater.dart';

/// 本物の HTTP サーバーを立てて、確認・ダウンロード・検証を通しで確かめる。
void main() {
  late HttpServer api;
  late HttpServer cdn;
  late Directory root;
  final payload = List<int>.generate(64 * 1024, (i) => i % 251);
  var checksum = '';
  var failuresLeft = 0;
  final seen = <String>[];

  setUp(() async {
    root = await Directory.systemTemp.createTemp('stollmly-update-test');
    checksum = '${sha256.convert(payload)}  app.tar.gz\n';
    failuresLeft = 0;
    seen.clear();
    cdn = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    cdn.listen((request) async {
      final auth = request.headers.value(HttpHeaders.authorizationHeader);
      final range = request.headers.value(HttpHeaders.rangeHeader);
      seen.add('cdn ${request.uri.path} auth=$auth range=$range');
      final response = request.response;
      if (request.uri.path == '/sum') {
        response.write(checksum);
      } else if (failuresLeft > 0) {
        failuresLeft--;
        response.statusCode = 503;
      } else if (range != null) {
        final start = int.parse(RegExp(r'\d+').firstMatch(range)!.group(0)!);
        response.statusCode = HttpStatus.partialContent;
        response.headers.set(HttpHeaders.contentRangeHeader, 'bytes $start-${payload.length - 1}/${payload.length}');
        response.add(payload.sublist(start));
      } else {
        response.add(payload);
      }
      await response.close();
    });
    api = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    api.listen((request) async {
      final auth = request.headers.value(HttpHeaders.authorizationHeader);
      seen.add('api ${request.uri.path} auth=$auth');
      final response = request.response;
      if (auth != 'Bearer test-token') {
        response.statusCode = 404;
      } else if (request.uri.path.endsWith('/releases')) {
        Map<String, Object> asset(String name, String id, int size) => {
          'name': name,
          'state': 'uploaded',
          'size': size,
          'url': 'http://127.0.0.1:${api.port}/assets/$id',
          'browser_download_url': 'http://127.0.0.1:${api.port}/public/$id',
        };
        response.write(
          jsonEncode([
            {
              'tag_name': 'alpha-20261203T000000Z',
              'html_url': 'http://127.0.0.1/release',
              'assets': [asset('app.tar.gz', 'bin', payload.length), asset('app.tar.gz.sha256', 'sum', 80)],
            },
          ]),
        );
      } else {
        // 実際の GitHub と同じく、別ホストへ転送する
        response.statusCode = HttpStatus.found;
        response.headers.set(
          HttpHeaders.locationHeader,
          'http://127.0.0.1:${cdn.port}/${request.uri.pathSegments.last}',
        );
      }
      await response.close();
    });
  });

  tearDown(() async {
    await api.close(force: true);
    await cdn.close(force: true);
    await root.delete(recursive: true);
  });

  ReleaseClient client([String? token = 'test-token']) =>
      ReleaseClient(token: token, apiBase: Uri.parse('http://127.0.0.1:${api.port}'), retryDelay: Duration.zero);

  Future<(ReleaseInfo, ReleaseAsset)> latest() async {
    final release = (await client().fetchLatest(assetName: 'app.tar.gz'))!;
    return (release, release.assets.first);
  }

  test('トークンなしの 404 はトークンの設定を案内する', () async {
    await expectLater(
      client(null).fetchLatest(),
      throwsA(isA<UpdateException>().having((e) => e.message, 'message', contains('トークン'))),
    );
  });

  test('検証して保存し、転送先にはトークンを送らない', () async {
    final (release, asset) = await latest();
    final progress = <double>[];
    final file = await client().download(release, asset, root, onProgress: progress.add);
    expect(await file.readAsBytes(), payload);
    expect(progress.last, 1);
    expect(seen.where((s) => s.startsWith('cdn')), everyElement(contains('auth=null')));
  });

  test('途中のファイルは続きから取得する', () async {
    final (release, asset) = await latest();
    final part = File('${root.path}/${release.tag}/app.tar.gz.part');
    await part.create(recursive: true);
    await part.writeAsBytes(payload.sublist(0, 1000));
    final file = await client().download(release, asset, root);
    expect(await file.readAsBytes(), payload);
    expect(seen.any((s) => s.contains('range=bytes=1000-')), isTrue);
  });

  test('混雑 (503) は再試行する', () async {
    final (release, asset) = await latest();
    failuresLeft = 2;
    expect(await (await client().download(release, asset, root)).readAsBytes(), payload);
  });

  test('SHA-256 が合わなければ保存しない', () async {
    final (release, asset) = await latest();
    checksum = '${'0' * 64}  app.tar.gz\n';
    await expectLater(client().download(release, asset, root), throwsA(isA<UpdateException>()));
    expect(File('${root.path}/${release.tag}/app.tar.gz').existsSync(), isFalse);
    expect(File('${root.path}/${release.tag}/app.tar.gz.part').existsSync(), isFalse);
  });

  test('検証ファイルが無ければダウンロードしない', () async {
    final (release, asset) = await latest();
    final bare = ReleaseInfo(
      tag: release.tag,
      name: '',
      body: '',
      htmlUrl: release.htmlUrl,
      publishedAt: null,
      assets: [asset],
    );
    await expectLater(client().download(bare, asset, root), throwsA(isA<UpdateException>()));
  });

  test('後片付けは古い版を消し、置き換えの失敗を返す', () async {
    await Directory('${root.path}/alpha-20261001T000000Z').create();
    await Directory('${root.path}/alpha-20261204T000000Z').create();
    await Updater.errorFile(root).writeAsString('失敗\n');
    expect(await Updater.cleanUp(root, current: 'alpha-20261203T000000Z'), '失敗');
    expect(Directory('${root.path}/alpha-20261001T000000Z').existsSync(), isFalse);
    expect(Directory('${root.path}/alpha-20261204T000000Z').existsSync(), isTrue);
    expect(Updater.errorFile(root).existsSync(), isFalse);
  });

  group('Linux の置き換えスクリプト', () {
    Future<(Directory, File, File)> run({required bool broken}) async {
      final install = await Directory('${root.path}/app dir').create();
      final marker = File('${root.path}/relaunched');
      final exe = File('${install.path}/stollmly');
      String script(String version) => '#!/bin/sh\necho $version > "${marker.path}"\n';
      await exe.writeAsString(script('old'));
      await Process.run('chmod', ['+x', exe.path]);
      final source = await Directory('${root.path}/new').create();
      await File('${source.path}/stollmly').writeAsString(script('new'));
      await Process.run('chmod', ['+x', '${source.path}/stollmly']);
      final archive = File('${root.path}/dl/app.tar.gz');
      await archive.parent.create();
      if (broken) {
        await archive.writeAsString('not an archive');
      } else {
        await Process.run('tar', ['-czf', archive.path, '-C', source.path, '.']);
      }
      final error = Updater.errorFile(root);
      final file = File('${root.path}/swap.sh');
      await file.writeAsString(
        Updater.linuxSwapScript(
          waitFor: 999999999,
          archive: archive.path,
          installDir: install.path,
          executable: exe.path,
          errorFile: error.path,
        ),
      );
      await Process.run('/bin/sh', [file.path]);
      for (var i = 0; i < 100 && !marker.existsSync(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return (install, marker, error);
    }

    test('置き換えて起動し直す', () async {
      final (_, marker, error) = await run(broken: false);
      expect((await marker.readAsString()).trim(), 'new');
      expect(error.existsSync(), isFalse);
    });

    test('失敗したら理由を残して元の版を起動し直す', () async {
      final (_, marker, error) = await run(broken: true);
      expect((await marker.readAsString()).trim(), 'old');
      expect(error.existsSync(), isTrue);
    });
  }, skip: Platform.isLinux ? false : 'Linux のみ');
}

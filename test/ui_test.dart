import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stollmly/app_state.dart';
import 'package:stollmly/main.dart';
import 'package:stollmly/models.dart';
import 'package:stollmly/ui/chat_page.dart';
import 'package:stollmly/ui/update_page.dart';
import 'package:stollmly/update/token_store.dart';
import 'package:stollmly_base/stollmly_base.dart' show Episode;

/// 画面を実際に組み立てて操作する。ついでに `build/ui_shots/` に画像を書き出す (比較はしない)。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUpAll(() async {
    Future<ByteData> read(String path) async => ByteData.sublistView(await File(path).readAsBytes());
    final fonts = FontLoader('NotoSansJP')
      ..addFont(read('assets/fonts/NotoSansJP-Regular.ttf'))
      ..addFont(read('assets/fonts/NotoSansJP-Bold.ttf'));
    await fonts.load();
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    final icons = '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await (FontLoader('MaterialIcons')..addFont(read(icons))).load();
  });

  Future<AppState> load(WidgetTester tester) async {
    dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('stollmly-ui-test')))!;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    return (await tester.runAsync(() => AppState.load(tokenStore: MemoryTokenStore())))!;
  }

  final boundary = GlobalKey();

  Future<void> pump(WidgetTester tester, AppState state, Size size, {String theme = 'light'}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    debugDisableShadows = false; // 画像で影が黒枠にならないように
    state.settings.themeMode = theme;
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: StollmlyApp(state: state),
      ),
    );
    await settle(tester);
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/ui_shots/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
    });
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
    // 保存と記憶整理のタイマーを流し切る。保存の書き込みは偽の時間の中では終わらないので待たない
    await tester.pump(const Duration(seconds: 5));
    await tester.runAsync(() async {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // 書きかけのファイルが残っていても一時ディレクトリなので構わない
      }
    });
  }

  testWidgets('4 つの行き先を、幅で下のバーと横のレールに切り替える', (tester) async {
    final state = await load(tester);
    await pump(tester, state, const Size(390, 844));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    for (final label in ['ホーム', 'ソウル', 'スタジオ', 'プロフィール']) {
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)), findsOneWidget);
    }
    await pump(tester, state, const Size(1280, 800));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await finish(tester);
  });

  for (final size in [const Size(390, 844), const Size(1280, 800)]) {
    for (final theme in ['light', 'dark']) {
      final tag = '${size.width.toInt()}x${size.height.toInt()}_$theme';
      testWidgets('全画面が描ける $tag', (tester) async {
        final state = await load(tester);
        final mio = state.characters.first;
        state.upsertEpisode(
          Episode(characterId: mio.id, title: '放課後のクレープ', summary: '新作を食べに行く約束の日。', tags: [AppState.novelTag]),
        );
        final session = state.newSession([mio]);
        session.messages
          ..add(Message(role: MessageRole.user, alternates: ['待っててくれたんだ']))
          ..add(
            Message(
              role: MessageRole.character,
              characterId: mio.id,
              alternates: ['[shy] *ミオは目をそらして、鞄の紐をいじる。*\nべ、別に待ってたわけじゃないし！\n*それでも、あなたの歩幅に合わせて歩き出した。*'],
            ),
          );
        await pump(tester, state, size, theme: theme);
        await shot(tester, '${tag}_home');

        Future<void> go(String label) async {
          final nav = size.width < 720 ? find.byType(NavigationBar) : find.byType(NavigationRail);
          await tester.tap(find.descendant(of: nav, matching: find.text(label)));
          await settle(tester);
        }

        await go('ソウル');
        await shot(tester, '${tag}_soul');
        await go('スタジオ');
        await shot(tester, '${tag}_studio');
        for (final tab in ['エピソード', 'ロアブック', '出力形式']) {
          await tester.tap(find.text(tab));
          await settle(tester);
        }
        await go('プロフィール');
        await shot(tester, '${tag}_profile');

        final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
        navigator.push(MaterialPageRoute<void>(builder: (_) => ChatPage(sessionId: session.id)));
        await settle(tester);
        expect(find.textContaining('[shy]'), findsNothing);
        expect(find.text('てれ'), findsOneWidget);
        await shot(tester, '${tag}_drama');
        await tester.tap(find.byTooltip('ノベル表示に切替'));
        await settle(tester);
        expect(session.novelMode, isTrue);
        await shot(tester, '${tag}_novel');
        navigator.pop();
        await settle(tester);

        navigator.push(MaterialPageRoute<void>(builder: (_) => const UpdatePage()));
        await settle(tester);
        expect(find.text('GitHub トークン'), findsOneWidget);
        await shot(tester, '${tag}_update');
        await finish(tester);
      });
    }
  }

  testWidgets('エピソードを始めると冒頭と状況が入る', (tester) async {
    final state = await load(tester);
    final e = Episode(
      characterId: state.characters.first.id,
      title: 't',
      openingMessage: '{{char}}が手を振る',
      scenario: '文化祭の前日',
    );
    state.upsertEpisode(e);
    final s = state.startEpisode(e)!;
    expect(s.episodeId, e.id);
    expect(s.messages.single.content, '${state.characters.first.name}が手を振る');
    expect(s.userNote, contains('文化祭の前日'));
    expect(state.latestSoulSession(state.characters.first), isNull);
    await finish(tester);
  });
}

/// 点滅する表示があるので pumpAndSettle は使わない。
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

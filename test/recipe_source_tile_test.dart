import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ligy_recipe/app/app.dart';
import 'package:ligy_recipe/app/providers.dart';
import 'package:ligy_recipe/core/appearance/appearance.dart';
import 'package:ligy_recipe/core/database/app_database.dart';
import 'package:ligy_recipe/core/media/image_storage.dart';
import 'package:ligy_recipe/core/platform/source_launcher.dart';
import 'package:ligy_recipe/core/theme/app_theme.dart';
import 'package:ligy_recipe/features/recipe/application/kitchen_timers.dart';
import 'package:ligy_recipe/features/recipe/application/recipe_repository.dart';
import 'package:ligy_recipe/features/recipe/domain/recipe_models.dart';
import 'package:ligy_recipe/features/recipe/presentation/recipe_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLauncher implements SourceLauncher {
  SourceOpenRequest? last;

  @override
  Future<SourceOpenOutcome> launch(SourceOpenRequest request) async {
    last = request;
    return SourceOpenOutcome.browser;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late AppDatabase database;
  late _FakeLauncher launcher;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('ligy_recipe_source');
    database = AppDatabase.forTesting(NativeDatabase.memory());
    launcher = _FakeLauncher();
  });

  tearDown(() async {
    await database.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<void> openApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          kitchenTimersProvider.overrideWith(
            (ref) => KitchenTimers(clock: tester.binding.clock.now),
          ),
          imageStorageProvider.overrideWithValue(
            ImageStorage.atRoot(root.path),
          ),
          appearanceProvider.overrideWith(
            () => AppearanceController.seeded(AppearanceConfig.initial),
          ),
          sourceLauncherProvider.overrideWithValue(launcher),
        ],
        child: const LigyRecipeApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> disposeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> showOnDetail(WidgetTester tester, String text) async {
    final finder = find.text(text);
    for (var i = 0; finder.evaluate().isEmpty && i < 8; i++) {
      await tester.drag(find.text('菜品'), const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  BoxDecoration iconDecoration(WidgetTester tester, Finder icon) {
    final box = tester.widget<Container>(
      find.descendant(of: icon, matching: find.byType(Container)),
    );
    return box.decoration! as BoxDecoration;
  }

  testWidgets('detail sources hide raw urls and open on tap', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    final id = await repo.saveRecipe(RecipeDraft(name: '红烧肉'));
    await repo.addSource(
      recipeId: id,
      source: const SourceDraft(
        platform: 'bilibili',
        title: '红烧肉教程',
        shareUrl: 'https://b23.tv/demo',
        pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
      ),
    );
    await openApp(tester);
    await tester.tap(find.text('红烧肉'));
    await tester.pumpAndSettle();
    await showOnDetail(tester, '红烧肉教程');

    expect(find.text('红烧肉教程'), findsOneWidget);
    expect(find.textContaining('https://'), findsNothing);
    expect(find.textContaining('页面 '), findsNothing);
    expect(find.textContaining('原始 '), findsNothing);
    expect(find.text('在 B 站打开'), findsNothing);
    expect(find.text('在小红书打开'), findsNothing);
    expect(find.byTooltip('删除来源'), findsNothing);
    expect(find.byType(PlatformIcon), findsOneWidget);
    expect(tester.getSize(find.byType(PlatformIcon)), const Size(22, 22));
    expect(
      iconDecoration(tester, find.byType(PlatformIcon)).color,
      const Color(0xFFFB7299),
    );
    expect(
      iconDecoration(tester, find.byType(PlatformIcon)).borderRadius,
      BorderRadius.circular(6),
    );
    expect(find.byType(SvgPicture), findsOneWidget);

    await tester.tap(find.text('红烧肉教程'));
    await tester.pumpAndSettle();
    expect(
      launcher.last?.pageUrl,
      'https://www.bilibili.com/video/BV1xx411c7mD',
    );
    expect(launcher.last?.platform, 'bilibili');
    await disposeApp(tester);
  });

  testWidgets('empty or url titles fall back without showing the link', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    final id = await repo.saveRecipe(RecipeDraft(name: '番茄炒蛋'));
    await database
        .into(database.recipeSources)
        .insert(
          RecipeSourcesCompanion.insert(
            id: 'empty-title',
            recipeId: id,
            platform: 'xiaohongshu',
            title: '',
            shareUrl: 'http://xhslink.com/a/demo',
            pageUrl:
                'https://www.xiaohongshu.com/explore/64ab12cd34ef5678901234ab',
            createdAt: 1,
          ),
        );
    await repo.addSource(
      recipeId: id,
      source: const SourceDraft(
        platform: 'bilibili',
        title: 'https://www.bilibili.com/video/BV1xx411c7mD',
        shareUrl: 'https://b23.tv/demo',
        pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
      ),
    );
    await repo.addSource(
      recipeId: id,
      source: const SourceDraft(
        platform: 'other',
        title: 'https://www.example.com/recipe',
        shareUrl: 'https://www.example.com/recipe',
        pageUrl: 'https://www.example.com/recipe',
      ),
    );
    await openApp(tester);
    await tester.tap(find.text('番茄炒蛋'));
    await tester.pumpAndSettle();
    await showOnDetail(tester, '小红书图文笔记');

    expect(find.text('小红书图文笔记'), findsOneWidget);
    expect(find.text('B 站视频教程'), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    expect(find.textContaining('https://'), findsNothing);
    expect(find.textContaining('http://'), findsNothing);
    expect(find.byType(PlatformIcon), findsNWidgets(3));
    expect(
      iconDecoration(tester, find.byType(PlatformIcon).at(0)).color,
      const Color(0xFFFF2442),
    );
    expect(
      iconDecoration(tester, find.byType(PlatformIcon).at(1)).color,
      const Color(0xFFFB7299),
    );
    expect(
      iconDecoration(tester, find.byType(PlatformIcon).at(2)).color,
      AppColors.light.muted,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Divider && widget.indent == 32 && widget.thickness == 0.6,
      ),
      findsNWidgets(2),
    );
    await disposeApp(tester);
  });

  testWidgets('long press copies the source link', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    final id = await repo.saveRecipe(RecipeDraft(name: '可乐鸡翅'));
    await repo.addSource(
      recipeId: id,
      source: const SourceDraft(
        platform: 'xiaohongshu',
        title: '可乐鸡翅笔记',
        shareUrl: 'http://xhslink.com/a/demo',
        pageUrl: 'https://www.xiaohongshu.com/explore/64ab12cd34ef5678901234ab',
      ),
    );
    await openApp(tester);
    await tester.tap(find.text('可乐鸡翅'));
    await tester.pumpAndSettle();
    await showOnDetail(tester, '可乐鸡翅笔记');

    String? clipboardText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        switch (call.method) {
          case 'Clipboard.setData':
            clipboardText = (call.arguments as Map)['text'] as String?;
            return null;
          case 'Clipboard.getData':
            return <String, dynamic>{'text': clipboardText};
          default:
            return null;
        }
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    await tester.longPress(find.text('可乐鸡翅笔记'));
    await tester.pumpAndSettle();
    expect(find.text('在原 App 中打开'), findsOneWidget);
    expect(find.text('复制链接'), findsOneWidget);

    await tester.tap(find.text('复制链接'));
    await tester.pumpAndSettle();
    expect(find.text('已复制链接'), findsOneWidget);
    expect(
      clipboardText,
      'https://www.xiaohongshu.com/explore/64ab12cd34ef5678901234ab',
    );
    await disposeApp(tester);
  });

  testWidgets('editor can still delete a saved source', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final repo = RecipeRepository(database, ImageStorage.atRoot(root.path));
    final id = await repo.saveRecipe(RecipeDraft(name: '蒸鱼'));
    await repo.addSource(
      recipeId: id,
      source: const SourceDraft(
        platform: 'bilibili',
        title: '清蒸鲈鱼',
        shareUrl: 'https://b23.tv/demo',
        pageUrl: 'https://www.bilibili.com/video/BV1xx411c7mD',
      ),
    );
    await openApp(tester);
    await tester.tap(find.text('蒸鱼'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();

    for (var i = 0; find.text('教程来源').evaluate().isEmpty && i < 12; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -280));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('清蒸鲈鱼'), findsOneWidget);
    expect(find.byTooltip('删除来源'), findsOneWidget);
    await tester.tap(find.byTooltip('删除来源'));
    await tester.pumpAndSettle();
    expect(find.text('清蒸鲈鱼'), findsNothing);
    await tester.tap(find.byTooltip('保存'));
    await tester.pumpAndSettle();
    expect(find.text('教程来源'), findsNothing);
    expect((await repo.loadRecipe(id))!.sources, isEmpty);
    await disposeApp(tester);
  });
}

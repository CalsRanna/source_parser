import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:source_parser/component/reader/layout/reader_render_config.dart';
import 'package:source_parser/component/reader/page_turn/page_turn_controller.dart';
import 'package:source_parser/component/reader/reader_controller.dart';
import 'package:source_parser/component/reader/reader_delegate.dart';
import 'package:source_parser/component/reader/reader_exception.dart';
import 'package:source_parser/component/reader/reader_turning_mode.dart';
import 'package:source_parser/component/reader/reader_view.dart';
import 'package:source_parser/page/source_parser/source_parser_view_model.dart';
import 'package:source_parser/view_model/app_theme_view_model.dart';

class _FakeThemeViewModel extends AppThemeViewModel {
  @override
  Future<void> initSignals() async {}
}

class _FakeTextDelegate extends ReaderDelegate {
  final List<String> names;
  final Set<int> failChapters;
  final Set<int> emptyChapters;
  int fetchCalls = 0;

  _FakeTextDelegate(
    this.names, {
    Set<int>? failChapters,
    Set<int>? emptyChapters,
  })  : failChapters = failChapters ?? {},
        emptyChapters = emptyChapters ?? {};

  @override
  int get totalChapterCount => names.length;

  @override
  Future<String> fetchContent(int chapterIndex,
      {bool reacquire = false}) async {
    fetchCalls++;
    if (failChapters.contains(chapterIndex)) {
      throw ReaderException('章节加载失败');
    }
    if (emptyChapters.contains(chapterIndex)) return '';
    return '${names[chapterIndex]}\n\n这是一段用于分页测试的正文内容。' * 20;
  }

  @override
  String getChapterName(int index) => names[index];

  @override
  Future<ReaderInitialState> loadInitialState() async {
    return ReaderInitialState(
      bookName: '测试书籍',
      totalChapterCount: names.length,
      initialChapterIndex: 0,
      initialPageIndex: 0,
    );
  }

  @override
  Future<void> onLeave() async {}

  @override
  Future<void> saveProgress({
    required int chapterIndex,
    required int pageIndex,
  }) async {}
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await GetIt.instance.reset();
    GetIt.instance.registerSingleton<SourceParserViewModel>(
      SourceParserViewModel()..screenSize.value = const Size(400, 800),
    );
    GetIt.instance.registerSingleton<AppThemeViewModel>(_FakeThemeViewModel());
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  ReaderController buildController(_FakeTextDelegate delegate) {
    final controller = ReaderController(
      delegate: delegate,
      initialPageIndex: 0,
      progressDebounceDuration: Duration.zero,
    );
    controller.size.value = const Size(300, 500);
    return controller;
  }

  test('正文加载异常时展示错误、复位翻页状态，并可重试恢复', () async {
    final delegate = _FakeTextDelegate(
      const ['第1章', '第2章'],
      failChapters: {0},
    );
    final controller = buildController(delegate);

    await controller.loadCurrentChapter();
    expect(controller.error.value, '章节加载失败');
    expect(controller.currentChapterLayout.value.isEmpty, isTrue);
    expect(controller.isRotating, isFalse);

    delegate.failChapters.remove(0);
    await controller.retry();
    expect(controller.error.value, isEmpty);
    expect(controller.currentChapterLayout.value.isEmpty, isFalse);
    expect(controller.isRotating, isFalse);
  });

  test('正文为空时视为加载失败', () async {
    final delegate = _FakeTextDelegate(
      const ['第1章'],
      emptyChapters: {0},
    );
    final controller = buildController(delegate);

    await controller.loadCurrentChapter();
    expect(controller.error.value, isNotEmpty);
    expect(controller.currentChapterLayout.value.isEmpty, isTrue);
  });

  test('预加载相邻章节失败不影响当前章节', () async {
    final delegate = _FakeTextDelegate(
      const ['第1章', '第2章'],
      failChapters: {1},
    );
    final controller = buildController(delegate);

    await controller.loadCurrentChapter();
    expect(controller.error.value, isEmpty);
    expect(controller.currentChapterLayout.value.isEmpty, isFalse);

    await controller.preloadNextChapter();
    expect(controller.error.value, isEmpty);
    expect(controller.nextChapterLayout.value.isEmpty, isTrue);
    expect(controller.nextChapterLoading.value, isFalse);
    expect(controller.isRotating, isFalse);
  });

  test('初始化失败时可重试恢复', () async {
    final delegate = _FakeTextDelegate(
      const ['第1章'],
      failChapters: {0},
    );
    final controller = buildController(delegate);

    await controller.init();
    expect(controller.error.value, '章节加载失败');
    expect(controller.isRotating, isFalse);

    delegate.failChapters.remove(0);
    await controller.retry();
    expect(controller.error.value, isEmpty);
    expect(controller.currentChapterLayout.value.isEmpty, isFalse);
  });

  testWidgets('ReaderView 在错误状态显示错误信息与重试按钮', (tester) async {
    String? errorText = '章节加载失败';
    var retried = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return ReaderView(
              errorText: errorText,
              isLoading: false,
              battery: 100,
              eInkMode: false,
              renderConfig: ReaderRenderConfig(),
              selectionEnabled: false,
              pageTurnMode: PageTurnMode.none,
              pageCount: 0,
              controller: PageTurnController(),
              onLongPress: () {},
              onRetry: () {
                retried++;
                setState(() => errorText = null);
              },
              onTapUp: (_) {},
              getPageData: (_) => (
                content: '',
                header: '',
                footer: '',
                isFirstPage: true,
                isLoading: false,
              ),
            );
          },
        ),
      ),
    );
    expect(find.text('章节加载失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(retried, 1);
    expect(find.text('章节加载失败'), findsNothing);
  });
}

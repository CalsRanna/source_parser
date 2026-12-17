import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:wick/database/book_service.dart';
import 'package:wick/database/chapter_service.dart';
import 'package:wick/database/service.dart';
import 'package:wick/model/book_entity.dart';
import 'package:wick/model/chapter_entity.dart';
import 'package:wick/page/home/bookshelf_view/bookshelf_view_model.dart';
import 'package:wick/page/information/information_view_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('wick_book_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    await DatabaseService.instance.ensureInitialized();
    await GetIt.instance.reset();
    GetIt.instance.registerSingleton<BookshelfViewModel>(BookshelfViewModel());
  });

  tearDown(() async {
    await GetIt.instance.reset();
    await DatabaseService.instance.laconic.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('同名书按书源区分，章节绑定到各自书籍 id', () async {
    final bookService = BookService();
    final chapterService = ChapterService();

    final first = BookEntity()
      ..name = '同名书'
      ..author = '作者'
      ..sourceId = 4
      ..url = 'http://a.com/book/1';
    final second = BookEntity()
      ..name = '同名书'
      ..author = '作者'
      ..sourceId = 5
      ..url = 'https://b.com/52/';

    final firstId = await bookService.addBook(first);
    final secondId = await bookService.addBook(second);
    expect(firstId, isNot(secondId));

    final foundSecond = await bookService.findBook(second);
    expect(foundSecond?.id, secondId);
    final foundFirst = await bookService.findBook(first);
    expect(foundFirst?.id, firstId);

    await chapterService.replaceChapters(secondId, [
      ChapterEntity()
        ..name = '第1章'
        ..url = 'https://b.com/52/1.html'
        ..bookId = secondId,
    ]);
    expect(await chapterService.getChapters(secondId), hasLength(1));
    expect(await chapterService.getChapters(firstId), isEmpty);
  });

  test('详情页加入书架时同名不同源的书不会串章节', () async {
    final firstVm = InformationViewModel();
    firstVm.book.value = BookEntity()
      ..name = '同名书'
      ..sourceId = 4
      ..url = 'http://a.com/book/1';
    firstVm.chapters.value = [
      ChapterEntity()
        ..name = 'A书第1章'
        ..url = 'http://a.com/post/1.html',
    ];
    await firstVm.changeIsInShelf(firstVm.book.value);
    expect(firstVm.book.value.id, greaterThan(0));
    final firstId = firstVm.book.value.id;

    final secondVm = InformationViewModel();
    secondVm.book.value = BookEntity()
      ..name = '同名书'
      ..sourceId = 5
      ..url = 'https://b.com/52/';
    secondVm.chapters.value = [
      ChapterEntity()
        ..name = 'B书第1章'
        ..url = 'https://b.com/52/1.html',
    ];
    await secondVm.changeIsInShelf(secondVm.book.value);
    final secondId = secondVm.book.value.id;
    expect(secondId, isNot(firstId));

    final firstChapters = await ChapterService().getChapters(firstId);
    final secondChapters = await ChapterService().getChapters(secondId);
    expect(firstChapters.single.url, 'http://a.com/post/1.html');
    expect(secondChapters.single.url, 'https://b.com/52/1.html');
  });
}

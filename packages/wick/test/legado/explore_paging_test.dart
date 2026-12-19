import 'package:flutter_test/flutter_test.dart';
import 'package:wick/model/explore.dart';
import 'package:wick/page/explore_list_view_model.dart';
import 'package:wick/schema/book.dart';

void main() {
  group('exploreUrlSupportsPaging', () {
    test('识别 {{page}} 表达式与 <1,2> 模板', () {
      expect(exploreUrlSupportsPaging('/sort/{{page}}/'), isTrue);
      expect(
        exploreUrlSupportsPaging('/sort/{{page==1?"":"index_"+page}}/'),
        isTrue,
      );
      expect(exploreUrlSupportsPaging('/list/<1,2,3>.html'), isTrue);
    });

    test('无页码占位符时返回 false', () {
      expect(exploreUrlSupportsPaging(''), isFalse);
      expect(exploreUrlSupportsPaging('/rank/'), isFalse);
      expect(exploreUrlSupportsPaging('/search?key={{key}}'), isFalse);
    });
  });

  group('applyExplorePage', () {
    test('替换 page、page-1、page+1 与 searchPage', () {
      expect(applyExplorePage('/sort/{{page}}/', 3), '/sort/3/');
      expect(applyExplorePage('/sort/{{page-1}}/', 3), '/sort/2/');
      expect(applyExplorePage('/sort/{{page+1}}/', 3), '/sort/4/');
      expect(applyExplorePage('/sort/{{searchPage}}/', 3), '/sort/3/');
    });

    test('未匹配的表达式保持原样', () {
      expect(applyExplorePage('/sort/{{key}}/', 3), '/sort/{{key}}/');
      expect(applyExplorePage('/rank/', 3), '/rank/');
    });

    test('替换 <1,2,3> 模板并按最大页码钳制', () {
      expect(applyExplorePage('/list/<,index_2.html>', 1), '/list/');
      expect(
        applyExplorePage('/list/<,index_2.html>', 2),
        '/list/index_2.html',
      );
      expect(applyExplorePage('/list/<a,b,c>', 5), '/list/c');
    });
  });

  group('assignExploreLayouts', () {
    test('首个非空分类为 banner，其后 card / grid 交替', () {
      final results = [
        _result('空分类', const []),
        _result('榜单', [_book('书一', 'https://example.com/1')]),
        _result('推荐', [_book('书二', 'https://example.com/2')]),
        _result('分类三', [_book('书三', 'https://example.com/3')]),
        _result('分类四', [_book('书四', 'https://example.com/4')]),
      ];
      assignExploreLayouts(results);
      expect(results.map((r) => r.layout).toList(), [
        'grid', // 空分类保持原布局
        'banner',
        'card',
        'grid',
        'card',
      ]);
    });
  });

  group('ExploreListViewModel', () {
    test('可翻页分类按页追加并去重', () async {
      final requests = <int>[];
      final viewModel = ExploreListViewModel();
      viewModel.init(
        books: [_book('书一', 'https://example.com/1')],
        categoryKey: '/sort/{{page}}/',
        loader: (key, page) async {
          requests.add(page);
          if (page == 2) {
            return [
              _book('书一', 'https://example.com/1'),
              _book('书二', 'https://example.com/2'),
            ];
          }
          if (page == 3) {
            return [_book('书三', 'https://example.com/3')];
          }
          return const [];
        },
      );
      expect(viewModel.hasMore.value, isTrue);

      expect(await viewModel.loadMore(), isTrue);
      expect(viewModel.currentPage, 2);
      expect(viewModel.books.value.map((book) => book.name).toList(), [
        '书一',
        '书二',
      ]);

      expect(await viewModel.loadMore(), isTrue);
      expect(viewModel.currentPage, 3);
      expect(viewModel.books.value.map((book) => book.name).toList(), [
        '书一',
        '书二',
        '书三',
      ]);
      expect(requests, [2, 3]);
    });

    test('没有新书时停止翻页', () async {
      var calls = 0;
      final viewModel = ExploreListViewModel();
      viewModel.init(
        books: [_book('书一', 'https://example.com/1')],
        categoryKey: '/sort/{{page}}/',
        loader: (key, page) async {
          calls++;
          return [_book('书一', 'https://example.com/1')];
        },
      );
      expect(await viewModel.loadMore(), isFalse);
      expect(viewModel.hasMore.value, isFalse);
      expect(await viewModel.loadMore(), isFalse);
      expect(calls, 1);
    });

    test('不可翻页分类不发请求', () async {
      var calls = 0;
      final viewModel = ExploreListViewModel();
      viewModel.init(
        books: [_book('书一', 'https://example.com/1')],
        categoryKey: '/rank/',
        loader: (key, page) async {
          calls++;
          return const [];
        },
      );
      expect(viewModel.hasMore.value, isFalse);
      expect(await viewModel.loadMore(), isFalse);
      expect(calls, 0);
    });

    test('reload 重新加载第一页并重置页码', () async {
      final viewModel = ExploreListViewModel();
      viewModel.init(
        books: [_book('书一', 'https://example.com/1')],
        categoryKey: '/sort/{{page}}/',
        loader: (key, page) async {
          if (page == 1) return [_book('新书', 'https://example.com/9')];
          return [_book('书二', 'https://example.com/2')];
        },
      );
      await viewModel.loadMore();
      expect(viewModel.currentPage, 2);

      expect(await viewModel.reload(), isTrue);
      expect(viewModel.currentPage, 1);
      expect(viewModel.books.value.map((book) => book.name).toList(), ['新书']);
      expect(viewModel.hasMore.value, isTrue);
    });
  });
}

Book _book(String name, String url) {
  return Book()
    ..name = name
    ..url = url;
}

ExploreResult _result(String title, List<Book> books) {
  return ExploreResult(title: title, books: books, layout: 'grid');
}

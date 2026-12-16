import 'package:flutter_test/flutter_test.dart';
import 'package:source_parser/legado/rule/analyze_rule.dart';
import 'package:source_parser/legado/rule/expression_js_runtime.dart';
import 'package:source_parser/legado/rule/js_runtime.dart';
import 'package:source_parser/legado/rule/rule_analyzer.dart';

void main() {
  group('RuleAnalyzer', () {
    test('按 && 切分且不切分选择器内的内容', () {
      final analyzer = RuleAnalyzer('class.a[title="x&&y"]&&tag.b');
      final rules = analyzer.splitRule(['&&', '||', '%%']);
      expect(rules, ['class.a[title="x&&y"]', 'tag.b']);
      expect(analyzer.elementsType, '&&');
    });

    test('JSONPath 过滤条件中的 && 不被切分', () {
      final analyzer = RuleAnalyzer(
        r"$.list[?(@.a=='1' && @.b=='2')]||$.other",
        code: true,
      );
      final rules = analyzer.splitRule(['&&', '||']);
      expect(rules, [r"$.list[?(@.a=='1' && @.b=='2')]", r'$.other']);
      expect(analyzer.elementsType, '||');
    });

    test('引号内的分隔符不被切分', () {
      final analyzer = RuleAnalyzer('class.a||tag.b');
      final rules = analyzer.splitRule(['&&', '||', '%%']);
      expect(rules, ['class.a', 'tag.b']);
      expect(analyzer.elementsType, '||');
    });

    test('trim 去掉前导 @ 与空白', () {
      final analyzer = RuleAnalyzer(' @ @ tag.a@text')..trim();
      final rules = analyzer.splitRule(['@']);
      expect(rules, ['tag.a', 'text']);
    });

    test(r'innerRule 替换 {$.rule}', () {
      final analyzer = RuleAnalyzer(r'$.a-{$.b}-{$.c.name}');
      final replaced = analyzer.innerRule(
        r'{$.',
        fr: (inner) => '[$inner]',
      );
      expect(replaced, r'$.a-[$.b]-[$.c.name]');
    });
  });

  group('默认（JSOUP）模式', () {
    final rule = AnalyzeRule(content: _html);

    test('多级选择提取列表', () {
      expect(
        rule.getStringList('class.result-item@tag.h3@tag.a@text'),
        ['遮天 & 后传', '完美世界'],
      );
    });

    test('getString 多结果以换行连接', () {
      expect(
        rule.getString('class.result-item@tag.h3@tag.a@text'),
        '遮天 & 后传\n完美世界',
      );
    });

    test('提取属性', () {
      expect(
        rule.getStringList('class.result-item@tag.h3@tag.a@href'),
        ['/book/1001', '/book/1002'],
      );
      expect(
        rule.getStringList('tag.a@href'),
        [
          '/book/1001',
          '/book/1001/latest',
          '/book/1002',
          '/book/1002/latest',
          '/chapter/1',
          '/chapter/2',
          '/chapter/3',
        ],
      );
    });

    test('text / ownText / html / all', () {
      expect(rule.getString('class.inline@text'), '前中后');
      expect(rule.getString('class.inline@ownText'), '前后');
      expect(
        rule.getString('tag.h3@tag.a@html'),
        '<a href="/book/1001">遮天 & 后传</a>'
        '<a href="/book/1002">完美世界</a>',
      );
      expect(
        rule.getString('tag.h3@tag.a@all'),
        '<a href="/book/1001">遮天 & 后传</a>'
        '<a href="/book/1002">完美世界</a>',
      );
    });

    test('html 模式移除 script 与 style', () {
      final html = rule.getString('id.content@html');
      expect(html, contains('<br>'));
      expect(html, isNot(contains('script')));
      expect(html, isNot(contains('style')));
    });

    test('text 模式规范空白与 br', () {
      expect(rule.getString('id.content@text'), '第一段 第二段 内容');
    });

    test('@css: 选择器', () {
      expect(
        rule.getStringList('@css:.result-item .book-name a@href'),
        ['/book/1001', '/book/1002'],
      );
      expect(
        rule.getStringList('@css:.result-item .book-name a@text'),
        ['遮天 & 后传', '完美世界'],
      );
    });

    test('索引选择：正数、负数、排除、列表与区间', () {
      expect(rule.getString('id.toc@tag.li.0@text'), '第一章 开端');
      expect(rule.getString('id.toc@tag.li.-1@text'), '第三章 高潮');
      expect(
        rule.getStringList('id.toc@tag.li!0@text'),
        ['第二章 发展', '第三章 高潮'],
      );
      expect(
        rule.getStringList('id.toc@tag.li[1, 2]@text'),
        ['第二章 发展', '第三章 高潮'],
      );
      expect(
        rule.getStringList('id.toc@tag.li[0:1]@text'),
        ['第一章 开端', '第二章 发展'],
      );
      expect(
        rule.getStringList('id.toc@tag.li[0:2]@text'),
        ['第一章 开端', '第二章 发展', '第三章 高潮'],
      );
      expect(rule.getString('id.toc@tag.li[-1]@text'), '第三章 高潮');
      expect(
        rule.getStringList('id.toc@tag.li[!0]@text'),
        ['第二章 发展', '第三章 高潮'],
      );
    });

    test('组合规则 && || %%', () {
      expect(
        rule.getString(
          'id.toc@tag.li.0@tag.a@text&&id.toc@tag.li.1@tag.a@text',
        ),
        '第一章 开端\n第二章 发展',
      );
      expect(
        rule.getString('class.missing@tag.a@text||id.toc@tag.li.0@tag.a@text'),
        '第一章 开端',
      );
      expect(
        rule.getStringList(
          'id.toc@tag.li.0@text&&id.toc@tag.li.1@text',
        ),
        ['第一章 开端', '第二章 发展'],
      );
      expect(
        rule.getStringList(
          'id.toc@tag.li[0, 2]@text||id.toc@tag.li.1@text',
        ),
        ['第一章 开端', '第三章 高潮'],
      );
    });

    test('对节点内容应用子规则', () {
      final items = rule.getElements('class.result-item');
      expect(items, hasLength(2));
      expect(rule.getString('tag.h3@tag.a@text', content: items[0]), '遮天 & 后传');
      expect(rule.getString('class.latest@href', content: items[1]),
          '/book/1002/latest');
    });

    test('isUrl 相对地址补全', () {
      final urlRule = AnalyzeRule(
        content: _html,
        baseUrl: 'https://example.com/search/list?q=1',
      );
      expect(
        urlRule.getString('class.result-item@tag.a@href', isUrl: true),
        'https://example.com/book/1001',
      );
      expect(
        urlRule.getStringList('class.result-item@tag.h3@tag.a@href',
            isUrl: true),
        ['https://example.com/book/1001', 'https://example.com/book/1002'],
      );
    });
  });

  group('XPath 模式', () {
    final rule = AnalyzeRule(content: _html);

    test('@xpath: 前缀提取属性与文本', () {
      expect(
        rule.getStringList(
          r'@xpath://div[@class="result-item"]//h3/a/@href',
        ),
        ['/book/1001', '/book/1002'],
      );
      expect(
        rule.getStringList('@xpath://ul[@id="toc"]/li/a/text()'),
        ['第一章 开端', '第二章 发展', '第三章 高潮'],
      );
    });

    test('/ 开头自动识别为 XPath', () {
      expect(
        rule.getStringList('//ul[@id="toc"]/li/a/@href'),
        ['/chapter/1', '/chapter/2', '/chapter/3'],
      );
    });

    test('元素结果返回 outerHtml，并可继续用默认规则解析', () {
      final items = rule.getElements('//div[@class="result-item"]');
      expect(items, hasLength(2));
      expect(
        rule.getString('tag.h3@tag.a@text', content: items[0]),
        '遮天 & 后传',
      );
      expect(
        rule.getString('//h3/a/@href', content: items[1]),
        '/book/1002',
      );
    });

    test('|| 组合取首个非空结果', () {
      expect(
        rule.getString(
            '//div[@class="none"]/text()||//ul[@id="toc"]/li[1]/a/text()'),
        '第一章 开端',
      );
    });
  });

  group('JSON 模式', () {
    final rule = AnalyzeRule(content: _json);

    test('自动识别 JSON 内容并解析字段', () {
      expect(rule.getString(r'$.data.title'), '测试小说');
      expect(rule.getStringList(r'$.data.tags[*]'), ['玄幻', '热血']);
    });

    test('@json: 前缀与列表', () {
      expect(rule.getString(r'@json:$.data.list[0].author'), '作者甲');
      expect(
        rule.getStringList(r'$.data.list[*].name'),
        ['书一', '书二'],
      );
      expect(
        rule.getStringList(r'$.data.list[*].id'),
        ['1', '2'],
      );
    });

    test('&& 组合字段', () {
      expect(
        rule.getString(r'$.data.title&&$.data.list[0].name'),
        '测试小说\n书一',
      );
      expect(
        rule.getString(r'$.missing||$.data.title'),
        '测试小说',
      );
    });

    test(r'内嵌 {$.rule} 规则', () {
      expect(
        rule.getString(r'{$.data.list[0].name}-{$.data.title}'),
        '书一-测试小说',
      );
    });

    test('getElements 返回列表对象', () {
      final list = rule.getElements(r'$.data.list');
      expect(list, hasLength(2));
      expect((list[0] as Map)['name'], '书一');
      expect(rule.getString(r'$.name', content: list[1]), '书二');
      expect(rule.getString('name', content: list[0] as Map), '书一');
    });

    test('getStringList 对 Map 内容按键取值', () {
      final list = rule.getElements(r'$.data.list');
      expect(
        rule.getStringList('name', content: list[0] as Map),
        ['书一'],
      );
    });
  });

  group('正则替换 ##', () {
    final rule = AnalyzeRule(content: _html);

    test('删除前缀', () {
      expect(rule.getString('class.name@text##^【.*?】##'), '遮天');
    });

    test(r'捕获组引用 $1', () {
      expect(
        rule.getStringList(r'class.book-name@tag.a@href##/book/(\d+)##$1'),
        ['1001', '1002'],
      );
    });

    test('四段写法取首个匹配并替换', () {
      expect(
        rule.getString(r'class.name@text##【(.*?)】##$1##'),
        '最新章节',
      );
    });

    test('仅替换规则时直接作用于原内容', () {
      final textRule = AnalyzeRule(content: '旧内容');
      expect(textRule.getString('##旧##新'), '新内容');
    });

    test('与组合规则、属性配合', () {
      expect(
        rule.getStringList('class.result-item@class.latest@href##^/##'),
        ['book/1001/latest', 'book/1002/latest'],
      );
    });
  });

  group('{{}} 表达式、@put/@get 与 JS 钩子', () {
    test('{{page}} 与算术表达式', () {
      final rule = AnalyzeRule(
        content: '',
        context: {'page': '2'},
      );
      expect(rule.getString('{{page}}'), '2');
      expect(rule.getString('{{page-1}}'), '1');
      expect(rule.getString('{{(page-1)*20}}'), '20');
    });

    test('字符串拼接、三元与 Math', () {
      final rule = AnalyzeRule(
        content: '',
        jsBindings: {'key': '遮天'},
        context: {'page': '1'},
      );
      expect(rule.getString("{{key+' 搜索'}}"), '遮天 搜索');
      expect(rule.getString("{{page > 1 ? 'hot' : 'new'}}"), 'new');
      expect(rule.getString('{{Math.floor(3.7)}}'), '3');
      expect(rule.getString('{{Math.max(2, 5, 3)}}'), '5');
      expect(rule.getString("{{parseInt('12px') + 1}}"), '13');
      expect(rule.getString("{{String(123) + 'abc'}}"), '123abc');
    });

    test('{{}} 嵌入 URL 模板', () {
      final rule = AnalyzeRule(content: '', context: {'page': '3'});
      expect(
        rule.getString('/search?page={{page}}&size={{page*10}}'),
        '/search?page=3&size=30',
      );
    });

    test('不支持的 JS 语句抛出 LegadoJsUnsupportedException', () {
      final rule = AnalyzeRule(content: '');
      expect(
        () => rule.getString('{{var x = 1; x}}'),
        throwsA(isA<LegadoJsUnsupportedException>()),
      );
    });

    test('未定义变量抛出 LegadoJsException', () {
      final rule = AnalyzeRule(content: '');
      expect(
        () => rule.getString('{{unknownVar}}'),
        throwsA(isA<LegadoJsException>()),
      );
    });

    test('@put 保存变量，@get 读取变量', () {
      final rule = AnalyzeRule(content: _html);
      expect(
        rule.getString('class.name@text@put:{"title":"class.name@text"}'),
        '【最新章节】遮天',
      );
      expect(rule.getString('@get:{title}'), '【最新章节】遮天');
      expect(rule.variables.get('title'), '【最新章节】遮天');
    });

    test('@put 与 @get 在同一规则中使用', () {
      final rule = AnalyzeRule(content: _html);
      expect(
        rule.getString(
          '@put:{"bookTitle":"class.name@text"}@get:{bookTitle}',
        ),
        '【最新章节】遮天',
      );
    });

    test('@put 规则值先于当前规则执行', () {
      final variables = LegadoVariableStore();
      final rule = AnalyzeRule(content: _html, variables: variables);
      rule.getString(
          'class.result-item@tag.h3@tag.a@text@put:{"n":"class.result-item@class.latest@text"}');
      expect(variables.get('n'), '最新章节：第一章\n最新章节：第二章');
    });

    test('@js: 使用注入的 JS 运行时并接收 result', () {
      final fake = _FakeJsRuntime();
      final rule = AnalyzeRule(content: _html, jsRuntime: fake);
      expect(rule.getString('class.name@text@js:prefix'), '>>【最新章节】遮天');
      expect(fake.calls, ['prefix']);
      expect(fake.bindings.first['result'], '【最新章节】遮天');
    });

    test('<js> 标签形式', () {
      final fake = _FakeJsRuntime();
      final rule = AnalyzeRule(content: _html, jsRuntime: fake);
      expect(rule.getString('class.inline@text<js>length</js>'), '3');
      expect(fake.calls, ['length']);
    });

    test('@js: 返回列表', () {
      final fake = _FakeJsRuntime();
      final rule = AnalyzeRule(content: _html, jsRuntime: fake);
      expect(
        rule.getStringList('class.name@text@js:split'),
        ['【最新章节】遮天'],
      );
    });

    test('@js: 返回对象列表并可直接读键', () {
      final fake = _FakeJsRuntime();
      final rule = AnalyzeRule(content: '', jsRuntime: fake);
      final items = rule.getElements('@js:items');
      expect(items, hasLength(2));
      expect(rule.getString('name', content: items[0]), 'A');
      expect(rule.getString('url', content: items[1]), '/b');
    });

    test('JS 绑定包含 src、baseUrl、result 与自定义变量', () {
      final fake = _FakeJsRuntime();
      final rule = AnalyzeRule(
        content: _html,
        baseUrl: 'https://example.com',
        jsRuntime: fake,
        jsBindings: {
          'source': {'name': '测试源'}
        },
        context: {'page': '4'},
      );
      rule.getString('class.name@text@js:prefix');
      final bindings = fake.bindings.last;
      expect(bindings['baseUrl'], 'https://example.com');
      expect(bindings['src'], _html);
      expect(bindings['page'], 4);
      expect(bindings['source'], {'name': '测试源'});
      expect(bindings['result'], '【最新章节】遮天');
    });
  });

  group('真实书源规则片段', () {
    test('搜索列表与详情字段', () {
      final listRule = AnalyzeRule(content: _html);
      final books = listRule.getElements('class.result-item');
      final results = books.map((book) {
        final rule = AnalyzeRule(content: _html);
        return {
          'name': rule.getString('tag.h3@tag.a@text', content: book),
          'author': rule.getString('class.author@text', content: book),
          'url': rule.getString('tag.h3@tag.a@href', content: book),
        };
      }).toList();
      expect(results, [
        {'name': '遮天 & 后传', 'author': '作者：辰东', 'url': '/book/1001'},
        {'name': '完美世界', 'author': '作者：辰东', 'url': '/book/1002'},
      ]);
    });

    test('目录规则与倒序处理', () {
      final rule = AnalyzeRule(content: _html);
      final chapters = rule.getElements('id.toc@tag.li');
      final names = chapters
          .map((c) => rule.getString('tag.a@text', content: c))
          .toList();
      expect(names, ['第一章 开端', '第二章 发展', '第三章 高潮']);
    });

    test('JSON API 搜索结果', () {
      final rule = AnalyzeRule(content: _json);
      final books = rule.getElements(r'$.data.list');
      expect(books, hasLength(2));
      final names =
          books.map((b) => rule.getString(r'$.name', content: b)).toList();
      expect(names, ['书一', '书二']);
    });
  });

  group('默认 CSS/Jsoup 选择器', () {
    final rule = AnalyzeRule(content: _selectorHtml);

    test('@css: 支持 Jsoup 扩展伪类', () {
      expect(
        rule.getStringList('@css:a#next:contains(下一页)@href'),
        ['/page/2'],
      );
      expect(
        rule.getStringList('@css:#toc li a:containsOwn(第二)@text'),
        ['第二章 发展'],
      );
      expect(
        rule.getStringList('@css:#toc li:matches(^第[一三]章.*) a@text'),
        ['第一章 开端', '第三章 高潮'],
      );
      expect(
        rule.getStringList('@css:.nav a:matchesWholeOwnText(目录)@href'),
        ['/n2'],
      );
      expect(
        rule.getStringList(
          '@css:.item:has(span:contains(都市)) p.title a@href',
        ),
        ['/2'],
      );
      expect(
        rule.getStringList('@css:#toc li:not(:first-child) a@text'),
        ['第二章 发展', '第三章 高潮'],
      );
      expect(rule.getString('@css:#toc li:eq(1) a@text'), '第二章 发展');
      expect(rule.getString('@css:#toc li:first-child a@text'), '第一章 开端');
      expect(rule.getString('@css:#toc li:last-of-type a@text'), '第三章 高潮');
      expect(rule.getString('@css:#toc li:nth-child(2) a@text'), '第二章 发展');
      expect(
        rule.getStringList(
          r'@css:.cat-link:has(>:last-child:matchesOwn(^分类$))@href',
        ),
        ['/cat'],
      );
    });

    test('@css: 支持中间伪类索引与组合规则', () {
      expect(
        rule.getStringList('@css:.tabs .tab-pane:eq(1) a@href'),
        ['/tab2'],
      );
      expect(rule.getString('@css:.entry p:eq(0) span:eq(1)@text'), 'B');
      expect(
        rule.getStringList('@css:.tabs .tab-pane:gt(0) a@text'),
        ['内容二'],
      );
      expect(
        rule.getStringList('@css:.tabs .tab-pane:lt(1) a@href'),
        ['/tab1'],
      );
      expect(
        rule.getStringList(
          '@css:.missing:contains(无) p@text||@css:#toc li:eq(1) a@text',
        ),
        ['第二章 发展'],
      );
    });

    test('默认模式无 @css 前缀时同样走 Jsoup 选择器', () {
      expect(
        rule.getStringList('.item:has(span:contains(都市)) p.title a@href'),
        ['/2'],
      );
      expect(
        rule.getStringList('div.item p.author a@text'),
        ['作者：甲', '作者：乙'],
      );
      expect(rule.getString('id.toc@li:eq(1) a@text'), '第二章 发展');
      expect(
        rule.getStringList('id.toc@li:nth-child(2) a@text'),
        ['第二章 发展'],
      );
      expect(
        rule.getStringList('@css:.item:has(> p.author) p.title a@href'),
        ['/1', '/2'],
      );
    });
  });

  group('LegadoExpressionJsRuntime', () {
    const runtime = LegadoExpressionJsRuntime();

    test('算术与优先级', () {
      expect(runtime.evaluate('1 + 2 * 3', const {}), 7);
      expect(runtime.evaluate('(1 + 2) * 3', const {}), 9);
      expect(runtime.evaluate('10 / 4', const {}), 2.5);
      expect(runtime.evaluate('-3 + 5', const {}), 2);
    });

    test('字符串拼接与比较', () {
      expect(runtime.evaluate("'a' + 1", const {}), 'a1');
      expect(runtime.evaluate('1 == 1', const {}), isTrue);
      expect(runtime.evaluate("'1' == 1", const {}), isTrue);
      expect(runtime.evaluate("'1' === 1", const {}), isFalse);
      expect(runtime.evaluate('2 < 3 && 4 >= 4', const {}), isTrue);
    });

    test('逻辑短路与三元', () {
      expect(runtime.evaluate("'' || 'fallback'", const {}), 'fallback');
      expect(runtime.evaluate("'a' && 'b'", const {}), 'b');
      expect(runtime.evaluate("1 > 2 ? 'x' : 'y'", const {}), 'y');
    });

    test('绑定变量与方法调用', () {
      expect(runtime.evaluate('page * 20', {'page': 3}), 60);
      expect(runtime.evaluate("'abc'.toUpperCase()", const {}), 'ABC');
      expect(runtime.evaluate("key.trim()", {'key': ' 遮天 '}), '遮天');
      expect(runtime.evaluate('Math.ceil(2.1)', const {}), 3);
      expect(runtime.evaluate('Math.abs(-5)', const {}), 5);
    });

    test('语句脚本抛出不支持异常', () {
      expect(
        () => runtime.evaluate('var x = 1; x + 1', const {}),
        throwsA(isA<LegadoJsUnsupportedException>()),
      );
    });

    test('默认中文日志与错误', () {
      expect(() => runtime.evaluate('notDeclared', const {}),
          throwsA(isA<LegadoJsException>()));
    });
  });
}

const _html = '''
<!DOCTYPE html>
<html>
<body>
<div class="result-list">
  <div class="result-item">
    <h3 class="book-name"><a href="/book/1001">遮天 &amp; 后传</a></h3>
    <p class="author">作者：辰东</p>
    <span class="tag">玄幻</span>
    <a class="latest" href="/book/1001/latest">最新章节：第一章</a>
  </div>
  <div class="result-item">
    <h3 class="book-name"><a href="/book/1002">完美世界</a></h3>
    <p class="author">作者：辰东</p>
    <span class="tag">玄幻</span>
    <a class="latest" href="/book/1002/latest">最新章节：第二章</a>
  </div>
</div>
<ul id="toc">
  <li><a href="/chapter/1">第一章 开端</a></li>
  <li><a href="/chapter/2">第二章 发展</a></li>
  <li><a href="/chapter/3">第三章 高潮</a></li>
</ul>
<div id="content">第一段<br>第二段&nbsp;内容<script>var a=1;</script><style>.x{}</style></div>
<div class="inline">前<span>中</span>后</div>
<p class="name">【最新章节】遮天</p>
</body>
</html>
''';

const _selectorHtml = '''
<!DOCTYPE html>
<html>
<body>
<div class="list">
  <div class="item" data-id="1">
    <p class="title"><a href="/1">第一本</a></p>
    <p class="author"><a href="/a1">作者：甲</a></p>
    <span class="tag">分类：玄幻</span>
  </div>
  <div class="item" data-id="2">
    <p class="title"><a href="/2">第二本</a></p>
    <p class="author"><a href="/a2">作者：乙</a></p>
    <span class="tag">分类：都市</span>
  </div>
</div>
<div class="tabs">
  <div class="tab-pane"><a href="/tab1">内容一</a></div>
  <div class="tab-pane"><a href="/tab2">内容二</a></div>
</div>
<div class="entry">
  <p><span>A</span><span>B</span></p>
  <p><span>C</span></p>
</div>
<ul id="toc">
  <li><a href="/chapter/1">第一章 开端</a></li>
  <li><a href="/chapter/2">第二章 发展</a></li>
  <li><a href="/chapter/3">第三章 高潮</a></li>
</ul>
<a id="next" href="/page/2">下一页</a>
<div class="nav">
  <a href="/n1">首页</a>
  <a href="/n2">目录</a>
</div>
<a class="cat-link" href="/cat"><i>玄幻</i><b>分类</b></a>
</body>
</html>
''';

const _json = '''
{
  "code": 0,
  "data": {
    "title": "测试小说",
    "tags": ["玄幻", "热血"],
    "list": [
      {"id": 1, "name": "书一", "author": "作者甲"},
      {"id": 2, "name": "书二", "author": "作者乙"}
    ]
  }
}
''';

class _FakeJsRuntime implements LegadoJsRuntime {
  final List<String> calls = [];
  final List<Map<String, Object?>> bindings = [];

  @override
  Object? evaluate(String script, Map<String, Object?> bindings) {
    calls.add(script);
    this.bindings.add(Map.of(bindings));
    final result = bindings['result'];
    switch (script.trim()) {
      case 'prefix':
        return '>>$result';
      case 'length':
        return result.toString().length;
      case 'split':
        if (result is List) return result;
        return result.toString().split(',');
      case 'items':
        return [
          {'name': 'A', 'url': '/a'},
          {'name': 'B', 'url': '/b'},
        ];
      default:
        return result;
    }
  }
}

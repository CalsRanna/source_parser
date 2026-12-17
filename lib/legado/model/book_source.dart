bool _asBool(Object? value, {bool defaultValue = false}) {
  if (value == null) return defaultValue;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return defaultValue;
}

int _asInt(Object? value, {int defaultValue = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? defaultValue;
  return defaultValue;
}

String _asString(Object? value) {
  if (value == null) return '';
  return value.toString();
}

class LegadoBookInfoRule extends LegadoRule {
  LegadoBookInfoRule([super.fields]);

  factory LegadoBookInfoRule.fromJson(Object? json) {
    return LegadoBookInfoRule(
      json is Map ? json.cast<String, dynamic>() : null,
    );
  }

  String get author => this['author'];
  String get canReName => this['canReName'];
  String get coverUrl => this['coverUrl'];
  String get downloadUrls => this['downloadUrls'];
  String get init => this['init'];
  String get intro => this['intro'];
  String get kind => this['kind'];
  String get lastChapter => this['lastChapter'];
  String get name => this['name'];
  String get tocUrl => this['tocUrl'];
  String get wordCount => this['wordCount'];
}

/// 阅读3（Legado）书源模型。
///
/// 字段语义与 Legado 的 `BookSource.kt` / `*Rule.kt` 保持一致。未识别的字段会
/// 保存在 [extra] 中，保证导入后再导出时不丢失数据。
class LegadoBookSource {
  static const _knownKeys = {
    'bookSourceUrl',
    'bookSourceName',
    'bookSourceGroup',
    'bookSourceType',
    'bookSourceComment',
    'customOrder',
    'enabled',
    'enabledExplore',
    'enabledCookieJar',
    'weight',
    'lastUpdateTime',
    'respondTime',
    'exploreUrl',
    'searchUrl',
    'header',
    'loginUrl',
    'loginUi',
    'loginCheckJs',
    'coverDecodeJs',
    'bookUrlPattern',
    'jsLib',
    'variableComment',
    'concurrentRate',
    'ruleSearch',
    'ruleExplore',
    'ruleBookInfo',
    'ruleToc',
    'ruleContent',
  };
  String bookSourceUrl;
  String bookSourceName;
  String bookSourceGroup;
  int bookSourceType;
  String bookSourceComment;
  int customOrder;
  bool enabled;
  bool enabledExplore;
  bool enabledCookieJar;
  int weight;
  int lastUpdateTime;
  int respondTime;
  String exploreUrl;
  String searchUrl;
  String header;
  String loginUrl;
  String loginUi;
  String loginCheckJs;
  String coverDecodeJs;
  String bookUrlPattern;
  String jsLib;
  String variableComment;
  String concurrentRate;
  LegadoSearchRule ruleSearch;
  LegadoExploreRule ruleExplore;
  LegadoBookInfoRule ruleBookInfo;
  LegadoTocRule ruleToc;
  LegadoContentRule ruleContent;

  final Map<String, dynamic> extra;

  LegadoBookSource({
    this.bookSourceUrl = '',
    this.bookSourceName = '',
    this.bookSourceGroup = '',
    this.bookSourceType = 0,
    this.bookSourceComment = '',
    this.customOrder = 0,
    this.enabled = true,
    this.enabledExplore = false,
    this.enabledCookieJar = true,
    this.weight = 0,
    this.lastUpdateTime = 0,
    this.respondTime = 180000,
    this.exploreUrl = '',
    this.searchUrl = '',
    this.header = '',
    this.loginUrl = '',
    this.loginUi = '',
    this.loginCheckJs = '',
    this.coverDecodeJs = '',
    this.bookUrlPattern = '',
    this.jsLib = '',
    this.variableComment = '',
    this.concurrentRate = '',
    LegadoSearchRule? ruleSearch,
    LegadoExploreRule? ruleExplore,
    LegadoBookInfoRule? ruleBookInfo,
    LegadoTocRule? ruleToc,
    LegadoContentRule? ruleContent,
    Map<String, dynamic>? extra,
  })  : ruleSearch = ruleSearch ?? LegadoSearchRule(),
        ruleExplore = ruleExplore ?? LegadoExploreRule(),
        ruleBookInfo = ruleBookInfo ?? LegadoBookInfoRule(),
        ruleToc = ruleToc ?? LegadoTocRule(),
        ruleContent = ruleContent ?? LegadoContentRule(),
        extra = Map<String, dynamic>.from(extra ?? const {});

  factory LegadoBookSource.fromJson(Map<String, dynamic> json) {
    final extra = <String, dynamic>{};
    for (final entry in json.entries) {
      if (!_knownKeys.contains(entry.key)) {
        extra[entry.key] = entry.value;
      }
    }
    return LegadoBookSource(
      bookSourceUrl: _asString(json['bookSourceUrl']),
      bookSourceName: _asString(json['bookSourceName']),
      bookSourceGroup: _asString(json['bookSourceGroup']),
      bookSourceType: _asInt(json['bookSourceType']),
      bookSourceComment: _asString(json['bookSourceComment']),
      customOrder: _asInt(json['customOrder']),
      enabled: _asBool(json['enabled'], defaultValue: true),
      enabledExplore: _asBool(json['enabledExplore']),
      enabledCookieJar: _asBool(json['enabledCookieJar'], defaultValue: true),
      weight: _asInt(json['weight']),
      lastUpdateTime: _asInt(json['lastUpdateTime']),
      respondTime: _asInt(json['respondTime'], defaultValue: 180000),
      exploreUrl: _asString(json['exploreUrl']),
      searchUrl: _asString(json['searchUrl']),
      header: _asString(json['header']),
      loginUrl: _asString(json['loginUrl']),
      loginUi: _asString(json['loginUi']),
      loginCheckJs: _asString(json['loginCheckJs']),
      coverDecodeJs: _asString(json['coverDecodeJs']),
      bookUrlPattern: _asString(json['bookUrlPattern']),
      jsLib: _asString(json['jsLib']),
      variableComment: _asString(json['variableComment']),
      concurrentRate: _asString(json['concurrentRate']),
      ruleSearch: LegadoSearchRule.fromJson(json['ruleSearch']),
      ruleExplore: LegadoExploreRule.fromJson(json['ruleExplore']),
      ruleBookInfo: LegadoBookInfoRule.fromJson(json['ruleBookInfo']),
      ruleToc: LegadoTocRule.fromJson(json['ruleToc']),
      ruleContent: LegadoContentRule.fromJson(json['ruleContent']),
      extra: extra,
    );
  }

  /// 校验/调试搜索使用的关键字。
  ///
  /// 与 Legado 的 `BookSource.getCheckKeyword` 保持一致：`ruleSearch.checkKeyWord`
  /// 非空且不包含 `http`、`::`、`++`、`--` 时优先使用，否则回退到 [defaultKeyword]。
  String getCheckKeyword(String defaultKeyword) {
    final keyword = ruleSearch.checkKeyWord;
    if (keyword.trim().isNotEmpty &&
        !keyword.contains('http') &&
        !keyword.contains('::') &&
        !keyword.contains('++') &&
        !keyword.contains('--')) {
      return keyword;
    }
    return defaultKeyword;
  }

  Map<String, dynamic> toJson() {
    return {
      ...extra,
      'bookSourceUrl': bookSourceUrl,
      'bookSourceName': bookSourceName,
      'bookSourceGroup': bookSourceGroup,
      'bookSourceType': bookSourceType,
      'bookSourceComment': bookSourceComment,
      'customOrder': customOrder,
      'enabled': enabled,
      'enabledExplore': enabledExplore,
      'enabledCookieJar': enabledCookieJar,
      'weight': weight,
      'lastUpdateTime': lastUpdateTime,
      'respondTime': respondTime,
      'exploreUrl': exploreUrl,
      'searchUrl': searchUrl,
      'header': header,
      'loginUrl': loginUrl,
      'loginUi': loginUi,
      'loginCheckJs': loginCheckJs,
      'coverDecodeJs': coverDecodeJs,
      'bookUrlPattern': bookUrlPattern,
      'jsLib': jsLib,
      'variableComment': variableComment,
      'concurrentRate': concurrentRate,
      'ruleSearch': ruleSearch.toJson(),
      'ruleExplore': ruleExplore.toJson(),
      'ruleBookInfo': ruleBookInfo.toJson(),
      'ruleToc': ruleToc.toJson(),
      'ruleContent': ruleContent.toJson(),
    };
  }
}

class LegadoContentRule extends LegadoRule {
  LegadoContentRule([super.fields]);

  factory LegadoContentRule.fromJson(Object? json) {
    return LegadoContentRule(json is Map ? json.cast<String, dynamic>() : null);
  }

  String get callBackJs => this['callBackJs'];
  String get content => this['content'];
  String get imageDecode => this['imageDecode'];
  String get imageStyle => this['imageStyle'];
  String get nextContentUrl => this['nextContentUrl'];
  String get payAction => this['payAction'];
  String get replaceRegex => this['replaceRegex'];
  String get sourceRegex => this['sourceRegex'];
  String get title => this['title'];
  String get webJs => this['webJs'];
}

class LegadoExploreRule extends LegadoRule {
  LegadoExploreRule([super.fields]);

  factory LegadoExploreRule.fromJson(Object? json) {
    return LegadoExploreRule(json is Map ? json.cast<String, dynamic>() : null);
  }

  String get author => this['author'];
  String get bookList => this['bookList'];
  String get bookUrl => this['bookUrl'];
  String get coverUrl => this['coverUrl'];
  String get intro => this['intro'];
  String get kind => this['kind'];
  String get lastChapter => this['lastChapter'];
  String get name => this['name'];
  String get wordCount => this['wordCount'];
}

/// Legado 规则对象的通用基类，内部保留原始字段以免丢失未知规则项。
class LegadoRule {
  final Map<String, dynamic> fields;

  LegadoRule([Map<String, dynamic>? fields])
      : fields = Map<String, dynamic>.from(fields ?? const {});

  factory LegadoRule.fromJson(Object? json) {
    if (json is Map) {
      return LegadoRule(json.cast<String, dynamic>());
    }
    return LegadoRule();
  }

  bool get isEmpty => fields.values.every((value) => _asString(value).isEmpty);

  String operator [](String key) {
    final value = fields[key];
    return value == null ? '' : value.toString();
  }

  void operator []=(String key, String value) {
    fields[key] = value;
  }

  Map<String, dynamic> toJson() => Map<String, dynamic>.from(fields);
}

class LegadoSearchRule extends LegadoRule {
  LegadoSearchRule([super.fields]);

  factory LegadoSearchRule.fromJson(Object? json) {
    return LegadoSearchRule(json is Map ? json.cast<String, dynamic>() : null);
  }

  String get author => this['author'];
  String get bookList => this['bookList'];
  String get bookUrl => this['bookUrl'];
  String get checkKeyWord => this['checkKeyWord'];
  String get coverUrl => this['coverUrl'];
  String get intro => this['intro'];
  String get kind => this['kind'];
  String get lastChapter => this['lastChapter'];
  String get name => this['name'];
  String get wordCount => this['wordCount'];
}

class LegadoTocRule extends LegadoRule {
  LegadoTocRule([super.fields]);

  factory LegadoTocRule.fromJson(Object? json) {
    return LegadoTocRule(json is Map ? json.cast<String, dynamic>() : null);
  }

  String get chapterList => this['chapterList'];
  String get chapterName => this['chapterName'];
  String get chapterUrl => this['chapterUrl'];
  String get formatJs => this['formatJs'];
  String get isPay => this['isPay'];
  String get isVip => this['isVip'];
  String get isVolume => this['isVolume'];
  String get nextTocUrl => this['nextTocUrl'];
  String get preUpdateJs => this['preUpdateJs'];
  String get updateTime => this['updateTime'];
}

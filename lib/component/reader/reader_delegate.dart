import 'dart:typed_data';

/// 图片章节中的单张图片。
class ReaderImage {
  /// 图片原始展示地址（不带请求选项）。
  final String url;

  /// 图片请求地址（可能携带 `,{...}` 请求选项）。
  final String requestUrl;

  const ReaderImage({
    required this.url,
    String? requestUrl,
  }) : requestUrl = requestUrl ?? url;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ReaderImage &&
            other.url == url &&
            other.requestUrl == requestUrl;
  }

  @override
  int get hashCode => Object.hash(url, requestUrl);

  @override
  String toString() => 'ReaderImage($url)';
}

/// 阅读器宿主委托，抽象了本地/云端的数据来源差异。
///
/// controller 只依赖此接口获取数据，不直接接触数据库或 API。
abstract class ReaderDelegate {
  /// 获取当前章节总数（可能在换源后变化）。
  int get totalChapterCount;

  /// 当前书籍是否应按图片/漫画模式阅读（如 Legado `bookSourceType == 2`）。
  bool get supportsImageReading => false;

  /// 获取章节正文。失败时应抛异常，由 controller 统一处理。
  Future<String> fetchContent(int chapterIndex, {bool reacquire = false});

  /// 获取图片章节的图片列表。
  Future<List<ReaderImage>> fetchImages(
    int chapterIndex, {
    bool reacquire = false,
  }) async {
    return const [];
  }

  /// 下载并解码单张章节图片字节。
  Future<Uint8List> fetchImageBytes(
    int chapterIndex,
    ReaderImage image, {
    bool reacquire = false,
  }) async {
    throw UnsupportedError('当前阅读源不支持图片章节');
  }

  /// 清空图片字节缓存（强制刷新时调用）。
  void clearImageCache() {}

  /// 获取章节名称。
  String getChapterName(int index);

  /// 加载初始状态（书名、章节数、初始阅读位置）。
  Future<ReaderInitialState> loadInitialState();

  /// 页面离开时的清理工作（如同步书架、远程同步进度）。
  Future<void> onLeave();

  /// 持久化阅读进度。由 controller 防抖后调用。
  Future<void> saveProgress({
    required int chapterIndex,
    required int pageIndex,
  });
}

/// 阅读器初始状态，由 delegate 提供给 controller。
class ReaderInitialState {
  final String bookName;
  final int totalChapterCount;
  final int initialChapterIndex;
  final int initialPageIndex;

  const ReaderInitialState({
    required this.bookName,
    required this.totalChapterCount,
    required this.initialChapterIndex,
    required this.initialPageIndex,
  });
}

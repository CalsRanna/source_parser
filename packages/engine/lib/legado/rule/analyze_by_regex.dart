/// Legado `AnalyzeByRegex` 的 Dart 实现。
///
/// 规则形如 `regex1&&regex2`：前面的正则用于缩小范围（取全部匹配拼接），
/// 最后一个正则用于提取捕获组。
class AnalyzeByRegex {
  AnalyzeByRegex._();

  static List<String>? getElement(
    String res,
    List<String> regs, [
    int index = 0,
  ]) {
    if (regs.isEmpty) return null;
    final regExp = RegExp(regs[index]);
    final match = regExp.firstMatch(res);
    if (match == null) return null;
    if (index + 1 == regs.length) {
      final info = <String>[];
      for (var i = 0; i <= match.groupCount; i++) {
        info.add(match.group(i) ?? '');
      }
      return info;
    }
    final buffer = StringBuffer();
    for (final item in regExp.allMatches(res)) {
      buffer.write(item.group(0));
    }
    return getElement(buffer.toString(), regs, index + 1);
  }

  static List<List<String>> getElements(
    String res,
    List<String> regs, [
    int index = 0,
  ]) {
    if (regs.isEmpty) return [];
    final regExp = RegExp(regs[index]);
    if (regExp.firstMatch(res) == null) return [];
    if (index + 1 == regs.length) {
      final books = <List<String>>[];
      for (final match in regExp.allMatches(res)) {
        final info = <String>[];
        for (var i = 0; i <= match.groupCount; i++) {
          info.add(match.group(i) ?? '');
        }
        books.add(info);
      }
      return books;
    }
    final buffer = StringBuffer();
    for (final match in regExp.allMatches(res)) {
      buffer.write(match.group(0));
    }
    return getElements(buffer.toString(), regs, index + 1);
  }
}

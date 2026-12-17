/// 判断被分析文件是否属于受设计规范约束的业务 UI 目录。
///
/// 范围：`lib/page/`、`lib/component/`、`lib/widget/`；`lib/design/` 是设计系统
/// 自身实现，规则不约束其内部实现细节。
bool isDesignManagedPath(String path) {
  final normalized = path.replaceAll('\\', '/');
  if (normalized.contains('/lib/design/')) return false;
  return normalized.contains('/lib/page/') ||
      normalized.contains('/lib/component/') ||
      normalized.contains('/lib/widget/');
}

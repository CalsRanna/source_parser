import 'package:flutter/widgets.dart';

mixin PageTurnGestureMixin {
  double _dragDistance = 0.0;
  bool _isDragging = false;
  bool _isForward = false;
  double _horizontalVelocity = 0.0;

  /// Position tracking for curl (finger-following) mode.
  Offset? _touchDownPosition;
  Offset? _dragPosition;

  /// 子类提供当前索引
  int get currentIndex;
  Offset? get dragPosition => _dragPosition;
  bool get isDragging => _isDragging;
  bool get isForward => _isForward;

  /// 松手时的水平速度（像素/秒，向右为正）。
  double get horizontalVelocity => _horizontalVelocity;

  /// 子类提供屏幕宽度
  double get screenWidth;

  /// 子类提供总页数
  int get totalPageCount;

  Offset? get touchDownPosition => _touchDownPosition;

  void handleDragEnd(DragEndDetails details) {
    if (!_isDragging) return;
    _isDragging = false;

    _horizontalVelocity = details.primaryVelocity ?? 0;
    if (shouldCommitDrag(_horizontalVelocity)) {
      onDragCommit(_isForward);
    } else {
      onDragCancel(_isForward);
    }
  }

  /// 默认按拖拽比例与速度判定是否翻页；仿真翻页可覆盖为按卷起进度判定。
  bool shouldCommitDrag(double horizontalVelocity) {
    final dragPercentage = _dragDistance.abs() / screenWidth;
    return dragPercentage > 1 / 3 || horizontalVelocity.abs() > 800;
  }

  void handleDragStart(DragStartDetails details) {
    _dragDistance = 0.0;
    _isDragging = false;
    _touchDownPosition = details.localPosition;
    _dragPosition = details.localPosition;
  }

  void handleDragUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    _dragDistance += delta;
    _dragPosition = details.localPosition;

    // 拖拽起手可能先收到零位移的 update，此时方向尚未确定，忽略以免
    // 用默认的 isForward=false 提前锁定错误的翻页方向。
    if (_dragDistance == 0) return;

    _isForward = _dragDistance < 0;

    // 边界检查
    if (_isForward && currentIndex >= totalPageCount - 1) {
      return;
    }
    if (!_isForward && currentIndex <= 0) {
      return;
    }

    _isDragging = true;
    final progress = (_dragDistance.abs() / screenWidth).clamp(0.0, 1.0);
    onDragProgress(progress);
  }

  /// 拖拽取消（回弹）
  void onDragCancel(bool isForward);

  /// 拖拽确认翻页
  void onDragCommit(bool isForward);

  /// 拖拽进度回调
  void onDragProgress(double progress);
}

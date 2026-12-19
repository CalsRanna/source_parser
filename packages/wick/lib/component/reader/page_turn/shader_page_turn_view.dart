import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:wick/component/reader/page_turn/page_turn_controller.dart';
import 'package:wick/component/reader/page_turn/page_turn_gesture_mixin.dart';
import 'package:wick/component/reader/reader_turning_mode.dart';
import 'package:wick/design/design.dart';

class ShaderPageTurnView extends StatefulWidget {
  final String shaderAsset;
  final PageTurnController controller;
  final Widget Function(int) pageBuilder;
  final void Function(TapUpDetails) onTapUp;
  final PageTurnMode mode;

  /// 仿真翻页的页背颜色。为空时使用白色纸张。
  final Color? curlBackColor;

  const ShaderPageTurnView({
    super.key,
    required this.shaderAsset,
    required this.controller,
    required this.pageBuilder,
    required this.onTapUp,
    required this.mode,
    this.curlBackColor,
  });

  @override
  State<ShaderPageTurnView> createState() => _ShaderPageTurnViewState();
}

class _ShaderPageTurnViewState extends State<ShaderPageTurnView>
    with SingleTickerProviderStateMixin, PageTurnGestureMixin {
  /// 与 `page_curl.frag` 中 `R_MAX` 保持一致（以屏高归一化）。
  static const double _curlRMaxHeight = 0.075;

  /// 翻页方向沿对角线倾斜时的纵向分量（与水平分量 -1/1 组成方向向量）。
  static const double _curlTilt = 0.35;

  /// 松手速度换算为“进度/秒”后的上限，避免极端甩动导致弹簧过冲。
  static const double _curlMaxVelocity = 4.0;

  late AnimationController _animationController;
  bool _motionApplied = false;
  ui.FragmentShader? _shader;

  final _currentPageKey = GlobalKey();
  final _targetPageKey = GlobalKey();

  ui.Image? _currentImage;
  ui.Image? _targetImage;

  bool _isAnimating = false;
  bool _animatingForward = true;
  int? _targetIndex;
  double _progress = 0.0;

  // Curl mode geometry: corner fixed on the page edge, pull direction along the
  // fold, progress 0..1 mapped to pull distance 0.._curlFullPull.
  Offset? _curlCorner;
  Offset? _curlDir;
  double _curlFullPull = 0.0;
  double _curlProgress = 0.0;
  bool _curlSettling = false;
  bool _curlSettlingCommit = false;

  // 用于通过 Listener 检测点击（绕过手势竞争）
  Offset? _pointerDownPosition;
  double _maxPointerDisplacement = 0;

  @override
  int get currentIndex => widget.controller.currentIndex;

  @override
  double get screenWidth => MediaQuery.of(context).size.width;

  @override
  int get totalPageCount => widget.controller.pageCount;

  // --- Build ---

  @override
  Widget build(BuildContext context) {
    final isAnim =
        _isAnimating && _currentImage != null && _targetImage != null;
    if (isAnim) {
      return _buildAnimatingView();
    }
    return _buildStaticView();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_motionApplied) {
      _motionApplied = true;
      _animationController.duration = context.m3eMotion.defaultDuration;
    }
  }

  @override
  void didUpdateWidget(covariant ShaderPageTurnView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shaderAsset != widget.shaderAsset) {
      _loadShader();
    }
    if (oldWidget.controller != widget.controller) {
      _bindController();
    }
  }

  @override
  void dispose() {
    widget.controller.onAnimateRequest = null;
    widget.controller.onJumpRequest = null;
    _animationController.dispose();
    _currentImage?.dispose();
    _targetImage?.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(vsync: this);
    _animationController.addListener(_onAnimationTick);
    _animationController.addStatusListener(_onAnimationStatus);
    _loadShader();
    _bindController();
  }

  @override
  void onDragCancel(bool isForward) {
    if (widget.mode == PageTurnMode.curl && _curlSettling) return;
    if (_currentImage == null || _targetImage == null) {
      _cleanUpAnimation();
      setState(() {});
      return;
    }
    if (widget.mode == PageTurnMode.curl) {
      _curlSettling = true;
      _curlSettlingCommit = false;
      _startCurlSettle(target: 0.0, velocity: _curlVelocity());
      return;
    }
    _animationController.value = _progress;
    _animationController.reverse();
  }

  @override
  void onDragCommit(bool isForward) {
    if (widget.mode == PageTurnMode.curl && _curlSettling) return;
    if (_currentImage == null || _targetImage == null) {
      final targetIndex = _targetIndex;
      _cleanUpAnimation();
      if (targetIndex != null) {
        widget.controller.confirmPageChange(targetIndex);
      }
      setState(() {});
      return;
    }
    if (widget.mode == PageTurnMode.curl) {
      _curlSettling = true;
      _curlSettlingCommit = true;
      _startCurlSettle(target: 1.0, velocity: _curlVelocity());
      return;
    }
    _animationController.value = _progress;
    _animationController.forward();
  }

  // --- PageTurnGestureMixin callbacks ---

  @override
  bool shouldCommitDrag(double horizontalVelocity) {
    if (widget.mode != PageTurnMode.curl) {
      return super.shouldCommitDrag(horizontalVelocity);
    }
    final dir = _curlDir;
    if (dir != null) {
      // 速度沿卷曲推进方向的分量：正值表示继续拉大卷起。
      final along = horizontalVelocity * dir.dx;
      if (along > 900 && _curlProgress > 0.06) return true;
      if (along < -900 && _curlProgress < 0.55) return false;
    }
    return _curlProgress > 0.32;
  }

  @override
  void onDragProgress(double progress) {
    if (widget.mode == PageTurnMode.curl) {
      if (_curlSettling) return;
      if (!_isAnimating && _targetIndex == null) {
        _animatingForward = isForward;
        _targetIndex = isForward ? currentIndex + 1 : currentIndex - 1;
        _isAnimating = true;
        final size = MediaQuery.of(context).size;
        final touch = touchDownPosition ?? dragPosition ?? Offset.zero;
        final top = touch.dy < size.height / 2;
        _configureCurl(isForward, top: top, size: size);
        _curlProgress = progress.clamp(0.0, 1.0);
        setState(() {});

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _tryCaptureImagesSync();
          setState(() {});
        });
        return;
      }

      _curlProgress = progress.clamp(0.0, 1.0);
      if (_currentImage == null || _targetImage == null) {
        _tryCaptureImagesSync();
      }

      setState(() {});
      return;
    }

    // Non-curl modes: progress-based
    if (!_isAnimating && _targetIndex == null) {
      _animatingForward = isForward;
      _targetIndex = isForward ? currentIndex + 1 : currentIndex - 1;
      _isAnimating = true;

      setState(() {});

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _tryCaptureImagesSync();
        setState(() {
          _progress = progress;
        });
      });
      return;
    }

    if (_currentImage == null || _targetImage == null) {
      _tryCaptureImagesSync();
    }

    setState(() {
      _progress = progress;
    });
  }

  void _bindController() {
    widget.controller.onAnimateRequest = _handleAnimateRequest;
    widget.controller.onJumpRequest = _handleJumpRequest;
  }

  Widget _buildAnimatingView() {
    // 向后翻页时反转进度，让 slide/cover 动画方向正确
    final effectiveProgress = _animatingForward ? _progress : 1.0 - _progress;

    final isCurl = widget.mode == PageTurnMode.curl;

    // 仿真翻页：uCurrentPage 是被掀起的当前页，uNextPage 是其下方露出的目标页；
    // 两个方向都保持这一对应关系（向后翻页时从左下角掀起当前页、露出上一页）。
    // slide/cover：向后翻页时交换两张图并由 effectiveProgress 反转方向。
    final ui.Image shaderCurrent = isCurl
        ? _currentImage!
        : (_animatingForward ? _currentImage! : _targetImage!);
    final ui.Image shaderNext = isCurl
        ? _targetImage!
        : (_animatingForward ? _targetImage! : _currentImage!);

    final size = MediaQuery.of(context).size;

    return Listener(
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerUp,
      child: M3EGestureRegion(
        onHorizontalDragStart: handleDragStart,
        onHorizontalDragUpdate: handleDragUpdate,
        onHorizontalDragEnd: handleDragEnd,
        child: Stack(
          children: [
            RepaintBoundary(
              key: _targetPageKey,
              child: widget.pageBuilder(_targetIndex!),
            ),
            RepaintBoundary(
              key: _currentPageKey,
              child: widget.pageBuilder(widget.controller.currentIndex),
            ),
            CustomPaint(
              painter: _ShaderPainter(
                shader: _shader,
                progress: effectiveProgress,
                currentImage: shaderCurrent,
                nextImage: shaderNext,
                size: size,
                mode: widget.mode,
                curlCorner: isCurl ? _curlCorner : null,
                curlDir: isCurl ? _curlDir : null,
                curlPull: isCurl ? _curlProgress * _curlFullPull : 0.0,
                curlBackColor: widget.curlBackColor,
              ),
              size: size,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStaticView() {
    Widget current = RepaintBoundary(
      key: _currentPageKey,
      child: widget.pageBuilder(widget.controller.currentIndex),
    );

    List<Widget> children = [];
    // 将 target 放在 current 下面，被 current 视觉遮盖，但仍会被绘制，
    // 这样 RepaintBoundary.toImageSync() 才能正常捕获
    if (_isAnimating && _targetIndex != null) {
      children.add(
        RepaintBoundary(
          key: _targetPageKey,
          child: widget.pageBuilder(_targetIndex!),
        ),
      );
    }
    children.add(current);

    return Listener(
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerUp,
      child: M3EGestureRegion(
        onHorizontalDragStart: handleDragStart,
        onHorizontalDragUpdate: handleDragUpdate,
        onHorizontalDragEnd: handleDragEnd,
        child: Stack(children: children),
      ),
    );
  }

  ui.Image? _captureBoundarySync(GlobalKey key) {
    final boundary =
        key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize) return null;
    try {
      final ratio = MediaQuery.of(context).devicePixelRatio;
      return boundary.toImageSync(pixelRatio: ratio);
    } catch (_) {
      return null;
    }
  }

  void _cleanUpAnimation() {
    _isAnimating = false;
    _targetIndex = null;
    _progress = 0.0;
    _curlCorner = null;
    _curlDir = null;
    _curlFullPull = 0.0;
    _curlProgress = 0.0;
    _curlSettling = false;
    _curlSettlingCommit = false;
    _currentImage?.dispose();
    _targetImage?.dispose();
    _currentImage = null;
    _targetImage = null;
  }

  // --- Curl geometry ---

  /// 根据翻页方向与触点高度选择页角，并计算卷曲推进方向与全程拉距。
  ///
  /// 页角固定在屏幕边缘的角点：向后翻页取左侧页角，向前翻页取右侧页角；
  /// 触点位于上半屏取上方页角，否则取下方页角；推进方向从页角斜向书页内部。
  void _configureCurl(bool forward, {required bool top, required Size size}) {
    final corner = Offset(forward ? size.width : 0.0, top ? 0.0 : size.height);
    final dx = forward ? -1.0 : 1.0;
    final dy = top ? _curlTilt : -_curlTilt;
    final length = sqrt(dx * dx + dy * dy);
    final dir = Offset(dx / length, dy / length);
    _curlCorner = corner;
    _curlDir = dir;
    _curlFullPull = _computeCurlFullPull(size, corner, dir);
    _curlProgress = 0.0;
    _curlSettling = false;
    _curlSettlingCommit = false;
  }

  /// 页角到最远页面角沿 [dir] 的投影距离，再加上卷边半径，
  /// 与着色器中 `D_end = extent + R_MAX` 对应：达到该拉距时整页翻过。
  double _computeCurlFullPull(Size size, Offset corner, Offset dir) {
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    var extent = 0.0;
    for (final c in corners) {
      final d = (c.dx - corner.dx) * dir.dx + (c.dy - corner.dy) * dir.dy;
      if (d > extent) extent = d;
    }
    return extent + _curlRMaxHeight * size.height;
  }

  /// 松手水平速度换算为卷曲进度速度（进度/秒）。
  double _curlVelocity() {
    final dir = _curlDir;
    final width = screenWidth;
    if (dir == null || width <= 0) return 0.0;
    final velocity = horizontalVelocity * dir.dx / width;
    return velocity.clamp(-_curlMaxVelocity, _curlMaxVelocity);
  }

  /// 用空间弹簧阻尼 [target]：翻页推进到 1，取消回弹到 0。
  void _startCurlSettle({required double target, required double velocity}) {
    final motion = context.m3eMotion.defaultSpatial;
    final simulation = motion.createSimulation(
      start: _curlProgress,
      end: target,
      velocity: velocity,
    );
    _animationController.animateWith(simulation);
  }

  // --- Controller callbacks ---

  void _handleAnimateRequest(bool forward) {
    if (_isAnimating) return;
    final targetIndex = forward ? currentIndex + 1 : currentIndex - 1;
    if (targetIndex < 0 || targetIndex >= widget.controller.pageCount) return;
    if (widget.mode == PageTurnMode.curl) {
      _startCurlAnimation(forward, targetIndex);
    } else {
      _startAnimation(forward, targetIndex);
    }
  }

  void _handleJumpRequest(int index) {
    if (_isAnimating) {
      _animationController.stop();
      _cleanUpAnimation();
    }
    widget.controller.confirmJump(index);
    setState(() {});
  }

  // --- Pointer-based tap detection ---

  void _handlePointerDown(PointerDownEvent event) {
    _pointerDownPosition = event.position;
    _maxPointerDisplacement = 0;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_pointerDownPosition != null) {
      _maxPointerDisplacement = max(
        _maxPointerDisplacement,
        (event.position - _pointerDownPosition!).distance,
      );
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (_pointerDownPosition != null && _maxPointerDisplacement < kTouchSlop) {
      widget.onTapUp(
        TapUpDetails(
          globalPosition: event.position,
          localPosition: event.localPosition,
          kind: PointerDeviceKind.touch,
        ),
      );
    }
    _pointerDownPosition = null;
  }

  Future<void> _loadShader() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(widget.shaderAsset);
      _shader = program.fragmentShader();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      if (widget.mode == PageTurnMode.curl) {
        final commit = _curlSettlingCommit;
        _curlSettling = false;
        if (!commit) {
          _cleanUpAnimation();
          setState(() {});
          return;
        }
      }
      final targetIndex = _targetIndex;
      if (targetIndex != null) {
        widget.controller.confirmPageChange(targetIndex);
      }
      // 延迟清理：章节切换时 rotateTo*Chapter 会在 PostFrameCallback 中
      // 调用 jumpToPage，如果在此处立即清理动画状态并 setState，会在
      // jumpToPage 之前显示一帧中间状态（错误的 currentIndex），导致闪烁。
      // 推迟到下一帧清理，让 jumpToPage 先执行。在此期间 shader 继续
      // 显示动画最后一帧（progress=1.0），视觉上无影响。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _cleanUpAnimation();
        setState(() {});
      });
    } else if (status == AnimationStatus.dismissed) {
      _cleanUpAnimation();
      setState(() {});
    }
  }

  // --- Animation callbacks ---

  void _onAnimationTick() {
    final value = _animationController.value;
    setState(() {
      if (widget.mode == PageTurnMode.curl) {
        _curlProgress = value.clamp(0.0, 1.0);
      } else {
        _progress = value;
      }
    });
  }

  void _startAnimation(bool forward, int targetIndex) {
    _animatingForward = forward;
    _targetIndex = targetIndex;
    _isAnimating = true;
    _progress = 0.0;

    // 先 setState 渲染 target，下一帧同步捕获并启动动画
    setState(() {});

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tryCaptureImagesSync();
      if (_currentImage != null && _targetImage != null) {
        // 临时移除 status listener：直接设置 value=0.0 会使 status
        // 从 completed 变为 dismissed，误触 _onAnimationStatus(dismissed)
        // 导致 _cleanUpAnimation() 清理掉刚刚捕获的图片。
        _animationController.removeStatusListener(_onAnimationStatus);
        _animationController.value = 0.0;
        _animationController.addStatusListener(_onAnimationStatus);
        _animationController.forward();
        setState(() {});
      } else {
        // shader 或截图不可用，直接跳转
        final target = _targetIndex;
        _cleanUpAnimation();
        if (target != null) {
          widget.controller.confirmPageChange(target);
        }
        setState(() {});
      }
    });
  }

  void _startCurlAnimation(bool forward, int targetIndex) {
    _animatingForward = forward;
    _targetIndex = targetIndex;
    _isAnimating = true;
    final size = MediaQuery.of(context).size;
    _configureCurl(forward, top: false, size: size);
    _curlSettling = true;
    _curlSettlingCommit = true;

    setState(() {});

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tryCaptureImagesSync();
      if (_currentImage != null && _targetImage != null) {
        _startCurlSettle(target: 1.0, velocity: 0.0);
        setState(() {});
      } else {
        final target = _targetIndex;
        _cleanUpAnimation();
        if (target != null) {
          widget.controller.confirmPageChange(target);
        }
        setState(() {});
      }
    });
  }

  // --- 同步截图 ---

  void _tryCaptureImagesSync() {
    _currentImage?.dispose();
    _targetImage?.dispose();
    _currentImage = _captureBoundarySync(_currentPageKey);
    _targetImage = _captureBoundarySync(_targetPageKey);
  }
}

class _ShaderPainter extends CustomPainter {
  final ui.FragmentShader? shader;
  final double progress;
  final ui.Image currentImage;
  final ui.Image nextImage;
  final Size size;
  final PageTurnMode mode;

  /// Curl mode: page corner in logical pixels.
  final Offset? curlCorner;

  /// Curl mode: unit pull direction pointing from the corner into the page.
  final Offset? curlDir;

  /// Curl mode: current pull distance in logical pixels.
  final double curlPull;

  /// Curl mode: page back paper color.
  final Color? curlBackColor;

  _ShaderPainter({
    required this.shader,
    required this.progress,
    required this.currentImage,
    required this.nextImage,
    required this.size,
    required this.mode,
    this.curlCorner,
    this.curlDir,
    this.curlPull = 0.0,
    this.curlBackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (shader == null) return;

    final s = shader!;
    int idx = 0;

    // uResolution (vec2) — always first
    s.setFloat(idx++, this.size.width);
    s.setFloat(idx++, this.size.height);

    if (mode == PageTurnMode.curl) {
      // uCorner (vec2) / uFinger (vec2) / uBackColor (vec3)
      final corner = curlCorner ?? Offset.zero;
      final dir = curlDir ?? const Offset(-1.0, 0.0);
      final finger = corner + dir * curlPull;
      s.setFloat(idx++, corner.dx);
      s.setFloat(idx++, corner.dy);
      s.setFloat(idx++, finger.dx);
      s.setFloat(idx++, finger.dy);
      final back = curlBackColor ?? M3EColorTokens.readerWhite;
      s.setFloat(idx++, back.r);
      s.setFloat(idx++, back.g);
      s.setFloat(idx++, back.b);
    } else {
      // slide/cover: uProgress (float)
      s.setFloat(idx++, progress);
    }

    s.setImageSampler(0, currentImage);
    s.setImageSampler(1, nextImage);

    canvas.drawRect(
      Rect.fromLTWH(0, 0, this.size.width, this.size.height),
      Paint()..shader = s,
    );
  }

  @override
  bool shouldRepaint(covariant _ShaderPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.currentImage != currentImage ||
        oldDelegate.nextImage != nextImage ||
        oldDelegate.curlCorner != curlCorner ||
        oldDelegate.curlDir != curlDir ||
        oldDelegate.curlPull != curlPull ||
        oldDelegate.curlBackColor != curlBackColor;
  }
}

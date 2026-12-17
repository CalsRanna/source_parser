import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:signals/signals_flutter.dart';
import 'package:wick/config/string_config.dart';
import 'package:wick/view_model/source_parser_view_model.dart';

/// 统一的加载指示器：E-Ink 模式下自动降级为静态文案。
class LoadingIndicator extends StatefulWidget {
  const LoadingIndicator({super.key, this.size, this.strokeWidth});

  final double? size;
  final double? strokeWidth;

  @override
  State<LoadingIndicator> createState() => _LoadingIndicatorState();
}

class _LoadingIndicatorState extends State<LoadingIndicator> {
  @override
  Widget build(BuildContext context) {
    final indicator = CircularProgressIndicator(
      strokeWidth: widget.strokeWidth,
    );
    final sized = widget.size == null
        ? indicator
        : SizedBox(
            width: widget.size,
            height: widget.size,
            child: Center(child: indicator),
          );
    if (!GetIt.instance.isRegistered<SourceParserViewModel>()) return sized;
    final viewModel = GetIt.instance.get<SourceParserViewModel>();
    return Watch(
      (_) => viewModel.isEInkMode.value
          ? Text(
              StringConfig.loading,
              style: Theme.of(context).textTheme.labelSmall,
            )
          : sized,
    );
  }
}

/// 线性的任务进度指示器，E-Ink 模式下降级为静态实线矩形。
class LinearLoadingIndicator extends StatefulWidget {
  const LinearLoadingIndicator({super.key});

  @override
  State<LinearLoadingIndicator> createState() => _LinearLoadingIndicatorState();
}

class _LinearLoadingIndicatorState extends State<LinearLoadingIndicator> {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (!GetIt.instance.isRegistered<SourceParserViewModel>()) {
      return const LinearProgressIndicator(minHeight: 4);
    }
    final viewModel = GetIt.instance.get<SourceParserViewModel>();
    return Watch((_) {
      if (viewModel.isEInkMode.value) {
        return SizedBox(
          height: 4,
          child: ColoredBox(color: colorScheme.outline),
        );
      }
      return const LinearProgressIndicator(minHeight: 4);
    });
  }
}

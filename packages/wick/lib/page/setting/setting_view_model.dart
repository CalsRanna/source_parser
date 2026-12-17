import 'package:flutter/material.dart';
import 'package:signals/signals.dart';
import 'package:signals/signals_flutter.dart' hide signal;
import 'package:wick/component/reader/reader_turning_mode.dart';
import 'package:wick/page/setting/setting_cache_duration_bottom_sheet.dart';
import 'package:wick/page/setting/setting_clear_cache_dialog.dart';
import 'package:wick/page/setting/setting_max_concurrent_bottom_sheet.dart';
import 'package:wick/page/setting/setting_timeout_bottom_sheet.dart';
import 'package:wick/page/setting/setting_turning_mode_bottom_sheet.dart';
import 'package:wick/util/cache_network.dart';
import 'package:wick/util/shared_preference_util.dart';

class SettingViewModel {
  final pageTurnMode = signal(PageTurnMode.slide);
  final searchFilter = signal(false);
  final timeout = signal(30);
  final maxConcurrent = signal(16);
  final cacheDuration = signal(8);
  final eInkMode = signal(false);
  final cacheSize = signal('');

  Future<void> initSignals() async {
    var modeStr = await SharedPreferenceUtil.getPageTurnMode();
    pageTurnMode.value = PageTurnMode.fromString(modeStr);
    searchFilter.value = await SharedPreferenceUtil.getSearchFilter();
    timeout.value = await SharedPreferenceUtil.getTimeout();
    maxConcurrent.value = await SharedPreferenceUtil.getMaxConcurrent();
    cacheDuration.value = await SharedPreferenceUtil.getCacheDuration();
    eInkMode.value = await SharedPreferenceUtil.getEInkMode();
    cacheSize.value = await _getCacheSize();
  }

  Future<void> openCacheDurationBottomSheet(BuildContext context) async {
    final hour = await showModalBottomSheet(
      builder: (_) =>
          SettingCacheDurationBottomSheet(selected: cacheDuration.value),
      context: context,
      showDragHandle: true,
    );
    if (hour == null) return;
    cacheDuration.value = hour;
    await SharedPreferenceUtil.setCacheDuration(hour);
  }

  Future<void> openClearCacheDialog(BuildContext context) async {
    final result = await showDialog<bool>(
      builder: (_) => SettingClearCacheDialog(),
      context: context,
    );
    if (result != true) return;
    await CacheManager().clearCache();
    cacheSize.value = await _getCacheSize();
  }

  Future<void> openMaxConcurrentBottomSheet(BuildContext context) async {
    final concurrent = await showModalBottomSheet(
      builder: (_) =>
          SettingMaxConcurrentBottomSheet(selected: maxConcurrent.value),
      context: context,
      showDragHandle: true,
    );
    if (concurrent == null) return;
    maxConcurrent.value = concurrent;
    await SharedPreferenceUtil.setMaxConcurrent(concurrent);
  }

  Future<void> openTimeoutBottomSheet(BuildContext context) async {
    final seconds = await showModalBottomSheet(
      builder: (_) => SettingTimeoutBottomSheet(selected: timeout.value),
      context: context,
      showDragHandle: true,
    );
    if (seconds == null) return;
    timeout.value = seconds;
    await SharedPreferenceUtil.setTimeout(seconds);
  }

  Future<void> openTurningModeBottomSheet(BuildContext context) async {
    var sheet = Watch(
      (_) => SettingTurningModeBottomSheet(
        mode: pageTurnMode.value,
        onSelected: _updatePageTurnMode,
      ),
    );
    await showModalBottomSheet(
      builder: (_) => sheet,
      context: context,
      showDragHandle: true,
    );
  }

  void updateEInkMode(bool value) async {
    eInkMode.value = value;
    await SharedPreferenceUtil.setEInkMode(value);
  }

  Future<void> updateSearchFilter(bool value) async {
    searchFilter.value = value;
    await SharedPreferenceUtil.setSearchFilter(value);
  }

  Future<String> _getCacheSize() async {
    final total = await CacheManager().getCacheSize();
    String string;
    if (total < 1024) {
      string = '$total Bytes';
    } else if (total >= 1024 && total < 1024 * 1024) {
      string = '${(total / 1024).toStringAsFixed(2)} KB';
    } else {
      string = '${(total / 1024 / 1024).toStringAsFixed(2)} MB';
    }
    return string;
  }

  void _updatePageTurnMode(PageTurnMode mode) async {
    pageTurnMode.value = mode;
    await SharedPreferenceUtil.setPageTurnMode(mode.name);
  }
}

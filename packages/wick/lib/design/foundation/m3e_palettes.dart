import 'package:flutter/material.dart';

const m3eDefaultSeedHex = '#FF63BBD0';

const m3ePalettes = <M3EPalette>[
  M3EPalette(
    id: 'yuanxi',
    name: '元夕青',
    mood: '玉壶清光 · 通透轻盈',
    seedHex: '#63BBD0',
    variant: DynamicSchemeVariant.expressive,
  ),
  M3EPalette(
    id: 'bamboo',
    name: '竹影绿',
    mood: '护眼清雅 · 自然书卷',
    seedHex: '#4A8B6F',
    variant: DynamicSchemeVariant.expressive,
  ),
  M3EPalette(
    id: 'pine',
    name: '松烟墨',
    mood: '沉稳理智 · 极简专注',
    seedHex: '#54606E',
    variant: DynamicSchemeVariant.tonalSpot,
  ),
  M3EPalette(
    id: 'amber',
    name: '琥珀茶',
    mood: '温润纸页 · 暖灯夜读',
    seedHex: '#B87333',
    variant: DynamicSchemeVariant.expressive,
  ),
  M3EPalette(
    id: 'cinnabar',
    name: '丹砂红',
    mood: '热烈明快 · 朱印点睛',
    seedHex: '#C85A48',
    variant: DynamicSchemeVariant.vibrant,
  ),
  M3EPalette(
    id: 'lilac',
    name: '藕荷紫',
    mood: '优雅舒缓 · 夜色微光',
    seedHex: '#8E6FA8',
    variant: DynamicSchemeVariant.expressive,
  ),
  M3EPalette(
    id: 'clearblue',
    name: '霁青蓝',
    mood: '深邃清朗 · 经典耐看',
    seedHex: '#3B6EA5',
    variant: DynamicSchemeVariant.tonalSpot,
  ),
  M3EPalette(
    id: 'almond',
    name: '杏仁金',
    mood: '古籍泛黄 · 温厚典雅',
    seedHex: '#A68A3E',
    variant: DynamicSchemeVariant.expressive,
  ),
];

/// 元夕内置阅读向色盘（DESIGN.md §2.1）。
class M3EPalette {
  final String id;
  final String name;
  final String mood;
  final String seedHex;
  final DynamicSchemeVariant variant;

  const M3EPalette({
    required this.id,
    required this.name,
    required this.mood,
    required this.seedHex,
    required this.variant,
  });

  Color get seedColor => _parseHex(seedHex);

  static Color _parseHex(String hex) {
    final value = hex.replaceFirst('#', '');
    return Color(int.parse('FF$value', radix: 16));
  }
}

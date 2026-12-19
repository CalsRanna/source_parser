// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AutoRouterGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:auto_route/auto_route.dart' as _i32;
import 'package:flutter/material.dart' as _i33;
import 'package:wick/model/available_source_entity.dart' as _i34;
import 'package:wick/model/book_entity.dart' as _i35;
import 'package:wick/model/chapter_entity.dart' as _i36;
import 'package:wick/model/information_entity.dart' as _i38;
import 'package:wick/model/source_entity.dart' as _i40;
import 'package:wick/page/about.dart' as _i1;
import 'package:wick/page/available_source/available_source_form_page.dart'
    as _i4;
import 'package:wick/page/available_source/available_source_page.dart' as _i5;
import 'package:wick/page/book/form.dart' as _i6;
import 'package:wick/page/catalogue/catalogue_page.dart' as _i7;
import 'package:wick/page/cover_selector/cover_selector_page.dart' as _i8;
import 'package:wick/page/database_page/database_page.dart' as _i9;
import 'package:wick/page/debug/json_data_page.dart' as _i15;
import 'package:wick/page/debug/raw_data_page.dart' as _i17;
import 'package:wick/page/developer_page/developer_page.dart' as _i10;
import 'package:wick/page/explore.dart' as _i11;
import 'package:wick/page/file_manager.dart' as _i12;
import 'package:wick/page/home/home_page.dart' as _i13;
import 'package:wick/page/information/information_page.dart' as _i14;
import 'package:wick/page/layout.dart' as _i18;
import 'package:wick/page/local_server_page/local_server_page.dart' as _i16;
import 'package:wick/page/reader/reader_page.dart' as _i19;
import 'package:wick/page/reader_replacement/reader_replacement_page.dart'
    as _i22;
import 'package:wick/page/reader_replacement_form_page/reader_replacement_form_input_page.dart'
    as _i20;
import 'package:wick/page/reader_replacement_form_page/reader_replacement_form_page.dart'
    as _i21;
import 'package:wick/page/reader_theme/reader_theme_editor_color_picker_page.dart'
    as _i23;
import 'package:wick/page/reader_theme/reader_theme_editor_image_selector_page.dart'
    as _i24;
import 'package:wick/page/reader_theme/reader_theme_editor_page.dart' as _i25;
import 'package:wick/page/reader_theme/reader_theme_page.dart' as _i26;
import 'package:wick/page/search/search_page.dart' as _i27;
import 'package:wick/page/setting/ai_setting_page.dart' as _i2;
import 'package:wick/page/setting/appearance_setting_page.dart' as _i3;
import 'package:wick/page/setting/setting_page.dart' as _i28;
import 'package:wick/page/source_form_page.dart/source_form_debug_page.dart'
    as _i29;
import 'package:wick/page/source_form_page.dart/source_form_page.dart' as _i30;
import 'package:wick/page/source_page/source_page.dart' as _i31;
import 'package:wick/schema/book.dart' as _i37;
import 'package:wick/schema/theme.dart' as _i39;

/// generated route for
/// [_i1.AboutPage]
class AboutRoute extends _i32.PageRouteInfo<void> {
  const AboutRoute({List<_i32.PageRouteInfo>? children})
      : super(
          AboutRoute.name,
          initialChildren: children,
        );

  static const String name = 'AboutRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i1.AboutPage();
    },
  );
}

/// generated route for
/// [_i2.AiSettingPage]
class AiSettingRoute extends _i32.PageRouteInfo<void> {
  const AiSettingRoute({List<_i32.PageRouteInfo>? children})
      : super(
          AiSettingRoute.name,
          initialChildren: children,
        );

  static const String name = 'AiSettingRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i2.AiSettingPage();
    },
  );
}

/// generated route for
/// [_i3.AppearanceSettingPage]
class AppearanceSettingRoute extends _i32.PageRouteInfo<void> {
  const AppearanceSettingRoute({List<_i32.PageRouteInfo>? children})
      : super(
          AppearanceSettingRoute.name,
          initialChildren: children,
        );

  static const String name = 'AppearanceSettingRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i3.AppearanceSettingPage();
    },
  );
}

/// generated route for
/// [_i4.AvailableSourceFormPage]
class AvailableSourceFormRoute extends _i32.PageRouteInfo<void> {
  const AvailableSourceFormRoute({List<_i32.PageRouteInfo>? children})
      : super(
          AvailableSourceFormRoute.name,
          initialChildren: children,
        );

  static const String name = 'AvailableSourceFormRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i4.AvailableSourceFormPage();
    },
  );
}

/// generated route for
/// [_i5.AvailableSourcePage]
class AvailableSourceRoute
    extends _i32.PageRouteInfo<AvailableSourceRouteArgs> {
  AvailableSourceRoute({
    _i33.Key? key,
    List<_i34.AvailableSourceEntity>? availableSources,
    required _i35.BookEntity book,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          AvailableSourceRoute.name,
          args: AvailableSourceRouteArgs(
            key: key,
            availableSources: availableSources,
            book: book,
          ),
          initialChildren: children,
        );

  static const String name = 'AvailableSourceRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<AvailableSourceRouteArgs>();
      return _i5.AvailableSourcePage(
        key: args.key,
        availableSources: args.availableSources,
        book: args.book,
      );
    },
  );
}

class AvailableSourceRouteArgs {
  const AvailableSourceRouteArgs({
    this.key,
    this.availableSources,
    required this.book,
  });

  final _i33.Key? key;

  final List<_i34.AvailableSourceEntity>? availableSources;

  final _i35.BookEntity book;

  @override
  String toString() {
    return 'AvailableSourceRouteArgs{key: $key, availableSources: $availableSources, book: $book}';
  }
}

/// generated route for
/// [_i6.BookFormPage]
class BookFormRoute extends _i32.PageRouteInfo<void> {
  const BookFormRoute({List<_i32.PageRouteInfo>? children})
      : super(
          BookFormRoute.name,
          initialChildren: children,
        );

  static const String name = 'BookFormRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i6.BookFormPage();
    },
  );
}

/// generated route for
/// [_i7.CataloguePage]
class CatalogueRoute extends _i32.PageRouteInfo<CatalogueRouteArgs> {
  CatalogueRoute({
    _i33.Key? key,
    required _i35.BookEntity book,
    List<_i36.ChapterEntity>? chapters,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          CatalogueRoute.name,
          args: CatalogueRouteArgs(
            key: key,
            book: book,
            chapters: chapters,
          ),
          initialChildren: children,
        );

  static const String name = 'CatalogueRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<CatalogueRouteArgs>();
      return _i7.CataloguePage(
        key: args.key,
        book: args.book,
        chapters: args.chapters,
      );
    },
  );
}

class CatalogueRouteArgs {
  const CatalogueRouteArgs({
    this.key,
    required this.book,
    this.chapters,
  });

  final _i33.Key? key;

  final _i35.BookEntity book;

  final List<_i36.ChapterEntity>? chapters;

  @override
  String toString() {
    return 'CatalogueRouteArgs{key: $key, book: $book, chapters: $chapters}';
  }
}

/// generated route for
/// [_i8.CoverSelectorPage]
class CoverSelectorRoute extends _i32.PageRouteInfo<CoverSelectorRouteArgs> {
  CoverSelectorRoute({
    _i33.Key? key,
    required _i35.BookEntity book,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          CoverSelectorRoute.name,
          args: CoverSelectorRouteArgs(
            key: key,
            book: book,
          ),
          initialChildren: children,
        );

  static const String name = 'CoverSelectorRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<CoverSelectorRouteArgs>();
      return _i8.CoverSelectorPage(
        key: args.key,
        book: args.book,
      );
    },
  );
}

class CoverSelectorRouteArgs {
  const CoverSelectorRouteArgs({
    this.key,
    required this.book,
  });

  final _i33.Key? key;

  final _i35.BookEntity book;

  @override
  String toString() {
    return 'CoverSelectorRouteArgs{key: $key, book: $book}';
  }
}

/// generated route for
/// [_i9.DatabasePage]
class DatabaseRoute extends _i32.PageRouteInfo<void> {
  const DatabaseRoute({List<_i32.PageRouteInfo>? children})
      : super(
          DatabaseRoute.name,
          initialChildren: children,
        );

  static const String name = 'DatabaseRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i9.DatabasePage();
    },
  );
}

/// generated route for
/// [_i10.DeveloperPage]
class DeveloperRoute extends _i32.PageRouteInfo<void> {
  const DeveloperRoute({List<_i32.PageRouteInfo>? children})
      : super(
          DeveloperRoute.name,
          initialChildren: children,
        );

  static const String name = 'DeveloperRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i10.DeveloperPage();
    },
  );
}

/// generated route for
/// [_i11.ExploreListPage]
class ExploreListRoute extends _i32.PageRouteInfo<ExploreListRouteArgs> {
  ExploreListRoute({
    _i33.Key? key,
    required List<_i37.Book> books,
    required String title,
    String categoryKey = '',
    List<_i32.PageRouteInfo>? children,
  }) : super(
          ExploreListRoute.name,
          args: ExploreListRouteArgs(
            key: key,
            books: books,
            title: title,
            categoryKey: categoryKey,
          ),
          initialChildren: children,
        );

  static const String name = 'ExploreListRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ExploreListRouteArgs>();
      return _i11.ExploreListPage(
        key: args.key,
        books: args.books,
        title: args.title,
        categoryKey: args.categoryKey,
      );
    },
  );
}

class ExploreListRouteArgs {
  const ExploreListRouteArgs({
    this.key,
    required this.books,
    required this.title,
    this.categoryKey = '',
  });

  final _i33.Key? key;

  final List<_i37.Book> books;

  final String title;

  final String categoryKey;

  @override
  String toString() {
    return 'ExploreListRouteArgs{key: $key, books: $books, title: $title, categoryKey: $categoryKey}';
  }
}

/// generated route for
/// [_i12.FileManagerPage]
class FileManagerRoute extends _i32.PageRouteInfo<void> {
  const FileManagerRoute({List<_i32.PageRouteInfo>? children})
      : super(
          FileManagerRoute.name,
          initialChildren: children,
        );

  static const String name = 'FileManagerRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i12.FileManagerPage();
    },
  );
}

/// generated route for
/// [_i13.HomePage]
class HomeRoute extends _i32.PageRouteInfo<void> {
  const HomeRoute({List<_i32.PageRouteInfo>? children})
      : super(
          HomeRoute.name,
          initialChildren: children,
        );

  static const String name = 'HomeRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i13.HomePage();
    },
  );
}

/// generated route for
/// [_i14.InformationPage]
class InformationRoute extends _i32.PageRouteInfo<InformationRouteArgs> {
  InformationRoute({
    _i33.Key? key,
    required _i38.InformationEntity information,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          InformationRoute.name,
          args: InformationRouteArgs(
            key: key,
            information: information,
          ),
          initialChildren: children,
        );

  static const String name = 'InformationRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<InformationRouteArgs>();
      return _i14.InformationPage(
        key: args.key,
        information: args.information,
      );
    },
  );
}

class InformationRouteArgs {
  const InformationRouteArgs({
    this.key,
    required this.information,
  });

  final _i33.Key? key;

  final _i38.InformationEntity information;

  @override
  String toString() {
    return 'InformationRouteArgs{key: $key, information: $information}';
  }
}

/// generated route for
/// [_i15.JsonDataPage]
class JsonDataRoute extends _i32.PageRouteInfo<JsonDataRouteArgs> {
  JsonDataRoute({
    _i33.Key? key,
    required String data,
    String? title,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          JsonDataRoute.name,
          args: JsonDataRouteArgs(
            key: key,
            data: data,
            title: title,
          ),
          initialChildren: children,
        );

  static const String name = 'JsonDataRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<JsonDataRouteArgs>();
      return _i15.JsonDataPage(
        key: args.key,
        data: args.data,
        title: args.title,
      );
    },
  );
}

class JsonDataRouteArgs {
  const JsonDataRouteArgs({
    this.key,
    required this.data,
    this.title,
  });

  final _i33.Key? key;

  final String data;

  final String? title;

  @override
  String toString() {
    return 'JsonDataRouteArgs{key: $key, data: $data, title: $title}';
  }
}

/// generated route for
/// [_i16.LocalServerPage]
class LocalServerRoute extends _i32.PageRouteInfo<void> {
  const LocalServerRoute({List<_i32.PageRouteInfo>? children})
      : super(
          LocalServerRoute.name,
          initialChildren: children,
        );

  static const String name = 'LocalServerRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i16.LocalServerPage();
    },
  );
}

/// generated route for
/// [_i17.RawDataPage]
class RawDataRoute extends _i32.PageRouteInfo<RawDataRouteArgs> {
  RawDataRoute({
    _i33.Key? key,
    required String data,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          RawDataRoute.name,
          args: RawDataRouteArgs(
            key: key,
            data: data,
          ),
          initialChildren: children,
        );

  static const String name = 'RawDataRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<RawDataRouteArgs>();
      return _i17.RawDataPage(
        key: args.key,
        data: args.data,
      );
    },
  );
}

class RawDataRouteArgs {
  const RawDataRouteArgs({
    this.key,
    required this.data,
  });

  final _i33.Key? key;

  final String data;

  @override
  String toString() {
    return 'RawDataRouteArgs{key: $key, data: $data}';
  }
}

/// generated route for
/// [_i18.ReaderLayoutPage]
class ReaderLayoutRoute extends _i32.PageRouteInfo<void> {
  const ReaderLayoutRoute({List<_i32.PageRouteInfo>? children})
      : super(
          ReaderLayoutRoute.name,
          initialChildren: children,
        );

  static const String name = 'ReaderLayoutRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i18.ReaderLayoutPage();
    },
  );
}

/// generated route for
/// [_i19.ReaderPage]
class ReaderRoute extends _i32.PageRouteInfo<ReaderRouteArgs> {
  ReaderRoute({
    _i33.Key? key,
    required _i35.BookEntity book,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          ReaderRoute.name,
          args: ReaderRouteArgs(
            key: key,
            book: book,
          ),
          initialChildren: children,
        );

  static const String name = 'ReaderRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ReaderRouteArgs>();
      return _i19.ReaderPage(
        key: args.key,
        book: args.book,
      );
    },
  );
}

class ReaderRouteArgs {
  const ReaderRouteArgs({
    this.key,
    required this.book,
  });

  final _i33.Key? key;

  final _i35.BookEntity book;

  @override
  String toString() {
    return 'ReaderRouteArgs{key: $key, book: $book}';
  }
}

/// generated route for
/// [_i20.ReaderReplacementFormInputPage]
class ReaderReplacementFormInputRoute
    extends _i32.PageRouteInfo<ReaderReplacementFormInputRouteArgs> {
  ReaderReplacementFormInputRoute({
    _i33.Key? key,
    required String title,
    required String value,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          ReaderReplacementFormInputRoute.name,
          args: ReaderReplacementFormInputRouteArgs(
            key: key,
            title: title,
            value: value,
          ),
          initialChildren: children,
        );

  static const String name = 'ReaderReplacementFormInputRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ReaderReplacementFormInputRouteArgs>();
      return _i20.ReaderReplacementFormInputPage(
        key: args.key,
        title: args.title,
        value: args.value,
      );
    },
  );
}

class ReaderReplacementFormInputRouteArgs {
  const ReaderReplacementFormInputRouteArgs({
    this.key,
    required this.title,
    required this.value,
  });

  final _i33.Key? key;

  final String title;

  final String value;

  @override
  String toString() {
    return 'ReaderReplacementFormInputRouteArgs{key: $key, title: $title, value: $value}';
  }
}

/// generated route for
/// [_i21.ReaderReplacementFormPage]
class ReaderReplacementFormRoute extends _i32.PageRouteInfo<void> {
  const ReaderReplacementFormRoute({List<_i32.PageRouteInfo>? children})
      : super(
          ReaderReplacementFormRoute.name,
          initialChildren: children,
        );

  static const String name = 'ReaderReplacementFormRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i21.ReaderReplacementFormPage();
    },
  );
}

/// generated route for
/// [_i22.ReaderReplacementPage]
class ReaderReplacementRoute
    extends _i32.PageRouteInfo<ReaderReplacementRouteArgs> {
  ReaderReplacementRoute({
    _i33.Key? key,
    required _i35.BookEntity book,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          ReaderReplacementRoute.name,
          args: ReaderReplacementRouteArgs(
            key: key,
            book: book,
          ),
          initialChildren: children,
        );

  static const String name = 'ReaderReplacementRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ReaderReplacementRouteArgs>();
      return _i22.ReaderReplacementPage(
        key: args.key,
        book: args.book,
      );
    },
  );
}

class ReaderReplacementRouteArgs {
  const ReaderReplacementRouteArgs({
    this.key,
    required this.book,
  });

  final _i33.Key? key;

  final _i35.BookEntity book;

  @override
  String toString() {
    return 'ReaderReplacementRouteArgs{key: $key, book: $book}';
  }
}

/// generated route for
/// [_i23.ReaderThemeEditorColorPickerPage]
class ReaderThemeEditorColorPickerRoute
    extends _i32.PageRouteInfo<ReaderThemeEditorColorPickerRouteArgs> {
  ReaderThemeEditorColorPickerRoute({
    _i33.Key? key,
    _i33.Color? initialColor,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          ReaderThemeEditorColorPickerRoute.name,
          args: ReaderThemeEditorColorPickerRouteArgs(
            key: key,
            initialColor: initialColor,
          ),
          initialChildren: children,
        );

  static const String name = 'ReaderThemeEditorColorPickerRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ReaderThemeEditorColorPickerRouteArgs>(
          orElse: () => const ReaderThemeEditorColorPickerRouteArgs());
      return _i23.ReaderThemeEditorColorPickerPage(
        key: args.key,
        initialColor: args.initialColor,
      );
    },
  );
}

class ReaderThemeEditorColorPickerRouteArgs {
  const ReaderThemeEditorColorPickerRouteArgs({
    this.key,
    this.initialColor,
  });

  final _i33.Key? key;

  final _i33.Color? initialColor;

  @override
  String toString() {
    return 'ReaderThemeEditorColorPickerRouteArgs{key: $key, initialColor: $initialColor}';
  }
}

/// generated route for
/// [_i24.ReaderThemeEditorImageSelectorPage]
class ReaderThemeEditorImageSelectorRoute extends _i32.PageRouteInfo<void> {
  const ReaderThemeEditorImageSelectorRoute(
      {List<_i32.PageRouteInfo>? children})
      : super(
          ReaderThemeEditorImageSelectorRoute.name,
          initialChildren: children,
        );

  static const String name = 'ReaderThemeEditorImageSelectorRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i24.ReaderThemeEditorImageSelectorPage();
    },
  );
}

/// generated route for
/// [_i25.ReaderThemeEditorPage]
class ReaderThemeEditorRoute
    extends _i32.PageRouteInfo<ReaderThemeEditorRouteArgs> {
  ReaderThemeEditorRoute({
    _i33.Key? key,
    required _i39.Theme theme,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          ReaderThemeEditorRoute.name,
          args: ReaderThemeEditorRouteArgs(
            key: key,
            theme: theme,
          ),
          initialChildren: children,
        );

  static const String name = 'ReaderThemeEditorRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ReaderThemeEditorRouteArgs>();
      return _i25.ReaderThemeEditorPage(
        key: args.key,
        theme: args.theme,
      );
    },
  );
}

class ReaderThemeEditorRouteArgs {
  const ReaderThemeEditorRouteArgs({
    this.key,
    required this.theme,
  });

  final _i33.Key? key;

  final _i39.Theme theme;

  @override
  String toString() {
    return 'ReaderThemeEditorRouteArgs{key: $key, theme: $theme}';
  }
}

/// generated route for
/// [_i26.ReaderThemePage]
class ReaderThemeRoute extends _i32.PageRouteInfo<void> {
  const ReaderThemeRoute({List<_i32.PageRouteInfo>? children})
      : super(
          ReaderThemeRoute.name,
          initialChildren: children,
        );

  static const String name = 'ReaderThemeRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i26.ReaderThemePage();
    },
  );
}

/// generated route for
/// [_i27.SearchPage]
class SearchRoute extends _i32.PageRouteInfo<SearchRouteArgs> {
  SearchRoute({
    _i33.Key? key,
    String? credential,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          SearchRoute.name,
          args: SearchRouteArgs(
            key: key,
            credential: credential,
          ),
          initialChildren: children,
        );

  static const String name = 'SearchRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args =
          data.argsAs<SearchRouteArgs>(orElse: () => const SearchRouteArgs());
      return _i27.SearchPage(
        key: args.key,
        credential: args.credential,
      );
    },
  );
}

class SearchRouteArgs {
  const SearchRouteArgs({
    this.key,
    this.credential,
  });

  final _i33.Key? key;

  final String? credential;

  @override
  String toString() {
    return 'SearchRouteArgs{key: $key, credential: $credential}';
  }
}

/// generated route for
/// [_i28.SettingPage]
class SettingRoute extends _i32.PageRouteInfo<void> {
  const SettingRoute({List<_i32.PageRouteInfo>? children})
      : super(
          SettingRoute.name,
          initialChildren: children,
        );

  static const String name = 'SettingRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i28.SettingPage();
    },
  );
}

/// generated route for
/// [_i29.SourceFormDebugPage]
class SourceFormDebugRoute
    extends _i32.PageRouteInfo<SourceFormDebugRouteArgs> {
  SourceFormDebugRoute({
    _i33.Key? key,
    required _i40.SourceEntity source,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          SourceFormDebugRoute.name,
          args: SourceFormDebugRouteArgs(
            key: key,
            source: source,
          ),
          initialChildren: children,
        );

  static const String name = 'SourceFormDebugRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<SourceFormDebugRouteArgs>();
      return _i29.SourceFormDebugPage(
        key: args.key,
        source: args.source,
      );
    },
  );
}

class SourceFormDebugRouteArgs {
  const SourceFormDebugRouteArgs({
    this.key,
    required this.source,
  });

  final _i33.Key? key;

  final _i40.SourceEntity source;

  @override
  String toString() {
    return 'SourceFormDebugRouteArgs{key: $key, source: $source}';
  }
}

/// generated route for
/// [_i30.SourceFormPage]
class SourceFormRoute extends _i32.PageRouteInfo<SourceFormRouteArgs> {
  SourceFormRoute({
    _i33.Key? key,
    _i40.SourceEntity? source,
    List<_i32.PageRouteInfo>? children,
  }) : super(
          SourceFormRoute.name,
          args: SourceFormRouteArgs(
            key: key,
            source: source,
          ),
          initialChildren: children,
        );

  static const String name = 'SourceFormRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<SourceFormRouteArgs>(
          orElse: () => const SourceFormRouteArgs());
      return _i30.SourceFormPage(
        key: args.key,
        source: args.source,
      );
    },
  );
}

class SourceFormRouteArgs {
  const SourceFormRouteArgs({
    this.key,
    this.source,
  });

  final _i33.Key? key;

  final _i40.SourceEntity? source;

  @override
  String toString() {
    return 'SourceFormRouteArgs{key: $key, source: $source}';
  }
}

/// generated route for
/// [_i31.SourcePage]
class SourceRoute extends _i32.PageRouteInfo<void> {
  const SourceRoute({List<_i32.PageRouteInfo>? children})
      : super(
          SourceRoute.name,
          initialChildren: children,
        );

  static const String name = 'SourceRoute';

  static _i32.PageInfo page = _i32.PageInfo(
    name,
    builder: (data) {
      return const _i31.SourcePage();
    },
  );
}

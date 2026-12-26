import 'package:material_ui/material_ui.dart';

import 'reading_mode.dart';

/// User preferences stored locally on device.
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.defaultReadingMode = ReadingMode.light,
    this.defaultScrollDirection = Axis.vertical,
    this.rememberLastPage = true,
  });

  final ThemeMode themeMode;
  final ReadingMode defaultReadingMode;
  final Axis defaultScrollDirection;
  final bool rememberLastPage;

  AppSettings copyWith({
    ThemeMode? themeMode,
    ReadingMode? defaultReadingMode,
    Axis? defaultScrollDirection,
    bool? rememberLastPage,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      defaultReadingMode: defaultReadingMode ?? this.defaultReadingMode,
      defaultScrollDirection:
          defaultScrollDirection ?? this.defaultScrollDirection,
      rememberLastPage: rememberLastPage ?? this.rememberLastPage,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'themeMode': themeMode.name,
      'defaultReadingMode': defaultReadingMode.name,
      'defaultScrollDirection': defaultScrollDirection.name,
      'rememberLastPage': rememberLastPage,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final themeName = json['themeMode'] as String?;
    final scrollName = json['defaultScrollDirection'] as String?;
    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == themeName,
        orElse: () => ThemeMode.system,
      ),
      defaultReadingMode:
          ReadingMode.fromName(json['defaultReadingMode'] as String?),
      defaultScrollDirection:
          scrollName == Axis.horizontal.name ? Axis.horizontal : Axis.vertical,
      rememberLastPage: json['rememberLastPage'] as bool? ?? true,
    );
  }
}

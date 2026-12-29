import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/layout/window_layout.dart';
import 'package:postfolio/core/theme/app_theme.dart';
import 'package:postfolio/core/widgets/expressive/app_expressive_theme.dart';

/// Standard multi-platform viewport presets for responsive layout verification.
@immutable
class ViewportPreset {
  const ViewportPreset({
    required this.name,
    required this.size,
    required this.expectedWidthClass,
    required this.expectedHeightClass,
    this.textScale = 1.0,
  });

  final String name;
  final Size size;
  final WindowWidthClass expectedWidthClass;
  final WindowHeightClass expectedHeightClass;
  final double textScale;
}

abstract final class ViewportMatrix {
  static const compactPhone = ViewportPreset(
    name: 'compact phone (360x800)',
    size: Size(360, 800),
    expectedWidthClass: WindowWidthClass.compact,
    expectedHeightClass: WindowHeightClass.medium,
  );

  static const standardPhone = ViewportPreset(
    name: 'standard phone (412x915)',
    size: Size(412, 915),
    expectedWidthClass: WindowWidthClass.compact,
    expectedHeightClass: WindowHeightClass.expanded,
  );

  static const landscapePhone = ViewportPreset(
    name: 'landscape phone (800x360)',
    size: Size(800, 360),
    expectedWidthClass: WindowWidthClass.medium,
    expectedHeightClass: WindowHeightClass.compact,
  );

  static const mediumTablet = ViewportPreset(
    name: 'portrait tablet (768x1024)',
    size: Size(768, 1024),
    expectedWidthClass: WindowWidthClass.medium,
    expectedHeightClass: WindowHeightClass.expanded,
  );

  static const expandedTablet = ViewportPreset(
    name: 'landscape tablet (1024x768)',
    size: Size(1024, 768),
    expectedWidthClass: WindowWidthClass.expanded,
    expectedHeightClass: WindowHeightClass.medium,
  );

  static const largeDesktop = ViewportPreset(
    name: 'large desktop (1440x900)',
    size: Size(1440, 900),
    expectedWidthClass: WindowWidthClass.large,
    expectedHeightClass: WindowHeightClass.expanded,
  );

  static const extraLargeDesktop = ViewportPreset(
    name: 'extra-large desktop (1920x1080)',
    size: Size(1920, 1080),
    expectedWidthClass: WindowWidthClass.extraLarge,
    expectedHeightClass: WindowHeightClass.expanded,
  );

  static const compactLargeText = ViewportPreset(
    name: 'compact phone @ 2.0x text (360x800)',
    size: Size(360, 800),
    expectedWidthClass: WindowWidthClass.compact,
    expectedHeightClass: WindowHeightClass.medium,
    textScale: 2.0,
  );

  static const largeDesktopLargeText = ViewportPreset(
    name: 'large desktop @ 1.5x text (1440x900)',
    size: Size(1440, 900),
    expectedWidthClass: WindowWidthClass.large,
    expectedHeightClass: WindowHeightClass.expanded,
    textScale: 1.5,
  );

  static const List<ViewportPreset> all = [
    compactPhone,
    standardPhone,
    landscapePhone,
    mediumTablet,
    expandedTablet,
    largeDesktop,
    extraLargeDesktop,
    compactLargeText,
    largeDesktopLargeText,
  ];

  /// Pumps [child] inside a [MaterialApp] + [AppExpressiveTheme] +
  /// [WindowLayoutHost] configured to [preset] and verifies zero layout errors.
  static Future<void> pumpPreset(
    WidgetTester tester,
    ViewportPreset preset,
    Widget child,
  ) async {
    tester.view.physicalSize = preset.size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, inner) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(preset.textScale)),
          child: AppExpressiveTheme(
            child: WindowLayoutHost(child: inner ?? const SizedBox.shrink()),
          ),
        ),
        home: child,
      ),
    );
    await tester.pump();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Unexpected exception on ${preset.name}',
    );
  }
}

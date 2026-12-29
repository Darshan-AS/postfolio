import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Static architectural & design-system guardrails codified in `.agents/rules/`.
///
/// Mirrors `test/core/expressive_import_boundary_test.dart` so key invariants
/// fail fast in CI instead of regressing silently across screens and models.
void main() {
  Iterable<File> handWrittenDartFiles(String root) sync* {
    final dir = Directory(root);
    if (!dir.existsSync()) return;
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart')) continue;
      if (path.endsWith('.g.dart') || path.endsWith('.freezed.dart')) continue;
      yield entity;
    }
  }

  bool isCommentLine(String line) {
    final trimmed = line.trimLeft();
    return trimmed.startsWith('//') ||
        trimmed.startsWith('/*') ||
        trimmed.startsWith('*');
  }

  test('feature domain and data layers respect DDD import boundaries', () {
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final file in handWrittenDartFiles('lib/features')) {
      final path = file.path.replaceAll(r'\', '/');
      final isDomain = path.contains('/domain/');
      final isData = path.contains('/data/');
      if (!isDomain && !isData) continue;
      checkedFiles++;

      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (!line.startsWith('import ') && !line.startsWith('export ')) {
          continue;
        }
        if (isDomain &&
            (line.contains('/data/') || line.contains('/presentation/'))) {
          offenders.add('$path:${i + 1}: $line');
        } else if (isData && line.contains('/presentation/')) {
          offenders.add('$path:${i + 1}: $line');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'domain/ must never import data/ or presentation/, and data/ must '
          'never import presentation/ (.agents/rules/architecture.md §1).',
    );
    expect(checkedFiles, greaterThan(0));
  });

  test('pure lib/core/ subdirectories never import lib/features/', () {
    const pureCoreRoots = [
      'lib/core/bootstrap',
      'lib/core/constants',
      'lib/core/domain',
      'lib/core/enums',
      'lib/core/env',
      'lib/core/extensions',
      'lib/core/layout',
      'lib/core/models',
      'lib/core/services',
      'lib/core/theme',
      'lib/core/utils',
      'lib/core/widgets',
    ];
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final root in pureCoreRoots) {
      for (final file in handWrittenDartFiles(root)) {
        final path = file.path.replaceAll(r'\', '/');
        checkedFiles++;

        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (!line.startsWith('import ') && !line.startsWith('export ')) {
            continue;
          }
          if (line.contains('package:postfolio/features/')) {
            offenders.add('$path:${i + 1}: $line');
          }
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Core domain/model/enum/service/widget layers must never import '
          'package:postfolio/features/ (use polymorphic BaseDeposit or core '
          'record types instead).',
    );
    expect(checkedFiles, greaterThan(0));
  });

  test('only lib/core/widgets/common/app_icon.dart constructs HugeIcon(', () {
    const allowedPath = 'lib/core/widgets/common/app_icon.dart';
    final offenders = <String>[];
    var wrapperUsesIt = false;

    for (final file in handWrittenDartFiles('lib')) {
      final path = file.path.replaceAll(r'\', '/');
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (isCommentLine(line) || !line.contains('HugeIcon(')) continue;
        if (path == allowedPath) {
          wrapperUsesIt = true;
        } else {
          offenders.add('$path:${i + 1}: ${line.trim()}');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Use AppIcon ($allowedPath) instead of constructing HugeIcon(...) '
          'directly (.agents/rules/ui.md §3).',
    );
    expect(wrapperUsesIt, isTrue);
  });

  test('feature domain files never call DateTime.now()', () {
    final offenders = <String>[];
    var checkedDomainFiles = 0;

    for (final file in handWrittenDartFiles('lib/features')) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.contains('/domain/')) continue;
      checkedDomainFiles++;

      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (isCommentLine(line) || !line.contains('DateTime.now(')) continue;
        offenders.add('$path:${i + 1}: ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Pass an explicit DateTime (now / asOf) from currentDateProvider / '
          'clockProvider instead of calling DateTime.now() in domain/ '
          '(.agents/rules/architecture.md §1 & logic.md §4).',
    );
    expect(checkedDomainFiles, greaterThan(0));
  });

  test(
    'UI code does not override fontWeight directly on RobotoFlex styles',
    () {
      // Excluded: `app_typography.dart` defines the theme roles; `launch_failure_app.dart`
      // uses the system fallback font when fonts fail to load; `app_friendly_error_view.dart`
      // pairs `fontWeight` with explicit `FontVariation('wght', ...)` in its error boundary.
      const allowedPaths = {
        'lib/core/theme/app_typography.dart',
        'lib/core/bootstrap/launch_failure_app.dart',
        'lib/core/widgets/feedback/app_friendly_error_view.dart',
      };
      final offenders = <String>[];
      var checkedFiles = 0;

      for (final file in handWrittenDartFiles('lib')) {
        final path = file.path.replaceAll(r'\', '/');
        if (allowedPaths.contains(path)) continue;
        checkedFiles++;

        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (isCommentLine(line) || !line.contains('fontWeight:')) continue;
          offenders.add('$path:${i + 1}: ${line.trim()}');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'RobotoFlex binds explicit FontVariation(wght) per role, so '
            '.copyWith(fontWeight: ...) is silently ignored. Use '
            'AppTypography.emphasizedOf(context) instead (.agents/rules/ui.md §3).',
      );
      expect(checkedFiles, greaterThan(0));
    },
  );

  test('feature UI contains no hardcoded Text(...) string literals', () {
    final textLiteral = RegExp(r'''\bText\(\s*(['"])([^'"]{2,})\1''');
    const allowedSymbols = {'*', '•', '·', '-', '/', ':', '₹', '%', '?', '—'};
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final file in handWrittenDartFiles('lib/features')) {
      final path = file.path.replaceAll(r'\', '/');
      checkedFiles++;
      final content = file.readAsStringSync();
      for (final match in textLiteral.allMatches(content)) {
        final value = match.group(2)!;
        if (value.contains(r'$') || allowedSymbols.contains(value.trim())) {
          continue;
        }
        final line =
            '\n'.allMatches(content.substring(0, match.start)).length + 1;
        offenders.add(
          '$path:$line: Text(${match.group(1)}$value${match.group(1)})',
        );
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'All user-facing strings in lib/features/ must be localized via Slang '
          '(`t.*`) (.agents/rules/ui.md §3).',
    );
    expect(checkedFiles, greaterThan(0));
  });

  test('feature UI uses design tokens instead of raw numeric EdgeInsets/SizedBox/BorderRadius', () {
    final rawNumericSpacing = RegExp(
      r'(?:EdgeInsets\.\w+|SizedBox|BorderRadius\.circular)\([^)]*\b(?:[2-9]|[1-9][0-9]+)(?:\.\d+)?\b',
    );
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final file in handWrittenDartFiles('lib/features')) {
      final path = file.path.replaceAll(r'\', '/');
      checkedFiles++;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (isCommentLine(line)) continue;
        if (!rawNumericSpacing.hasMatch(line)) continue;
        if (line.contains('AppDimensions') ||
            line.contains('AppShapes') ||
            line.contains('AppSpacings')) {
          continue;
        }
        offenders.add('$path:${i + 1}: ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Use AppDimensions, AppSpacings, or AppShapes tokens instead of raw '
          'numeric spacing/radii in lib/features/ (.agents/rules/ui.md §3).',
    );
    expect(checkedFiles, greaterThan(0));
  });

  test(
    'feature UI uses App* wrappers instead of bypassed Material primitives',
    () {
      final bypassedPrimitive = RegExp(
        r'\b(?:Card|ListTile|ExpansionTile|Divider|showDialog|showModalBottomSheet|AlertDialog|MenuAnchor|PopupMenuButton)\(',
      );
      final offenders = <String>[];
      var checkedFiles = 0;

      for (final file in handWrittenDartFiles('lib/features')) {
        final path = file.path.replaceAll(r'\', '/');
        checkedFiles++;
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (isCommentLine(line)) continue;
          if (!bypassedPrimitive.hasMatch(line)) continue;
          offenders.add('$path:${i + 1}: ${line.trim()}');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'Use AppGroup/AppGroupTile, AppDialogs, AppAdaptiveSheet, and AppMenu '
            'instead of raw Material primitives in lib/features/ '
            '(.agents/rules/ui.md §3–§5).',
      );
      expect(checkedFiles, greaterThan(0));
    },
  );

  test('async @riverpod providers do not call ref.watch(...) after await without a ref.mounted guard', () {
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final file in handWrittenDartFiles('lib')) {
      final path = file.path.replaceAll(r'\', '/');
      final content = file.readAsStringSync();
      if (!content.contains('@riverpod') && !content.contains('@Riverpod')) {
        continue;
      }
      checkedFiles++;

      final lines = content.split('\n');
      var inAsyncFn = false;
      var braceDepth = 0;
      var seenAwait = false;
      var guardedSinceAwait = false;

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final trimmed = line.trim();
        if (isCommentLine(line)) continue;

        if (!inAsyncFn &&
            trimmed.endsWith('async {') &&
            !trimmed.startsWith('if ')) {
          inAsyncFn = true;
          braceDepth =
              '{'.allMatches(line).length - '}'.allMatches(line).length;
          seenAwait = false;
          guardedSinceAwait = false;
          continue;
        }

        if (inAsyncFn) {
          if (trimmed.contains('ref.mounted')) {
            guardedSinceAwait = true;
          }
          if (trimmed.contains('await ')) {
            if (seenAwait &&
                !guardedSinceAwait &&
                trimmed.contains('ref.watch(')) {
              offenders.add('$path:${i + 1}: $trimmed');
            }
            seenAwait = true;
            guardedSinceAwait = false;
          } else if (seenAwait &&
              !guardedSinceAwait &&
              trimmed.contains('ref.watch(')) {
            offenders.add('$path:${i + 1}: $trimmed');
          }
          braceDepth +=
              '{'.allMatches(line).length - '}'.allMatches(line).length;
          if (braceDepth <= 0) {
            inAsyncFn = false;
          }
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Capture unconditional ref.watch(...) calls before the first await '
          'and guard conditional post-await ref.watch(...) with `if (!ref.mounted)` '
          'to prevent Riverpod 3 UnmountedRefException '
          '(.agents/rules/architecture.md §1).',
    );
    expect(checkedFiles, greaterThan(0));
  });

  test('feature controllers throw Exception (never Error) on expected Failure branches', () {
    final errorThrow = RegExp(
      r'\bthrow\s+(?:StateError|ArgumentError|AssertionError|UnsupportedError|RangeError)\b',
    );
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final file in handWrittenDartFiles('lib/features')) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.contains('/presentation/controllers/')) continue;
      checkedFiles++;

      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (isCommentLine(line)) continue;
        if (!errorThrow.hasMatch(line)) continue;

        var inFailureBranch = line.contains('Failure');
        var inspected = 0;
        for (var j = i - 1; j >= 0 && !inFailureBranch && inspected < 5; j--) {
          final prev = lines[j].trim();
          if (prev.isEmpty || isCommentLine(prev)) continue;
          inspected++;
          if (prev.contains('Failure')) {
            inFailureBranch = true;
            break;
          }
          if (prev.contains('Success') || prev.endsWith('}')) {
            break;
          }
        }
        if (inFailureBranch) {
          offenders.add('$path:${i + 1}: ${line.trim()}');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Controllers must throw Exception (or a domain *Exception) on expected '
          'Failure results so AppProviderObserver reports only unexpected Dart '
          'Errors (.agents/rules/architecture.md §3).',
    );
    expect(checkedFiles, greaterThan(0));
  });

  test(
    'pubspec.yaml exact-pins prerelease dependencies without range constraints',
    () {
      final depLine = RegExp(r'^  ([a-z0-9_]+):\s*(.*)$');
      final prereleaseRange = RegExp(
        r'''^['"]?(?:\^|[<>]=?).*\d+\.\d+\.\d+-[0-9A-Za-z]''',
      );

      final lines = File('pubspec.yaml').readAsLinesSync();
      final rangePrereleases = <String>[];
      var inDepSection = false;
      var checkedDeps = 0;

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('#')) continue;
        if (line.startsWith('dependencies:') ||
            line.startsWith('dev_dependencies:') ||
            line.startsWith('dependency_overrides:')) {
          inDepSection = true;
          continue;
        }
        if (inDepSection && line.isNotEmpty && !line.startsWith(' ')) {
          inDepSection = false;
          continue;
        }
        if (!inDepSection) continue;

        final match = depLine.firstMatch(line);
        if (match == null) continue;
        checkedDeps++;
        final name = match.group(1)!;
        final constraint = match.group(2)!.split('#').first.trim();
        if (prereleaseRange.hasMatch(constraint)) {
          rangePrereleases.add('pubspec.yaml:${i + 1}: $name: $constraint');
        }
      }

      expect(checkedDeps, greaterThan(0));
      expect(
        rangePrereleases,
        isEmpty,
        reason:
            'Prerelease dependencies must be exact-pinned without ^ or range '
            'constraints in pubspec.yaml to prevent silent breaking pulls.',
      );
    },
  );

  test('firebase.json preserves content-hash revalidation and non-immutable canvaskit caching', () {
    final json = jsonDecode(
      File('firebase.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final hosting = json['hosting']! as Map<String, Object?>;
    final ignores = (hosting['ignore']! as List<Object?>).cast<String>();
    expect(ignores, containsAll(const ['**/*.symbols', 'flutter.js.map']));

    final headerBlocks = (hosting['headers']! as List<Object?>)
        .cast<Map<String, Object?>>();

    String? cacheControlFor(bool Function(Map<String, Object?>) match) {
      for (final block in headerBlocks) {
        if (!match(block)) continue;
        final headers = (block['headers']! as List<Object?>)
            .cast<Map<String, Object?>>();
        for (final h in headers) {
          if (h['key'] == 'Cache-Control') return h['value']! as String;
        }
      }
      return null;
    }

    final rootCache = cacheControlFor((b) => b['source'] == '/');
    expect(rootCache, isNotNull);
    expect(rootCache, contains('max-age=0'));
    expect(rootCache, isNot(contains('immutable')));

    final entrypointCache = cacheControlFor((b) {
      final source = b['source'] as String? ?? '';
      return source.contains('index.html') &&
          source.contains('flutter_bootstrap.js') &&
          source.contains('precache_manifest.json');
    });
    expect(entrypointCache, isNotNull);
    expect(entrypointCache, contains('max-age=0'));
    expect(entrypointCache, isNot(contains('immutable')));

    final canvaskitCache = cacheControlFor(
      (b) => b['source'] == '/canvaskit/**',
    );
    expect(canvaskitCache, isNotNull);
    expect(canvaskitCache, isNot(contains('immutable')));
  });

  test('only lib/core/widgets/layout/adaptive_grid.dart imports flutter_staggered_grid_view', () {
    const allowedPath = 'lib/core/widgets/layout/adaptive_grid.dart';
    final offenders = <String>[];
    var wrapperUsesIt = false;

    for (final file in handWrittenDartFiles('lib')) {
      final path = file.path.replaceAll(r'\', '/');
      final importsIt = file.readAsLinesSync().any(
        (line) =>
            (line.startsWith('import ') || line.startsWith('export ')) &&
            line.contains('package:flutter_staggered_grid_view/'),
      );
      if (!importsIt) continue;
      if (path == allowedPath) {
        wrapperUsesIt = true;
      } else {
        offenders.add(path);
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Use AppAdaptiveSliverGrid ($allowedPath) instead '
          'of importing flutter_staggered_grid_view directly (.agents/rules/ui.md §1).',
    );
    expect(wrapperUsesIt, isTrue);
  });

  test('feature UI uses WindowLayout / canonical layout templates instead of raw breakpoint checks', () {
    // Pure scroll-morphing geometry engine for the Monthly Hub 7-slot dock.
    const allowedPaths = {
      'lib/features/recurring_deposits/presentation/widgets/rd_hub_layout.dart',
      'lib/features/recurring_deposits/presentation/widgets/rd_hub_header.dart',
      'lib/features/recurring_deposits/presentation/widgets/rd_monthly_operations_view.dart',
    };
    final rawBreakpointPattern = RegExp(
      r'MediaQuery\.(?:sizeOf\(context\)\.width|of\(context\)\.size)|AppDimensions\.breakpoint(?:Tablet|Large|ExtraLarge|ShortHeight|ExpandedHeight)',
    );
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final file in handWrittenDartFiles('lib/features')) {
      final path = file.path.replaceAll(r'\', '/');
      if (allowedPaths.contains(path)) continue;
      checkedFiles++;

      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (isCommentLine(line)) continue;
        if (!rawBreakpointPattern.hasMatch(line)) continue;
        offenders.add('$path:${i + 1}: ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Use WindowLayout (lib/core/layout/window_layout.dart) and canonical '
          'layout templates (AppPageContainer, AdaptivePair, AppAdaptiveSliverGrid, '
          'SupportingPaneScaffold, ListDetailScaffold) instead of raw width/breakpoint '
          'branching in lib/features/ (.agents/rules/ui.md §1).',
    );
    expect(checkedFiles, greaterThan(0));
  });

  test('Tier 1 core widget primitives never import Tier 2 page shells', () {
    const tierOneRoots = [
      'lib/core/widgets/common',
      'lib/core/widgets/domain',
      'lib/core/widgets/entity',
      'lib/core/widgets/expressive',
      'lib/core/widgets/feedback',
      'lib/core/widgets/forms',
      'lib/core/widgets/layout',
    ];
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final root in tierOneRoots) {
      for (final file in handWrittenDartFiles(root)) {
        final path = file.path.replaceAll(r'\', '/');
        checkedFiles++;
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (!line.startsWith('import ') && !line.startsWith('export ')) {
            continue;
          }
          if (line.contains('package:postfolio/core/widgets/shells/')) {
            offenders.add('$path:${i + 1}: $line');
          }
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Tier 1 core primitives/components ($tierOneRoots) must not import '
          'Tier 2 macro shells (lib/core/widgets/shells/) so layout dependencies '
          'stay strictly one-way.',
    );
    expect(checkedFiles, greaterThan(0));
  });

  test('Tier 3 feature widgets adapt via container constraints instead of WindowLayout width classes or global sheet height', () {
    // Pure scroll-morphing geometry engine for the Monthly Hub 7-slot dock.
    const allowedPaths = {
      'lib/features/recurring_deposits/presentation/widgets/rd_hub_layout.dart',
      'lib/features/recurring_deposits/presentation/widgets/rd_hub_header.dart',
      'lib/features/recurring_deposits/presentation/widgets/rd_monthly_operations_view.dart',
    };
    final leakedViewportPattern = RegExp(
      r'WindowLayout\.(?:of|widthClassOf)\(|MediaQuery\.sizeOf\(context\)\.height',
    );
    final offenders = <String>[];
    var checkedFiles = 0;

    for (final file in handWrittenDartFiles('lib/features')) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.contains('/presentation/widgets/')) continue;
      if (allowedPaths.contains(path)) continue;
      checkedFiles++;

      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (isCommentLine(line)) continue;
        if (!leakedViewportPattern.hasMatch(line)) continue;
        offenders.add('$path:${i + 1}: ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Tier 3 feature widgets under presentation/widgets/ must adapt via '
          'LayoutBuilder (container queries) or AppAdaptiveSheet height caps '
          'rather than reading WindowLayout.of/widthClassOf or '
          'MediaQuery.sizeOf(context).height directly.',
    );
    expect(checkedFiles, greaterThan(0));
  });
}

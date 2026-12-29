import 'package:material_ui/material_ui.dart';
import 'package:postfolio/core/theme/app_dimensions.dart';
import 'package:postfolio/core/widgets/layout/app_bar_title.dart';
import 'package:postfolio/core/widgets/layout/app_page_container.dart';
import 'package:postfolio/core/widgets/shells/app_scroll_page.dart';
import 'package:postfolio/features/settings/presentation/widgets/settings_sections.dart';
import 'package:postfolio/i18n/strings.g.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: AppBarTitle(t.settings.title)),
      body: AppScrollPage(
        width: AppPageWidth.reading,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SettingsAppearanceSection(),
            AppSpacings.gapLg,
            const SettingsPreferencesSection(),
            AppSpacings.gapLg,
            const SettingsSupportSection(),
            AppSpacings.gapLg,
            Text(
              t.settings.independentDisclaimer,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

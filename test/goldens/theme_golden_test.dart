@Tags(['golden'])
library;

import 'package:comeeti_online/core/theme/app_theme.dart';
import 'package:comeeti_online/core/widgets/demo_banner.dart';
import 'package:comeeti_online/core/widgets/state_views.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Theme reference sheet. Regenerate with:
///   flutter test --update-goldens --tags golden
/// Goldens are platform-sensitive, so CI skips them (see ci.yml).
class _ThemeSheet extends StatelessWidget {
  const _ThemeSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prize = theme.extension<PrizeColors>()!;
    return Padding(
      padding: const EdgeInsets.all(Spacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Display 28', style: theme.textTheme.headlineSmall),
          Text('Title 20', style: theme.textTheme.titleLarge),
          Text('Body 16', style: theme.textTheme.bodyLarge),
          Text('Label 14', style: theme.textTheme.labelLarge),
          Text('Caption 12', style: theme.textTheme.bodySmall),
          const SizedBox(height: Spacing.m),
          FilledButton(onPressed: () {}, child: const Text('Filled')),
          const SizedBox(height: Spacing.s),
          OutlinedButton(onPressed: () {}, child: const Text('Outlined')),
          const SizedBox(height: Spacing.m),
          const DemoModeBanner(),
          const SizedBox(height: Spacing.m),
          Row(
            children: [
              const DemoBadge(),
              const SizedBox(width: Spacing.s),
              Text(
                'Rs 150,000',
                style: theme.textTheme.titleLarge?.copyWith(color: prize.prize),
              ),
            ],
          ),
          const SizedBox(
            height: 260,
            child: EmptyView(
              icon: Icons.emoji_events_outlined,
              title: 'Empty title',
              message: 'Empty message',
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    testWidgets('theme sheet ($name)', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(wrap(const _ThemeSheet(), theme: theme));
      await expectLater(
        find.byType(_ThemeSheet),
        matchesGoldenFile('theme_$name.png'),
      );
    });
  }
}

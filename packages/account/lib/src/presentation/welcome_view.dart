import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../application/account_controller.dart';
import '../application/sign_in_controller.dart';

/// The first screen without an account. Continuing chooses the language.
class WelcomeView extends ConsumerWidget {
  const WelcomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final (title, body, map) = switch (ref.watch(accountAppProvider)) {
      AccountApp.rider => (
        text.riderHomeTitle,
        text.welcomeRiderBody,
        MapPicture.route(
          downtown: text.mapDowntown,
          nile: text.mapNile,
          maadi: text.mapMaadi,
        ),
      ),
      AccountApp.driver => (
        text.driverHomeTitle,
        text.welcomeDriverBody,
        const MapPicture.position(),
      ),
    };

    void choose(Locale locale) {
      ref.read(localeControllerProvider.notifier).choose(locale);
      ref.read(signInControllerProvider.notifier).start();
    }

    const english = Locale('en');
    const arabic = Locale('ar');
    final englishLabel = Text(text.continueInEnglish, locale: english);
    final arabicLabel = Text(text.continueInArabic, locale: arabic);
    // The language on screen comes first.
    final (
      first,
      firstLabel,
      second,
      secondLabel,
    ) = Localizations.localeOf(context).languageCode == 'ar'
        ? (arabic, arabicLabel, english, englishLabel)
        : (english, englishLabel, arabic, arabicLabel);

    final colors = FourBColors.of(context);
    final styles = Theme.of(context).textTheme;
    return ColoredBox(
      color: colors.surfaceSheet,
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 180),
                    child: ExcludeSemantics(child: map),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceSheet,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(FourBRadius.xl),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.sheetShadow,
                        offset: const Offset(0, -4),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        FourBSpacing.screenEdge,
                        FourBSpacing.s12,
                        FourBSpacing.screenEdge,
                        FourBSpacing.s16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: ShapeDecoration(
                                color: colors.borderStrong,
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(height: FourBSpacing.s16),
                          const _Logo(),
                          const SizedBox(height: FourBSpacing.s16),
                          Semantics(
                            header: true,
                            child: Text(title, style: styles.titleLarge),
                          ),
                          const SizedBox(height: FourBSpacing.s8),
                          Text(
                            body,
                            style: styles.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: FourBSpacing.s16),
                          FilledButton(
                            onPressed: () => choose(first),
                            child: firstLabel,
                          ),
                          const SizedBox(height: FourBSpacing.s16),
                          OutlinedButton(
                            onPressed: () => choose(second),
                            child: secondLabel,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        width: 88,
        height: 88,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.brandDefault,
          borderRadius: BorderRadius.circular(FourBRadius.xl),
        ),
        child: Text(
          '4B',
          // A picture of the name, so it keeps its size.
          textScaler: TextScaler.noScaling,
          style: FourBType.display.copyWith(color: colors.brandOn),
        ),
      ),
    );
  }
}

import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where the map, the search and the routes come from. Their licences ask for
/// these names, with links, wherever their data shows.
final mapSources = [
  ('OpenStreetMap', Uri.https('www.openstreetmap.org', '/copyright')),
  ('OpenMapTiles', Uri.https('openmaptiles.org')),
  ('OpenFreeMap', Uri.https('openfreemap.org')),
  ('Geoapify', Uri.https('www.geoapify.com')),
];

/// The names in one line. It opens a list with the links.
class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: colors.textSecondary);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => _showSources(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: minTapTarget),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceSheet,
                borderRadius: BorderRadius.circular(FourBRadius.sm),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FourBSpacing.s8,
                  vertical: FourBSpacing.s4,
                ),
                child: Text(
                  '© ${mapSources.map((source) => source.$1).join(', ')}',
                  // Names of companies, which read the same way in Arabic.
                  textDirection: TextDirection.ltr,
                  style: style,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _showSources(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: FourBSpacing.screenEdge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              AppLocalizations.of(context).mapSourcesTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final (name, link) in mapSources)
            ListRow(
              icon: LucideIcons.map,
              title: name,
              inCard: false,
              onTap: () =>
                  launchUrl(link, mode: LaunchMode.externalApplication),
            ),
          const SizedBox(height: FourBSpacing.s16),
        ],
      ),
    ),
  ),
);

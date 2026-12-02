import 'package:material_ui/material_ui.dart';

import 'kumiko_theme.dart';
import 'theme_ornament.dart';

/// The same card bounds for pending and settled interactions.
class InteractionCard extends StatelessWidget {
  const InteractionCard({
    super.key,
    required this.attention,
    required this.child,
  });

  final bool attention;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = KumikoTheme.of(context);
    final content = Padding(
      padding: EdgeInsets.all(theme.spacing.sm),
      child: child,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      color: attention ? theme.surfaces.attention : theme.surfaces.raised,
      child: attention ? ThemeOrnament(child: content) : content,
    );
  }
}

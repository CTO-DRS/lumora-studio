import 'package:lumora/core/ui/lumora_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The Lumora Studio app icon as a rounded tile with a hairline frame.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 44});

  static const asset = 'assets/branding/app_icon.png';

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: context.lumora.hairline),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
        ),
      ),
    );
  }
}

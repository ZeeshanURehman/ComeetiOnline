import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/decor.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/prize_art.dart';

/// Sage studio panel with the prize illustration floating over a white
/// podium, inside an orbit ring. Shared by the details hero and banners.
/// The Hero tag lets the art fly from Home into the details page.
class ProductStage extends StatelessWidget {
  const ProductStage({
    super.key,
    required this.competitionId,
    required this.prizeTitle,
    this.podium = true,
  });

  final String competitionId;
  final String prizeTitle;
  final bool podium;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final art = c.maxHeight * 0.68;
        return Stack(
          alignment: Alignment.center,
          children: [
            if (podium)
              Positioned(
                bottom: c.maxHeight * 0.06,
                child: Podium(width: art * 1.05),
              ),
            Positioned(
              top: c.maxHeight * 0.06,
              child: FloatingY(
                distance: 5,
                child: Hero(
                  tag: 'prize-art-$competitionId',
                  child: OrbitRing(
                    widthFactor: 1.1,
                    heightFactor: 0.3,
                    yOffset: 0.18,
                    child: PrizeArt(
                      kind: prizeKindFor(prizeTitle),
                      size: art,
                      shadow: !podium,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The sage gradient used behind product art.
const sageStudio = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
  ),
);

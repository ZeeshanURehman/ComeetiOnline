@Tags(['preview'])
library;

import 'package:comeeti_online/core/widgets/prize_art.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_util.dart';

/// Renders every code-drawn prize illustration to build/previews/prizes.png.
void main() {
  testWidgets('prize art', (tester) async {
    tester.view.physicalSize = const Size(1200, 220);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          child: Container(
            color: const Color(0xFFDFEBE0),
            child: Row(
              children: [
                for (final k in PrizeKind.values) PrizeArt(kind: k, size: 200),
              ],
            ),
          ),
        ),
      ),
    );
    await savePreview(tester, find.byType(Row), 'prizes');
  });
}

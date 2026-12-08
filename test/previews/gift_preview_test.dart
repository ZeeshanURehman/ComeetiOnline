@Tags(['preview'])
library;

import 'package:comeeti_online/core/widgets/gift_box.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'preview_util.dart';

void main() {
  testWidgets('gift box states', (tester) async {
    await loadAppFonts();
    tester.view.physicalSize = const Size(1200, 340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          child: Container(
            color: Colors.white,
            child: const Row(
              children: [
                GiftBox(yaw: -0.9, size: 240),
                GiftBox(size: 240),
                GiftBox(
                  yaw: -0.2,
                  ribbon: 0.5,
                  bowLoosen: 0.7,
                  bow: 0.6,
                  size: 240,
                ),
                GiftBox(
                  yaw: -0.25,
                  ribbon: 0,
                  bow: 0,
                  lidAngle: 0.06,
                  lidLift: 0.25,
                  glow: 0.6,
                  size: 240,
                ),
                GiftBox(
                  yaw: -0.25,
                  ribbon: 0,
                  bow: 0,
                  lidAngle: 0.12,
                  lidLift: 0.5,
                  glow: 1,
                  size: 240,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await savePreview(tester, find.byType(Row), 'gift_states');
  });
}

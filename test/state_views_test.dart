import 'package:comeeti_online/core/widgets/state_views.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  Widget view(AsyncValue<List<int>> value, {VoidCallback? onRetry}) => wrap(
    AsyncValueView<List<int>>(
      value: value,
      onRetry: onRetry ?? () {},
      isEmpty: (items) => items.isEmpty,
      empty: const Text('nothing here'),
      data: (items) => Text('items: ${items.length}'),
    ),
  );

  testWidgets('loading shows a labelled progress indicator', (tester) async {
    await tester.pumpWidget(view(const AsyncLoading()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
  });

  testWidgets('data and empty data', (tester) async {
    await tester.pumpWidget(view(const AsyncData([1, 2])));
    expect(find.text('items: 2'), findsOneWidget);

    await tester.pumpWidget(view(const AsyncData([])));
    expect(find.text('nothing here'), findsOneWidget);
  });

  testWidgets('error shows a plain message and Retry, never the raw error', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      view(
        AsyncError(Exception('PGRST301 secret detail'), StackTrace.empty),
        onRetry: () => retries++,
      ),
    );
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('PGRST301'), findsNothing);

    await tester.tap(find.text('Retry'));
    expect(retries, 1);
  });

  testWidgets('empty view shows its single action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      wrap(
        EmptyView(
          icon: Icons.inbox,
          title: 'Empty',
          message: 'Nothing yet',
          actionLabel: 'Do it',
          onAction: () => tapped = true,
        ),
      ),
    );
    await tester.tap(find.text('Do it'));
    expect(tapped, isTrue);
  });
}

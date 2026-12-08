import 'package:comeeti_online/app/routes.dart';
import 'package:comeeti_online/core/widgets/otp_input.dart';
import 'package:comeeti_online/data/demo/demo_backend.dart';
import 'package:comeeti_online/data/session/account_status.dart';
import 'package:comeeti_online/features/account_status/account_status_screen.dart';
import 'package:comeeti_online/features/auth/sign_in_screen.dart';
import 'package:comeeti_online/features/competitions/competition_details_screen.dart';
import 'package:comeeti_online/features/support/support_screens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  // Let the scroll take effect before computing where to tap.
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<ProviderContainer> approvedApp(WidgetTester tester) async {
  usePhoneSurface(tester);
  final container = await pumpApp(
    tester,
    onboardingSeen: true,
    overrides: fakePhotoOverrides(),
  );
  container.read(demoBackendProvider).signInAs(AccountStatus.approved);
  await tester.pumpAndSettle();
  return container;
}

Finder navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void main() {
  testWidgets('join a competition from Home; it appears in My Games', (
    tester,
  ) async {
    await approvedApp(tester);

    expect(find.text('Featured'), findsOneWidget);
    expect(find.text('Available competitions'), findsOneWidget);

    // The Featured card at the top of Home.
    await tap(tester, find.text('55-inch 4K Smart TV').first);
    expect(find.byType(CompetitionDetailsScreen), findsOneWidget);
    expect(find.text('Rs 150,000'), findsOneWidget);
    // The main action is pinned under the page; the rules scroll.
    expect(find.widgetWithText(FilledButton, 'Participate'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Free to enter. Nothing to buy.'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Free to enter. Nothing to buy.'), findsOneWidget);
    expect(find.text('Demo'), findsWidgets);

    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Participate'),
          )
          .onPressed,
      isNotNull,
      reason: 'an open competition can be joined',
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Participate'));
    expect(find.text('Join this competition?'), findsOneWidget);
    expect(
      find.text('This is a demo competition. No real prize will be awarded.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Join competition'));

    expect(find.text("You're in!"), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('CO-DEMO-'),
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Done'));

    await tester.scrollUntilVisible(
      find.text('Your entry'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Your entry'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Participating'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.widgetWithText(FilledButton, 'Participating'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Participating'),
          )
          .onPressed,
      isNull,
      reason: 'cannot join twice',
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, navTab('My Games'));
    expect(find.text('55-inch 4K Smart TV'), findsOneWidget);
    expect(find.textContaining('Ref. CO-DEMO-'), findsOneWidget);
  });

  testWidgets('filters show upcoming and closed competitions', (tester) async {
    await approvedApp(tester);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Upcoming'));
    expect(find.text('Flagship Smartphone'), findsWidgets);
    expect(find.textContaining('Opens '), findsWidgets);

    await tap(tester, find.widgetWithText(ChoiceChip, 'Closed'));
    expect(find.text('14-inch Laptop'), findsOneWidget);
    expect(find.text('Result published'), findsOneWidget);
  });

  testWidgets('results show the winner and a demo label', (tester) async {
    await approvedApp(tester);
    await tap(tester, navTab('Results'));
    expect(find.text('Winner: Ali K., Lahore'), findsOneWidget);
    expect(find.text('Demo result. No prize is awarded.'), findsOneWidget);
  });

  testWidgets('the bell shows unread notifications until marked read', (
    tester,
  ) async {
    await approvedApp(tester);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('2')),
      findsOneWidget,
    );

    await tap(tester, find.byTooltip('Notifications'));
    expect(find.text('Your account is approved'), findsOneWidget);
    await tap(tester, find.text('Mark all as read'));
    expect(find.text('Mark all as read'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('2')),
      findsNothing,
    );
  });

  testWidgets('support: send a request and read it back', (tester) async {
    await approvedApp(tester);
    await tap(tester, navTab('Profile'));
    await tap(tester, find.text('Support and help'));
    expect(find.text('Common questions'), findsOneWidget);
    expect(find.text('No requests yet.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject'),
      'Cannot see my entry',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Message'),
      'I joined but it is not listed.',
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Send'));
    expect(find.text('Message sent. We will reply here.'), findsOneWidget);

    await tap(tester, find.text('Cannot see my entry'));
    expect(find.byType(TicketScreen), findsOneWidget);
    expect(find.text('I joined but it is not listed.'), findsOneWidget);
  });

  testWidgets('delete account needs confirmation and a WhatsApp code', (
    tester,
  ) async {
    await approvedApp(tester);
    await tap(tester, navTab('Profile'));
    await tap(tester, find.text('Delete account'));

    final sendCode = find.widgetWithText(
      FilledButton,
      'Send code to my WhatsApp',
    );
    expect(tester.widget<FilledButton>(sendCode).onPressed, isNull);
    await tap(tester, find.text('I understand this cannot be undone'));
    await tap(tester, sendCode);

    await tester.enterText(find.byType(OtpInput), DemoBackend.demoCode);
    await tap(tester, find.widgetWithText(FilledButton, 'Delete my account'));
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('users waiting for review can still contact support', (
    tester,
  ) async {
    usePhoneSurface(tester);
    final container = await pumpApp(tester, onboardingSeen: true);
    container.read(demoBackendProvider).signInAs(AccountStatus.cnicPending);
    await tester.pumpAndSettle();
    expect(find.byType(AccountStatusScreen), findsOneWidget);

    await tap(tester, find.text('Contact support'));
    expect(find.byType(SupportScreen), findsOneWidget);
  });

  test('help and legal pages are reachable for every account', () {
    expect(AppRoutes.isHelp('/support'), isTrue);
    expect(AppRoutes.isHelp('/support/abc'), isTrue);
    expect(AppRoutes.isHelp('/legal/privacy'), isTrue);
    expect(AppRoutes.isHelp('/supportx'), isFalse);
    expect(AppRoutes.isHelp('/competitions/1'), isFalse);
  });
}

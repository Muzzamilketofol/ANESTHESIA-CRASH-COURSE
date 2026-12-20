import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:szabmu_mcq_bank/onboarding_screen.dart';
import 'package:szabmu_mcq_bank/login_screen.dart';
import 'package:szabmu_mcq_bank/quiz/quiz_widgets.dart';
import 'package:szabmu_mcq_bank/study_home.dart';

void main() {
  final viewports = [
    (name: 'small phone', size: const Size(320, 568), scale: 2.0),
    (name: 'phone landscape', size: const Size(568, 320), scale: 1.0),
    (name: 'tablet portrait', size: const Size(768, 1024), scale: 1.0),
    (name: 'tablet landscape', size: const Size(1024, 768), scale: 1.0),
  ];

  for (final viewport in viewports) {
    testWidgets('onboarding remains navigable on ${viewport.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport.size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(viewport.scale)),
            child: child!,
          ),
          home: const OnboardingScreen(),
        ),
      );

      for (var slide = 1; slide < 3; slide++) {
        expect(find.text('Skip intro').hitTestable(), findsOneWidget);
        expect(find.text('Next').hitTestable(), findsOneWidget);
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Get started').hitTestable(), findsOneWidget);
    });
  }

  testWidgets(
    'sign-in fields and account creation stay usable on a small phone',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

      expect(find.text('Email address'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(find.byTooltip('Hide password'), findsOneWidget);

      final create = find.text('Create an account');
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(find.text('Full name'), findsOneWidget);
      expect(find.text('Phone number'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [const Size(320, 568), const Size(1024, 768)]) {
    testWidgets(
      'study home actions reach the corresponding callbacks at ${size.width}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final tapped = <String>[];
        StudyEntry entry(String title, String description) => StudyEntry(
          title: title,
          detail: description,
          icon: Icons.menu_book_outlined,
          onTap: () => tapped.add(title),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StudyHome(
                books: [entry('Respiratory Physiology', '14 chapters')],
                practice: [
                  entry('Review last mock', 'Retry questions you missed'),
                ],
                sessions: [
                  entry('Neurologic Physiology and Anesthesia', 'Brain Hall'),
                ],
                focus: entry('Daily review', 'Review with spaced repetition'),
                onRefresh: () async {},
              ),
            ),
          ),
        );
        for (final title in [
          'Daily review',
          'Review last mock',
          'Respiratory Physiology',
        ]) {
          final item = find.text(title);
          await tester.ensureVisible(item);
          await tester.tap(item);
          await tester.pumpAndSettle();
        }
        expect(tapped, [
          'Daily review',
          'Review last mock',
          'Respiratory Physiology',
        ]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('mock options hide feedback and study options show the result', (
    tester,
  ) async {
    Future<void> render(bool mock) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuizOptionCard(
            option: 'B) Second choice',
            index: 1,
            isSelected: true,
            hasAnswered: true,
            isMockExam: mock,
            isCorrect: true,
            onTap: () {},
          ),
        ),
      ),
    );
    await render(true);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Second choice'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsNothing);
    await render(false);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
  });
}

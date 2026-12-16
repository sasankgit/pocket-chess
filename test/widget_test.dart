import 'dart:ui' show ImageByteFormat;

import 'package:chess2player/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';

const _gameImageKey = ValueKey('game image');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        MethodChannel(
          'plugins.flutter.io/google_mobile_ads',
          StandardMethodCodec(AdMessageCodec()),
        ),
        (call) async => null,
      );

  testWidgets('White pawns render a solid white head and body', (tester) async {
    await _openBoard(tester);
    final imageFinder = find.byKey(_gameImageKey);
    final boundary = tester.renderObject<RenderRepaintBoundary>(imageFinder);
    final pawnCenter =
        tester.getCenter(find.byKey(const ValueKey('d2'))) -
        tester.getTopLeft(imageFinder);

    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final pixels = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
      for (final point in [pawnCenter, pawnCenter.translate(0, -9)]) {
        final index = (point.dy.toInt() * image.width + point.dx.toInt()) * 4;
        expect(pixels.getUint32(index), 0xFFFFFFFF);
      }
      image.dispose();
    });
  });

  testWidgets('Computer replies and a new game clears the pending turn', (
    tester,
  ) async {
    await _openBoard(tester, vsComputer: true);
    await tester.runAsync(() async {
      await _play(tester, 'e2', 'e4');
      final deadline = Stopwatch()..start();
      while (find.text('2 moves').evaluate().isEmpty &&
          deadline.elapsed < const Duration(seconds: 3)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    expect(find.text('2 moves'), findsOneWidget);
    expect(find.text('White to move'), findsOneWidget);

    // Keep the reply in the test's async zone while resetting the board.
    await _play(tester, 'd2', 'd4');
    expect(find.text('Computer is thinking…'), findsOneWidget);
    await tester.tap(find.text('New game'));
    await tester.pumpAndSettle();
    expect(find.text('0 moves'), findsOneWidget);
    expect(find.text('White to move'), findsOneWidget);
  });

  testWidgets('Check warns the checked side and highlights its king', (
    tester,
  ) async {
    await _openBoard(tester);
    await _play(tester, 'e2', 'e4');
    await _play(tester, 'e7', 'e5');
    await _play(tester, 'd1', 'h5');
    await _play(tester, 'b8', 'c6');
    await _play(tester, 'h5', 'f7');

    expect(find.text('Check!'), findsOneWidget);
    expect(find.text('Black’s king is under attack.'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Black to move · Check!'), findsOneWidget);
    final checkedSquare = find.descendant(
      of: find.byKey(const ValueKey('e8')),
      matching: find.byType(Container),
    );
    expect(
      tester.widget<Container>(checkedSquare.first).color,
      const Color(0xFFDB7464),
    );

    await _play(tester, 'e8', 'f7');
    expect(find.text('Check!'), findsNothing);
    expect(find.text('White to move'), findsOneWidget);
  });

  testWidgets('Checkmate announces the winner and keeps the result on screen', (
    tester,
  ) async {
    await _openBoard(tester);
    await _playFoolsMate(tester);

    expect(find.text('Checkmate!'), findsOneWidget);
    expect(find.text('Black wins.'), findsOneWidget);
    expect(find.text('Check!'), findsNothing);
    await tester.tap(find.text('View board'));
    await tester.pumpAndSettle();
    expect(find.text('Black wins by checkmate'), findsOneWidget);
    expect(find.text('4 moves'), findsOneWidget);

    await _play(tester, 'e1', 'f2');
    expect(find.text('4 moves'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Black to move'), findsOneWidget);
    await _play(tester, 'd8', 'h4');
    expect(find.text('Checkmate!'), findsOneWidget);

    final dialog = find.byType(AlertDialog);
    await tester.tap(
      find.descendant(of: dialog, matching: find.text('New game')),
    );
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(find.text('0 moves'), findsOneWidget);
    expect(find.text('White to move'), findsOneWidget);
  });
}

Future<void> _openBoard(WidgetTester tester, {bool vsComputer = false}) async {
  await tester.binding.setSurfaceSize(const Size(400, 760));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    RepaintBoundary(
      key: _gameImageKey,
      child: MaterialApp(
        home: GamePage(vsComputer: vsComputer, difficulty: 'Medium'),
      ),
    ),
  );
}

Future<void> _play(WidgetTester tester, String from, String to) async {
  await tester.tap(find.byKey(ValueKey(from)));
  await tester.pump();
  await tester.tap(find.byKey(ValueKey(to)));
  await tester.pumpAndSettle();
}

Future<void> _playFoolsMate(WidgetTester tester) async {
  await _play(tester, 'f2', 'f3');
  await _play(tester, 'e7', 'e5');
  await _play(tester, 'g2', 'g4');
  await _play(tester, 'd8', 'h4');
}

import 'package:chess/chess.dart' as chess;
import 'package:chess2player/chess_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final difficulty in ['Easy', 'Medium', 'Hard']) {
    test('$difficulty takes a mate in one', () {
      final game = chess.Chess();
      for (final move in ['f3', 'e5', 'g4']) {
        expect(game.move(move), isTrue);
      }

      final choice = findComputerMove((fen: game.fen, difficulty: difficulty));
      expect(choice, isNotNull);
      expect(game.move(choice), isTrue);
      expect(game.in_checkmate, isTrue);
    });
  }

  test('Medium avoids losing its queen to a defended pawn', () {
    final game = chess.Chess.fromFEN('3q2k1/8/8/8/3P4/8/8/3R2K1 b - - 0 1');
    final choice = findComputerMove((fen: game.fen, difficulty: 'Medium'));

    expect(choice, isNotNull);
    expect(choice!.toAlgebraic, isNot('d4'));
    expect(game.move(choice), isTrue);
  });

  test('Easy prevents an immediate mate when a defense exists', () {
    final game = chess.Chess();
    for (final move in ['e4', 'e5', 'Qh5', 'Nc6', 'Bc4']) {
      expect(game.move(move), isTrue);
    }

    final choice = findComputerMove((fen: game.fen, difficulty: 'Easy'));
    expect(choice, isNotNull);
    expect(game.move(choice), isTrue);
    for (final reply in game.generate_moves()) {
      game.make_move(reply);
      expect(
        game.in_checkmate,
        isFalse,
        reason: 'Mate on ${reply.toAlgebraic}',
      );
      game.undo_move();
    }
  });
}

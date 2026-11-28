import 'dart:math';

import 'package:chess/chess.dart' as chess;

const _mateScore = 100000;
const _infinity = _mateScore + 1;

chess.Move? findComputerMove(({String fen, String difficulty}) request) {
  final game = chess.Chess.fromFEN(request.fen);
  final moves = _orderedMoves(game.generate_moves());
  if (moves.length < 2) return moves.firstOrNull;

  final maxDepth = switch (request.difficulty) {
    'Easy' => 2,
    'Medium' => 3,
    _ => 4,
  };
  final search = _Search(game);
  var bestMove = moves.first;
  try {
    for (var depth = 1; depth <= maxDepth; depth++) {
      var bestScore = -_infinity;
      var roundBest = moves.first;
      for (final move in moves) {
        game.make_move(move);
        final score = -search.score(depth - 1, 1, -_infinity, -bestScore);
        game.undo_move();
        if (score > bestScore) {
          bestScore = score;
          roundBest = move;
        }
      }
      bestMove = roundBest;
      if (bestScore == _mateScore - 1) break;
      // Search the previous iteration's best move first to improve pruning.
      moves.remove(bestMove);
      moves.insert(0, bestMove);
      search.allowTimeout = depth >= 2;
    }
  } on _SearchTimeout {
    // Keep the result of the last completed depth.
  }
  return bestMove;
}

class _SearchTimeout implements Exception {
  const _SearchTimeout();
}

class _Search {
  _Search(this.game);

  final chess.Chess game;
  final _clock = Stopwatch()..start();
  int _nodes = 0;
  bool allowTimeout = false;

  int score(int depth, int ply, int alpha, int beta, {int extensions = 2}) {
    if (allowTimeout &&
        (++_nodes & 127) == 0 &&
        _clock.elapsedMilliseconds >= 500) {
      throw const _SearchTimeout();
    }

    var moves = game.generate_moves();
    final inCheck = game.in_check;
    if (moves.isEmpty) return inCheck ? ply - _mateScore : 0;
    if (game.half_moves >= 100 || game.insufficient_material) return 0;

    var best = -_infinity;
    if (depth == 0) {
      if (extensions == 0) return _evaluate(game);
      if (!inCheck) {
        // Resolve exchanges before trusting the material evaluation.
        best = _evaluate(game);
        if (best >= beta) return best;
        alpha = max(alpha, best);
        moves = moves
            .where((move) => move.captured != null || move.promotion != null)
            .toList();
      }
    }

    for (final move in _orderedMoves(moves)) {
      game.make_move(move);
      final reply = -score(
        max(0, depth - 1),
        ply + 1,
        -beta,
        -alpha,
        extensions: depth == 0 ? extensions - 1 : extensions,
      );
      game.undo_move();
      best = max(best, reply);
      if (best >= beta) break;
      alpha = max(alpha, best);
    }
    return best;
  }
}

int _value(chess.PieceType? piece) => switch (piece) {
  chess.PieceType.PAWN => 100,
  chess.PieceType.KNIGHT => 320,
  chess.PieceType.BISHOP => 330,
  chess.PieceType.ROOK => 500,
  chess.PieceType.QUEEN => 900,
  _ => 0,
};

List<chess.Move> _orderedMoves(List<chess.Move> moves) {
  int priority(chess.Move move) =>
      _value(move.promotion) +
      (move.captured == null
          ? 0
          : 10 * _value(move.captured) - _value(move.piece));

  return moves..sort((a, b) => priority(b).compareTo(priority(a)));
}

int _evaluate(chess.Chess game) {
  var score = 0;
  for (var row = 0; row < 8; row++) {
    for (var file = 0; file < 8; file++) {
      // chess.dart stores the board in 0x88 format: each rank spans 16 slots.
      final piece = game.board[row * 16 + file];
      if (piece == null) continue;
      final rank = piece.color == chess.Color.WHITE ? 7 - row : row;
      final fileCenter = min<int>(file, 7 - file);
      final center = fileCenter + min<int>(row, 7 - row);
      final int position = switch (piece.type) {
        chess.PieceType.PAWN => 6 * rank + 4 * fileCenter,
        chess.PieceType.KNIGHT => 9 * center,
        chess.PieceType.BISHOP => 5 * center,
        chess.PieceType.KING => rank == 0 && (file == 2 || file == 6) ? 25 : 0,
        _ => 0,
      };
      final value = _value(piece.type) + position;
      score += piece.color == game.turn ? value : -value;
    }
  }
  return score;
}

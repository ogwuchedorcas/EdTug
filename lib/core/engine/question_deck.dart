import 'dart:math';

import '../models/question.dart';

/// Hands out questions one at a time, in a random order.
/// When every question has been used, it reshuffles and starts over.
class QuestionDeck {
  final List<Question> _pool;
  final Random _random;
  List<Question> _order = [];
  int _next = 0;

  QuestionDeck(List<Question> pool, {Random? random})
      : assert(pool.isNotEmpty, 'A deck needs at least one question'),
        _pool = pool,
        _random = random ?? Random() {
    _reshuffle();
  }

  Question next() {
    if (_next >= _order.length) _reshuffle();
    return _order[_next++];
  }

  void _reshuffle() {
    _order = List.of(_pool)..shuffle(_random);
    _next = 0;
  }
}
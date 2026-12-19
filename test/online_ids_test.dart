import 'package:edtug/core/online/online_ids.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('room codes match the database rule', () {
    final rule = RegExp(r'^[2-9A-HJKMNP-Z]{6}$');
    for (var i = 0; i < 500; i++) {
      expect(rule.hasMatch(newRoomCode()), isTrue);
    }
  });
  test('round ids match the database rule', () {
    final rule = RegExp(r'^[a-zA-Z0-9]{4,12}$');
    for (var i = 0; i < 500; i++) {
      expect(rule.hasMatch(newRoundId()), isTrue);
    }
  });
  test('two room codes are almost never the same', () {
    expect(newRoomCode() == newRoomCode(), isFalse);
  });
}
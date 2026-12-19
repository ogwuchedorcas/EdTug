import 'dart:math';

// 31 characters: 2-9 and A-Z without I, L, O (matches the room-code rule).
const _codeChars = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const _idChars =
    'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

String _pick(String chars, int length, Random random) =>
    List.generate(length, (_) => chars[random.nextInt(chars.length)]).join();

/// Room code, e.g. K7P2QX.
String newRoomCode([Random? random]) => _pick(_codeChars, 6, random ?? Random.secure());

/// Round id (4 to 12 letters/digits are allowed; we use 8).
String newRoundId([Random? random]) => _pick(_idChars, 8, random ?? Random.secure());
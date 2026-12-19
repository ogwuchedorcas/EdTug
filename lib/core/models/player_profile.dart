enum AgeBracket {
  kids('7-11'),
  teens('12-16'),
  adults('17+');

  const AgeBracket(this.label);
  final String label;

  static AgeBracket fromLabel(String s) =>
      AgeBracket.values.firstWhere((b) => b.label == s);
}

class PlayerProfile {
  const PlayerProfile({
    required this.nickname,
    required this.avatarId,
    required this.ageBracket,
  });

  final String nickname;
  final String avatarId;
  final AgeBracket ageBracket;

  Map<String, Object> toMap() => {
    'nickname': nickname,
    'avatarId': avatarId,
    'ageBracket': ageBracket.label,
  };

  static PlayerProfile? fromMap(Map<String, Object?> m) {
    final nickname = m['nickname'];
    final avatarId = m['avatarId'];
    final age = m['ageBracket'];
    if (nickname is! String || avatarId is! String || age is! String) {
      return null;
    }
    try {
      return PlayerProfile(
        nickname: nickname,
        avatarId: avatarId,
        ageBracket: AgeBracket.fromLabel(age),
      );
    } on StateError {
      return null; // unknown age label
    }
  }
}

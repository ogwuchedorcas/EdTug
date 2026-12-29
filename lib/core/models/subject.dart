class Subject {
  final String id; // e.g. "math"
  final String name; // e.g. "Math"
  final int order; // sort position on the screen
  final String iconKey; // which icon/image the UI shows for it
  final String colorHex; // background color for the icon

  const Subject({
    required this.id,
    required this.name,
    required this.order,
    required this.iconKey,
    required this.colorHex,
  });

  /// For notes that fit none of the listed subjects. It is not in the content
  /// index, because it has no topics of its own.
  static const other = Subject(
    id: 'other',
    name: 'Other',
    order: 999,
    iconKey: 'language_arts', // shares its open book
    colorHex: '#284265',
  );

  /// The subject of a player's notes: one of [listed], [other], or a plain
  /// stand-in for an id we don't know (or while the list isn't loaded).
  static Subject forNotes(String id, List<Subject>? listed) {
    for (final s in [...?listed, other]) {
      if (s.id == id) return s;
    }
    return Subject(
      id: id,
      name: id,
      order: 0,
      iconKey: id,
      colorHex: other.colorHex,
    );
  }

  factory Subject.fromJson(Map<String, dynamic> json) {
    return Subject(
      id: json['id'] as String,
      name: json['name'] as String,
      order: json['order'] as int,
      iconKey: json['iconKey'] as String,
      colorHex: json['color'] as String? ?? '#284265',
    );
  }
}

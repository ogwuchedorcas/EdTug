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

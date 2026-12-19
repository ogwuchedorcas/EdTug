class Topic {
  final String id; // e.g. "math_fractions"
  final String subjectId; // which subject it belongs to
  final String name; // e.g. "Fractions"
  final int order;
  final int questionCount;
  final int contentVersion; // goes up whenever the topic's questions change

  const Topic({
    required this.id,
    required this.subjectId,
    required this.name,
    required this.order,
    required this.questionCount,
    required this.contentVersion,
  });

  factory Topic.fromJson(Map<String, dynamic> json) {
    return Topic(
      id: json['id'] as String,
      subjectId: json['subject'] as String,
      name: json['name'] as String,
      order: json['order'] as int,
      questionCount: json['questionCount'] as int,
      contentVersion: json['contentVersion'] as int,
    );
  }
}
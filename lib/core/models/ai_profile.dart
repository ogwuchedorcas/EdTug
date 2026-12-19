/// One style of play: how accurate, and how long it takes to answer.
class AiMood {
  final double accuracy; // 0.0 to 1.0
  final Duration minDelay;
  final Duration maxDelay;

  const AiMood({
    required this.accuracy,
    required this.minDelay,
    required this.maxDelay,
  });
}

/// An opponent personality. One mood = steady. Several moods = it switches
/// between them, staying in each for [minStreak] to [maxStreak] answers.
class AiProfile {
  final String name;
  final List<AiMood> moods;
  final String description;
  final int minStreak;
  final int maxStreak;

  const AiProfile({
    required this.name,
    required this.moods,
    required this.description,
    this.minStreak = 0,
    this.maxStreak = 0,
  });

  static const speedster = AiProfile(
    name: 'Speedster',
    description: 'Very fast, makes mistakes',
    moods: [
      AiMood(
        accuracy: 0.50,
        minDelay: Duration(milliseconds: 1500),
        maxDelay: Duration(milliseconds: 2500),
      ),
    ],
  );

  static const professor = AiProfile(
    name: 'Professor',
    description: 'Calm and very accurate',
    moods: [
      AiMood(
        accuracy: 0.92,
        minDelay: Duration(milliseconds: 3000),
        maxDelay: Duration(milliseconds: 4000),
      ),
    ],
  );

  static const challenger = AiProfile(
    name: 'Challenger',
    description: 'Fast and sharp, but streaky',
    moods: [
      // hot
      AiMood(
        accuracy: 0.90,
        minDelay: Duration(milliseconds: 1500),
        maxDelay: Duration(milliseconds: 2500),
      ),
      // cold
      AiMood(
        accuracy: 0.60,
        minDelay: Duration(milliseconds: 2500),
        maxDelay: Duration(milliseconds: 3500),
      ),
    ],
    minStreak: 3,
    maxStreak: 6,
  );
}

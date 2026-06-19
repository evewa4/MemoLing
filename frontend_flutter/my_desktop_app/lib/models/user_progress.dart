enum MasteryLevel { newWord, learning, familiar, mastered }

extension MasteryLevelExtension on MasteryLevel {
  String get label {
    switch (this) {
      case MasteryLevel.newWord: return '陌生';
      case MasteryLevel.learning: return '学习中';
      case MasteryLevel.familiar: return '熟悉';
      case MasteryLevel.mastered: return '已掌握';
    }
  }

  int get index {
    switch (this) {
      case MasteryLevel.newWord: return 0;
      case MasteryLevel.learning: return 1;
      case MasteryLevel.familiar: return 2;
      case MasteryLevel.mastered: return 3;
    }
  }

  static MasteryLevel fromIndex(int i) => MasteryLevel.values[i];
}

class UserProgress {
  final String word;
  final MasteryLevel mastery;
  final bool isFavorite;
  final DateTime lastReviewed;
  final int reviewCount;
  final String userNote;

  UserProgress({
    required this.word,
    this.mastery = MasteryLevel.newWord,
    this.isFavorite = false,
    DateTime? lastReviewed,
    this.reviewCount = 0,
    this.userNote = '',
  }) : lastReviewed = lastReviewed ?? DateTime(2020);

  UserProgress copyWith({
    String? word,
    MasteryLevel? mastery,
    bool? isFavorite,
    DateTime? lastReviewed,
    int? reviewCount,
    String? userNote,
  }) {
    return UserProgress(
      word: word ?? this.word,
      mastery: mastery ?? this.mastery,
      isFavorite: isFavorite ?? this.isFavorite,
      lastReviewed: lastReviewed ?? this.lastReviewed,
      reviewCount: reviewCount ?? this.reviewCount,
      userNote: userNote ?? this.userNote,
    );
  }

  Map<String, dynamic> toJson() => {
    'mastery': mastery.index,
    'is_favorite': isFavorite,
    'last_reviewed': lastReviewed.toIso8601String(),
    'review_count': reviewCount,
    'user_note': userNote,
  };

  factory UserProgress.fromJson(String word, Map<String, dynamic> json) {
    return UserProgress(
      word: word,
      mastery: MasteryLevelExtension.fromIndex(json['mastery'] as int? ?? 0),
      isFavorite: json['is_favorite'] as bool? ?? false,
      lastReviewed: json['last_reviewed'] != null
          ? DateTime.tryParse(json['last_reviewed'] as String) ?? DateTime(2020)
          : DateTime(2020),
      reviewCount: json['review_count'] as int? ?? 0,
      userNote: json['user_note'] as String? ?? '',
    );
  }
}

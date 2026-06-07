class GlossSense {
  final String context;
  final String partOfSpeech;
  final String meaning;
  final String phraseUsage;
  final String example;

  GlossSense({
    required this.context,
    required this.partOfSpeech,
    required this.meaning,
    required this.phraseUsage,
    required this.example,
  });

  factory GlossSense.fromJson(Map<String, dynamic> jsonMap) {
    return GlossSense(
      context: (jsonMap['context'] as String?) ?? '',
      partOfSpeech: (jsonMap['part_of_speech'] as String?) ?? 'unknown',
      meaning: (jsonMap['meaning'] as String?) ?? '',
      phraseUsage: (jsonMap['phrase_usage'] as String?) ?? '',
      example: (jsonMap['example'] as String?) ?? '',
    );
  }
}

class Gloss {
  final String word;
  final String partOfSpeech;
  final String meaning;
  final String phraseUsage;
  final String example;
  final List<GlossSense> senses;

  Gloss({
    required this.word,
    required this.partOfSpeech,
    required this.meaning,
    required this.phraseUsage,
    required this.example,
    this.senses = const [],
  });

  factory Gloss.fromJson(Map<String, dynamic> jsonMap) {
    final sensesList = (jsonMap['senses'] as List?)
        ?.map((e) => GlossSense.fromJson(e as Map<String, dynamic>))
        .toList() ?? <GlossSense>[];
    return Gloss(
      word: jsonMap['word'] as String,
      partOfSpeech: (jsonMap['part_of_speech'] as String?) ?? 'unknown',
      meaning: (jsonMap['meaning'] as String?) ?? '未知',
      phraseUsage: (jsonMap['phrase_usage'] as String?) ?? '',
      example: (jsonMap['example'] as String?) ?? '',
      senses: sensesList,
    );
  }

  bool get isUnknown => partOfSpeech == 'unknown' && meaning == '未知词汇';
  bool get isPolysemous => senses.length > 1;
}

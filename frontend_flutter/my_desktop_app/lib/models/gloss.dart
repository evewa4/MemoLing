class GlossSense {
  final String context;
  final String partOfSpeech;
  final String meaning;
  final String phraseUsage;
  final String example;
  final String exampleTranslation;

  GlossSense({
    required this.context,
    required this.partOfSpeech,
    required this.meaning,
    required this.phraseUsage,
    required this.example,
    this.exampleTranslation = '',
  });

  factory GlossSense.fromJson(Map<String, dynamic> jsonMap) {
    return GlossSense(
      context: (jsonMap['context'] as String?) ?? '',
      partOfSpeech: (jsonMap['part_of_speech'] as String?) ?? 'unknown',
      meaning: (jsonMap['meaning'] as String?) ?? '',
      phraseUsage: (jsonMap['phrase_usage'] as String?) ?? '',
      example: (jsonMap['example'] as String?) ?? '',
      exampleTranslation: (jsonMap['example_translation'] as String?) ?? '',
    );
  }
}

class Gloss {
  final String word;
  final String partOfSpeech;
  final String meaning;
  final String phraseUsage;
  final String example;
  final String exampleTranslation;
  final String baseForm;
  final List<String> inflectionTags;
  final List<GlossSense> senses;
  final List<String> related;
  final String category;
  final List<String> synonyms;
  final List<String> antonyms;
  final String register;
  final String frequency;
  final String notes;
  final String level;

  Gloss({
    required this.word,
    required this.partOfSpeech,
    required this.meaning,
    required this.phraseUsage,
    required this.example,
    this.exampleTranslation = '',
    this.baseForm = '',
    this.inflectionTags = const [],
    this.senses = const [],
    this.related = const [],
    this.category = '',
    this.synonyms = const [],
    this.antonyms = const [],
    this.register = '',
    this.frequency = '',
    this.notes = '',
    this.level = '',
  });

  factory Gloss.fromJson(Map<String, dynamic> jsonMap) {
    final sensesList = (jsonMap['senses'] as List?)
        ?.map((e) => GlossSense.fromJson(e as Map<String, dynamic>))
        .toList() ?? <GlossSense>[];
    final relatedList = (jsonMap['related'] as List?)
        ?.map((e) => e as String)
        .toList() ?? <String>[];
    final synonymsList = (jsonMap['synonyms'] as List?)
        ?.map((e) => e as String)
        .toList() ?? <String>[];
    final antonymsList = (jsonMap['antonyms'] as List?)
        ?.map((e) => e as String)
        .toList() ?? <String>[];
    return Gloss(
      word: jsonMap['word'] as String,
      partOfSpeech: (jsonMap['part_of_speech'] as String?) ?? 'unknown',
      meaning: (jsonMap['meaning'] as String?) ?? '未知',
      phraseUsage: (jsonMap['phrase_usage'] as String?) ?? '',
      example: (jsonMap['example'] as String?) ?? '',
      exampleTranslation: (jsonMap['example_translation'] as String?) ?? '',
      baseForm: (jsonMap['base_form'] as String?) ?? '',
      inflectionTags: List<String>.from(jsonMap['inflection_tags'] ?? []),
      senses: sensesList,
      related: relatedList,
      category: (jsonMap['category'] as String?) ?? '',
      synonyms: synonymsList,
      antonyms: antonymsList,
      register: (jsonMap['register'] as String?) ?? '',
      frequency: (jsonMap['frequency'] as String?) ?? '',
      notes: (jsonMap['notes'] as String?) ?? '',
      level: (jsonMap['level'] as String?) ?? '',
    );
  }

  bool get isUnknown => partOfSpeech == 'unknown' && meaning == '未知词汇';
  bool get isPolysemous => senses.length > 1;
  bool get hasRelated => related.isNotEmpty;
  bool get isPhrasalVerb => category == 'phrasal_verb';
  bool get isIdiom => category == 'idiom';
  bool get isCollocation => category == 'collocation';
  bool get hasSynonyms => synonyms.isNotEmpty;
  bool get hasAntonyms => antonyms.isNotEmpty;
  bool get hasNotes => notes.isNotEmpty;
  bool get hasExampleTranslation => exampleTranslation.isNotEmpty;
  bool get hasBaseForm => baseForm.isNotEmpty && baseForm != word;
  bool get hasInflectionTags => inflectionTags.isNotEmpty;

  String get inflectionLabel {
    if (inflectionTags.isEmpty) return '';
    return inflectionTags.map((t) {
      switch (t) {
        case '3sg': return '第三人称单数';
        case 'plural': return '复数';
        case 'past': return '过去式';
        case 'past_ptc': return '过去分词';
        case 'ing': return '进行时';
        case '1sg': return '第一人称';
        case '3sg/plural': return '屈折形式';
        default: return t;
      }
    }).join(', ');
  }

  String get categoryLabel {
    switch (category) {
      case 'phrasal_verb': return '动词短语';
      case 'idiom': return '习语';
      case 'collocation': return '搭配';
      case 'saying': return '谚语';
      case 'slang': return '俚语';
      default: return '';
    }
  }

  String get registerLabel {
    switch (register) {
      case 'formal': return '正式';
      case 'informal': return '非正式';
      case 'neutral': return '通用';
      case 'slang': return '俚语';
      default: return '';
    }
  }

  String get frequencyLabel {
    switch (frequency) {
      case 'high': return '高频';
      case 'medium': return '中频';
      case 'low': return '低频';
      default: return '';
    }
  }
}

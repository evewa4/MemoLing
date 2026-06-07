class Token {
  final String text;
  final String role;
  final int start;
  final int end;

  Token({
    required this.text,
    required this.role,
    required this.start,
    required this.end,
  });

  factory Token.fromJson(Map<String, dynamic> jsonMap) {
    return Token(
      text: jsonMap['text'] as String,
      role: jsonMap['role'] as String,
      start: jsonMap['start'] as int,
      end: jsonMap['end'] as int,
    );
  }
}

class Relation {
  final int from;
  final int to;
  final String type;

  Relation({
    required this.from,
    required this.to,
    required this.type,
  });

  factory Relation.fromJson(Map<String, dynamic> jsonMap) {
    return Relation(
      from: jsonMap['from'] as int,
      to: jsonMap['to'] as int,
      type: jsonMap['type'] as String,
    );
  }
}

class SyntaxParse {
  final List<Token> tokens;
  final List<Relation> relations;

  SyntaxParse({
    required this.tokens,
    required this.relations,
  });

  factory SyntaxParse.fromJson(Map<String, dynamic> jsonMap) {
    final tokensList = jsonMap['tokens'] as List<dynamic>;
    final relationsList = jsonMap['relations'] as List<dynamic>;
    return SyntaxParse(
      tokens: tokensList
          .map((e) => Token.fromJson(e as Map<String, dynamic>))
          .toList(),
      relations: relationsList
          .map((e) => Relation.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

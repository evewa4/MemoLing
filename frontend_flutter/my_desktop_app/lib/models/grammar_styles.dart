import 'package:flutter/material.dart';

class GrammarStyles {
  static const Map<String, Color> componentColors = {
    'subject': Color(0xFF4CAF50),
    'predicate': Color(0xFFF44336),
    'object': Color(0xFFFFC107),
    'modifier': Color(0xFF2196F3),
    'clause_marker': Color(0xFF9C27B0),
    'unknown': Color(0xFF9E9E9E),
  };

  static Color getBackground(String role) {
    final color = componentColors[role] ?? const Color(0xFF9E9E9E);
    return color.withValues(alpha: 0.12);
  }

  static Color getUnderline(String role) {
    return componentColors[role] ?? const Color(0xFF9E9E9E);
  }

  static const double borderRadius = 4.0;
  static const EdgeInsets padding = EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0);

  static String getLabel(String role) {
    switch (role) {
      case 'subject':
        return '主语';
      case 'predicate':
        return '谓语';
      case 'object':
        return '宾语/表语';
      case 'modifier':
        return '修饰语';
      case 'clause_marker':
        return '从句标记';
      default:
        return '其他';
    }
  }

  static String getDescription(String role) {
    switch (role) {
      case 'subject':
        return '句子中执行动作的人或事物';
      case 'predicate':
        return '表示主语的动作或状态';
      case 'object':
        return '动作的承受者或补充说明';
      case 'modifier':
        return '修饰或限定其他成分（定语/状语）';
      case 'clause_marker':
        return '连接从句的词语（连词/关系词）';
      default:
        return '未识别的语法成分';
    }
  }

  static IconData getIcon(String role) {
    switch (role) {
      case 'subject':
        return Icons.person;
      case 'predicate':
        return Icons.flash_on;
      case 'object':
        return Icons.label;
      case 'modifier':
        return Icons.brush;
      case 'clause_marker':
        return Icons.link;
      default:
        return Icons.help_outline;
    }
  }
}

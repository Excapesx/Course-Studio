import 'dart:convert';

import '../models/presentation.dart';
import 'ai_client.dart';

/// 模型返回的统一答案结构
class AiAnswer {
  final List<String> choices;
  final List<String> blanks;
  final String text;

  const AiAnswer({
    this.choices = const [],
    this.blanks = const [],
    this.text = '',
  });
}

/// 调用大模型自动作答
class AnswerSolver {
  static const _systemPrompt = '''
你是一个严谨的答题助手，请根据题目和选项给出最准确的答案。
如果用户提供了图片，请结合图片内容作答（文字提取可能缺失，尤其是图片选项）。
你只能输出一个 JSON 对象，不能输出任何解释文字或 Markdown 代码块。
JSON 结构固定为：{"choices":[],"blanks":[],"text":""}
- 选择题：choices 填选项前面的字母/标号（多选题填全部正确选项，按字母顺序）
- 填空题：blanks 按空的顺序依次填每个空的答案，只填答案本身，不要加标点或解释
- 简答题/主观题：text 填完整答案
不使用的字段保持空数组或空字符串。
''';

  /// 解析学习通随堂练习的一道题
  static Future<AiAnswer> solveQuizQuestion(Map<String, dynamic> quiz) {
    final type = quiz['type'] as int? ?? 0;
    final stem = plainText(quiz['content']?.toString() ?? '');
    final rawOptions = quiz['answer'];
    final optionList = rawOptions is List ? rawOptions : const [];

    switch (type) {
      case 0:
      case 1:
      case 3:
      case 16:
        final isMultiple = type == 1;
        final isJudge = type == 3 || type == 16;
        final options = <String, String>{};
        for (final option in optionList) {
          final name = option['name']?.toString() ?? '';
          final key = _quizOptionLabel(type, name);
          options[key] = plainText(option['content']?.toString() ?? '');
        }
        return _ask(
          typeLabel: isMultiple ? '多选题' : (isJudge ? '判断题' : '单选题'),
          stem: stem,
          options: options,
          requirement: isMultiple
              ? '请选出全部正确选项，填写选项标号到 choices，按字母顺序。'
              : '请选出唯一正确的选项，填写选项标号到 choices。',
        );

      case 2:
        final blankAnswers = quiz['personAnswer']?['blankAnswer'];
        final blankCount = blankAnswers is List && blankAnswers.isNotEmpty
            ? blankAnswers.length
            : null;
        return _ask(
          typeLabel: '填空题',
          stem: stem,
          blankCount: blankCount,
          requirement: '请按顺序在 blanks 中给出每个空的答案。',
        );

      case 4:
        return _ask(
          typeLabel: '简答题',
          stem: stem,
          requirement: '请在 text 中给出简洁、完整的答案。',
        );

      default:
        return _ask(
          typeLabel: '问答题',
          stem: stem,
          requirement: '请在 text 中给出简洁、完整的答案。',
        );
    }
  }

  /// 解析雨课堂课堂答题的一道题
  static Future<AiAnswer> solveProblem(Problem problem, {String? imageUrl}) {
    final stem = plainText(problem.body);
    final options = problem.options;
    final optionMap = <String, String>{};
    if (options != null) {
      for (final option in options) {
        optionMap[option.key] = plainText(option.value);
      }
    }

    switch (problem.problemType) {
      case 1: // 单选题
        return _ask(
          typeLabel: '单选题',
          stem: stem,
          options: optionMap,
          imageUrl: imageUrl,
          requirement: '请选出唯一正确的选项，填写选项字母到 choices。',
        );
      case 2: // 多选题
        return _ask(
          typeLabel: '多选题',
          stem: stem,
          options: optionMap,
          imageUrl: imageUrl,
          requirement: '请选出全部正确选项，填写选项字母到 choices，按字母顺序。',
        );
      case 3: // 投票题
        return _ask(
          typeLabel: '投票题',
          stem: stem,
          options: optionMap,
          imageUrl: imageUrl,
          requirement: '请选择最合适的一项，填写选项字母到 choices。',
        );
      case 4: // 填空题
        final blankCount = problem.blanks.isNotEmpty ? problem.blanks.length : 1;
        return _ask(
          typeLabel: '填空题',
          stem: stem,
          blankCount: blankCount,
          imageUrl: imageUrl,
          requirement: '本题共有 $blankCount 个空，请按顺序在 blanks 中给出每个空的答案。',
        );
      case 5: // 主观题
        return _ask(
          typeLabel: '主观题',
          stem: stem,
          imageUrl: imageUrl,
          requirement: '请在 text 中给出简洁、完整的答案。',
        );
      default:
        throw AiException('该题型暂不支持 AI 答题');
    }
  }

  static Future<AiAnswer> _ask({
    required String typeLabel,
    required String stem,
    Map<String, String>? options,
    int? blankCount,
    String? imageUrl,
    required String requirement,
  }) async {
    final buffer = StringBuffer()
      ..writeln('题型：$typeLabel')
      ..writeln('题目：$stem');
    if (options != null && options.isNotEmpty) {
      buffer.writeln('选项：');
      options.forEach((key, value) {
        buffer.writeln(value.isEmpty ? key : '$key. $value');
      });
    }
    if (blankCount != null && blankCount > 0) {
      buffer.writeln('本题共有 $blankCount 个空。');
    }
    buffer.writeln(requirement);

    final prompt = buffer.toString();
    final dynamic userContent = (imageUrl != null && imageUrl.isNotEmpty)
        ? [
            {'type': 'text', 'text': prompt},
            {
              'type': 'image_url',
              'image_url': {'url': imageUrl},
            },
          ]
        : prompt;

    final content = await AiClient.chat([
      {'role': 'system', 'content': _systemPrompt},
      {'role': 'user', 'content': userContent},
    ]);
    return parse(content);
  }

  /// 解析模型输出（容忍 Markdown 代码块和前后多余文字）
  static AiAnswer parse(String content) {
    var text = content.trim();
    final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false)
        .firstMatch(text);
    if (fence != null) text = fence.group(1)!.trim();

    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start == -1 || end <= start) {
      throw AiException('无法解析模型返回');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(text.substring(start, end + 1));
    } catch (_) {
      throw AiException('无法解析模型返回');
    }
    if (decoded is! Map) {
      throw AiException('无法解析模型返回');
    }

    return AiAnswer(
      choices: _toStringList(decoded['choices'] ?? decoded['answers']),
      blanks: _toStringList(decoded['blanks'] ?? decoded['fills']),
      text: (decoded['text'] ?? decoded['content'] ?? '').toString().trim(),
    );
  }

  static List<String> _toStringList(dynamic value) {
    if (value == null) return const [];
    if (value is List) {
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final text = value.toString().trim();
    return text.isEmpty ? const [] : [text];
  }

  /// 将模型返回的选择题答案匹配到学习通选项的 name
  static List<String> matchQuizOptions(
    AiAnswer answer,
    List<dynamic> options, {
    int quizType = 0,
  }) {
    final result = <String>[];
    for (final raw in answer.choices) {
      final candidate = _normalizeChoice(raw);
      if (candidate.isEmpty) continue;
      for (final option in options) {
        final name = option['name']?.toString() ?? '';
        if (name.isEmpty) continue;
        final label = _quizOptionLabel(quizType, name);
        final content = plainText(option['content']?.toString() ?? '');
        if (_choiceEquals(candidate, name) ||
            _choiceEquals(candidate, label) ||
            _choiceEquals(candidate, content)) {
          if (!result.contains(name)) result.add(name);
          break;
        }
      }
    }
    return result;
  }

  /// 将模型返回的选择题答案匹配到雨课堂选项的 key
  static List<String> matchProblemOptions(
    AiAnswer answer,
    List<ProblemOption>? options,
  ) {
    if (options == null) return const [];
    final result = <String>[];
    for (final raw in answer.choices) {
      final candidate = _normalizeChoice(raw);
      if (candidate.isEmpty) continue;
      for (final option in options) {
        if (_choiceEquals(candidate, option.key) ||
            _choiceEquals(candidate, plainText(option.value))) {
          if (!result.contains(option.key)) result.add(option.key);
          break;
        }
      }
    }
    return result;
  }

  /// 去掉 HTML 标签，提取可读文本
  static String plainText(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _quizOptionLabel(int quizType, String name) {
    if (quizType == 16) {
      if (name == '1') return '对';
      if (name == '0') return '错';
    }
    return name;
  }

  static String _normalizeChoice(String value) {
    var text = value.trim();
    text = text.replaceAll(RegExp(r'[.、。:：,，)）\s]+$'), '');
    return text;
  }

  static bool _choiceEquals(String a, String b) {
    if (a.isEmpty || b.isEmpty) return false;
    return a.toUpperCase() == b.toUpperCase();
  }
}

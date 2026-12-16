import 'package:shared_preferences/shared_preferences.dart';

class ChemistryQuizService {
  ChemistryQuizService._();

  static const dimensions = [
    'Intellectual',
    'Emotional',
    'Lifestyle',
    'Aesthetics',
    'Intimacy',
  ];

  static const _answerKeyPrefix = 'vyom_chemistry_quiz_v1_';

  static String _keyFor(String? userId) =>
      '$_answerKeyPrefix${userId?.isNotEmpty == true ? userId : 'guest'}';

  static Future<List<int?>> loadAnswers(String? userId) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getStringList(_keyFor(userId)) ?? const [];
    return List<int?>.generate(dimensions.length, (index) {
      if (index >= saved.length) return null;
      final answer = int.tryParse(saved[index]);
      return answer != null && answer >= 1 && answer <= 5 ? answer : null;
    });
  }

  static Future<void> saveAnswers(String? userId, List<int?> answers) async {
    if (answers.length != dimensions.length ||
        answers.any((answer) => answer != null && (answer < 1 || answer > 5))) {
      throw ArgumentError.value(
        answers,
        'answers',
        'Invalid chemistry answers',
      );
    }

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setStringList(
      _keyFor(userId),
      answers.map((answer) => answer?.toString() ?? '').toList(),
    );
    if (!saved) {
      throw StateError('Chemistry answers could not be saved.');
    }
  }

  static bool isComplete(List<int?> answers) =>
      answers.length == dimensions.length &&
      answers.every((answer) => answer != null);
}

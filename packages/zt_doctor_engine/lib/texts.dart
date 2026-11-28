import 'finding.dart';
import 'texts_en.dart';
import 'texts_he.dart';

/// The three texts of a rule. `{name}` is replaced by the finding's value
/// of that name.
class RuleText {
  const RuleText(this.title, this.meaning, [this.next = '']);

  /// One line: what was found.
  final String title;

  /// What it likely means for the person with the problem.
  final String meaning;

  /// What to do next. Empty when there is nothing to do.
  final String next;
}

/// Every text of a finding and of a report, in one language.
///
/// These are plain Dart, not the app's `.arb` files, because the same
/// texts are used by the command-line tool, which has no Flutter in it.
/// The app's own screens (buttons, settings) use the `.arb` files like
/// every other Zero-Trust app.
class DoctorTexts {
  const DoctorTexts({
    required this.languageCode,
    required this.rightToLeft,
    required this.rules,
    required this.areas,
    required this.severities,
    required this.confidences,
    required this.words,
  });

  /// English for anything but Hebrew.
  factory DoctorTexts.of(String? languageCode) =>
      languageCode == 'he' || languageCode == 'iw'
      ? doctorTextsHe
      : doctorTextsEn;

  final String languageCode;
  final bool rightToLeft;
  final Map<Rule, RuleText> rules;
  final Map<CheckArea, String> areas;
  final Map<Severity, String> severities;
  final Map<Confidence, String> confidences;

  /// The report's own words, by key. See [doctorTextsEn] for the keys.
  final Map<String, String> words;

  String title(Finding f) => fill(rules[f.rule]!.title, f.values);
  String meaning(Finding f) => fill(rules[f.rule]!.meaning, f.values);
  String next(Finding f) => fill(rules[f.rule]!.next, f.values);

  String area(CheckArea a) => areas[a]!;
  String severity(Severity s) => severities[s]!;
  String confidence(Confidence c) => confidences[c]!;

  String word(String key, [Map<String, String> values = const {}]) =>
      fill(words[key] ?? key, values);
}

final RegExp _placeholder = RegExp(r'\{(\w+)\}');

/// Replaces each `{name}` in [template] by its value. A name without a
/// value stays visible as `?`, so a missing value is noticed and never
/// silently read as a sentence.
String fill(String template, Map<String, String> values) =>
    template.replaceAllMapped(_placeholder, (m) => values[m.group(1)!] ?? '?');

/// The `{names}` a text uses.
Set<String> placeholdersOf(String template) => {
  for (final m in _placeholder.allMatches(template)) m.group(1)!,
};

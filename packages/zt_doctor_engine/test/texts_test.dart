import 'package:test/test.dart';
import 'package:zt_doctor_engine/finding.dart';
import 'package:zt_doctor_engine/texts.dart';
import 'package:zt_doctor_engine/texts_en.dart';
import 'package:zt_doctor_engine/texts_he.dart';

void main() {
  for (final t in [doctorTextsEn, doctorTextsHe]) {
    group('texts (${t.languageCode})', () {
      test('every rule has a title and a meaning', () {
        for (final rule in Rule.values) {
          final text = t.rules[rule];
          expect(text, isNotNull, reason: rule.name);
          expect(text!.title.trim(), isNotEmpty, reason: rule.name);
          expect(text.meaning.trim(), isNotEmpty, reason: rule.name);
        }
      });

      test('what needs a look says what to do next', () {
        for (final rule in Rule.values) {
          if (rule.severity == Severity.problem ||
              rule.severity == Severity.warning) {
            expect(t.rules[rule]!.next.trim(), isNotEmpty, reason: rule.name);
          }
        }
      });

      test('every area, severity and confidence has a name', () {
        expect(t.areas.keys, containsAll(CheckArea.values));
        expect(t.severities.keys, containsAll(Severity.values));
        expect(t.confidences.keys, containsAll(Confidence.values));
      });
    });
  }

  test('Hebrew has the same words and the same {values} as English', () {
    expect(doctorTextsHe.words.keys.toSet(), doctorTextsEn.words.keys.toSet());
    for (final key in doctorTextsEn.words.keys) {
      expect(
        placeholdersOf(doctorTextsHe.words[key]!),
        placeholdersOf(doctorTextsEn.words[key]!),
        reason: key,
      );
    }
    for (final rule in Rule.values) {
      final en = doctorTextsEn.rules[rule]!;
      final he = doctorTextsHe.rules[rule]!;
      expect(
        placeholdersOf(he.title),
        placeholdersOf(en.title),
        reason: rule.name,
      );
      expect(
        placeholdersOf('${he.title} ${he.meaning} ${he.next}'),
        placeholdersOf('${en.title} ${en.meaning} ${en.next}'),
        reason: rule.name,
      );
    }
  });

  test('Hebrew texts are Hebrew', () {
    final hebrew = RegExp('[֐-׿]');
    for (final rule in Rule.values) {
      expect(
        doctorTextsHe.rules[rule]!.title,
        matches(hebrew),
        reason: rule.name,
      );
    }
    expect(doctorTextsHe.rightToLeft, isTrue);
    expect(doctorTextsEn.rightToLeft, isFalse);
  });

  test('a language Doctor does not have reads as English', () {
    expect(DoctorTexts.of('fr').languageCode, 'en');
    expect(DoctorTexts.of(null).languageCode, 'en');
    expect(DoctorTexts.of('he').languageCode, 'he');
    // Android's old code for Hebrew.
    expect(DoctorTexts.of('iw').languageCode, 'he');
  });

  test('a missing value shows as a question mark, never as braces', () {
    expect(
      fill('Printer {printer} is paused', const {}),
      'Printer ? is paused',
    );
    expect(
      fill('Printer {printer} is paused', const {'printer': 'Labels'}),
      'Printer Labels is paused',
    );
  });
}

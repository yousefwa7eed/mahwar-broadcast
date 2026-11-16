import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/utils/text_rules.dart';

void main() {
  group('countWords', () {
    test('empty and whitespace-only text count as zero', () {
      expect(countWords(''), 0);
      expect(countWords('   \n\t '), 0);
    });

    test('counts Arabic words', () {
      expect(countWords('الموتور بيسخن'), 2);
    });

    test('counts Latin words', () {
      expect(countWords('engine   overheating  '), 2);
    });

    test('punctuation-only tokens do not count', () {
      expect(countWords('!!! ...'), 0);
    });

    test('mixed words and punctuation count per word', () {
      expect(countWords('صوت، اهتزاز!'), 2);
    });

    test('single word never passes the two-word rule', () {
      expect(hasMinWords('عطل', 2), isFalse);
      expect(hasMinWords('عطل عربيتي', 2), isTrue);
    });
  });
}

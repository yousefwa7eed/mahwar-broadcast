/// قواعد نصية صغيرة تُستخدم في تحقق النماذج — منفصلة لتُختبر وحدها.
library;

/// حرف أو رقم (لاتيني أو عربي) — الرمز وحده لا يُحتسب كلمة.
final RegExp _wordChar = RegExp(r'[A-Za-z0-9\u0600-\u06FF]');

/// عدد الكلمات الفعلية في [text] بعد تجاهل المسافات الزائدة والرموز وحدها.
int countWords(String text) {
  var count = 0;
  for (final token in text.trim().split(RegExp(r'\s+'))) {
    if (_wordChar.hasMatch(token)) count++;
  }
  return count;
}

/// هل يحتوي [text] على [minWords] كلمة على الأقل؟
bool hasMinWords(String text, int minWords) => countWords(text) >= minWords;

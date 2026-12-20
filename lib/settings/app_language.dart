enum AppLanguage {
  hindi('hi', 'हिन्दी', 'hi-IN', 'नमस्ते। हिन्दी चुनें।'),
  english('en', 'English', 'en-IN', 'Hello. Choose English.'),
  hinglish('hi-Latn', 'Hinglish', 'hi-IN', 'नमस्ते। रोमन हिन्दी चुनें।');

  const AppLanguage(this.code, this.label, this.voiceLocale, this.preview);

  final String code;
  final String label;
  final String voiceLocale;
  final String preview;

  static AppLanguage? fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }

  String text(String english, String hindi, String hinglish) => switch (this) {
        AppLanguage.english => english,
        AppLanguage.hindi => hindi,
        AppLanguage.hinglish => hinglish,
      };
}

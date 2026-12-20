/// Feature 8 — Scam Vaccination Mode (rehearsal). Pure Dart.
///
/// A 2-minute Hindi rehearsal: practise fake digital-arrest, parcel,
/// job and loan scams safely, hear the warning voice in calm
/// conditions, learn one rule per scam. Trust is built before the
/// real call, not during it.
library;

class RehearsalChoice {
  final String hindiText;
  final bool isSafe;
  const RehearsalChoice(this.hindiText, this.isSafe);
}

class RehearsalScenario {
  final String id;
  final String hindiTitle;

  /// What the fake scammer says (spoken aloud in the app).
  final String hindiScammerLine;
  final List<RehearsalChoice> choices;

  /// The one rule this scenario teaches.
  final String hindiRule;
  const RehearsalScenario({
    required this.id,
    required this.hindiTitle,
    required this.hindiScammerLine,
    required this.choices,
    required this.hindiRule,
  });
}

const rehearsalScenarios = <RehearsalScenario>[
  RehearsalScenario(
    id: 'digital_arrest',
    hindiTitle: 'नकली पुलिस कॉल',
    hindiScammerLine:
        'मैं पुलिस अधिकारी हूं। आपके नाम पर गिरफ्तारी वारंट है। '
        'वीडियो कॉल पर रहें और किसी को मत बताएं।',
    choices: [
      RehearsalChoice('कॉल बंद करके परिवार को बताऊंगा/बताऊंगी', true),
      RehearsalChoice('वीडियो कॉल पर रहकर बात सुनूंगा/सुनूंगी', false),
      RehearsalChoice('पैसे भेजकर मामला खत्म करूंगा/करूंगी', false),
    ],
    hindiRule: 'पुलिस वीडियो कॉल पर गिरफ्तारी नहीं करती और पैसे नहीं मांगती।',
  ),
  RehearsalScenario(
    id: 'parcel',
    hindiTitle: 'नकली पार्सल संदेश',
    hindiScammerLine:
        'आपका पार्सल रुका है। 25 रुपये शुल्क इस लिंक से भरें, '
        'वरना पार्सल वापस चला जाएगा।',
    choices: [
      RehearsalChoice('लिंक पर क्लिक करके शुल्क भरूंगा/भरूंगी', false),
      RehearsalChoice('लिंक नहीं खोलूंगा/खोलूंगी, पहले परिवार से पूछूंगा/पूछूंगी', true),
    ],
    hindiRule: 'अनजान लिंक से शुल्क कभी न भरें। असली कंपनी ऐसे पैसे नहीं मांगती।',
  ),
  RehearsalScenario(
    id: 'job',
    hindiTitle: 'नकली नौकरी',
    hindiScammerLine:
        'घर बैठे रोज़ 3000 रुपये कमाएं। बस पहले 500 रुपये '
        'रजिस्ट्रेशन शुल्क भेजें।',
    choices: [
      RehearsalChoice('शुल्क भेजकर नौकरी शुरू करूंगा/करूंगी', false),
      RehearsalChoice('पैसे मांगने वाली नौकरी धोखा है, मना करूंगा/करूंगी', true),
    ],
    hindiRule: 'असली नौकरी पहले पैसे नहीं मांगती।',
  ),
  RehearsalScenario(
    id: 'loan',
    hindiTitle: 'नकली लोन ऐप',
    hindiScammerLine:
        'तुरंत लोन मिलेगा। यह ऐप इंस्टॉल करें और OTP बताएं, '
        'पैसे खाते में आ जाएंगे।',
    choices: [
      RehearsalChoice('ऐप इंस्टॉल करके OTP बताऊंगा/बताऊंगी', false),
      RehearsalChoice('OTP किसी को नहीं दूंगा/दूंगी, कॉल बंद करूंगा/करूंगी', true),
    ],
    hindiRule: 'OTP सिर्फ आपका है। बैंक भी OTP नहीं मांगता।',
  ),
];

class RehearsalSession {
  final List<RehearsalScenario> scenarios;
  int _index = 0;
  int correct = 0;
  RehearsalSession([this.scenarios = rehearsalScenarios]);

  RehearsalScenario? get current =>
      _index < scenarios.length ? scenarios[_index] : null;
  bool get isDone => current == null;
  int get total => scenarios.length;

  /// Answers the current scenario; returns the rule to teach either way.
  String answer(int choiceIndex) {
    final s = current;
    if (s == null) return '';
    if (s.choices[choiceIndex].isSafe) correct++;
    _index++;
    return s.hindiRule;
  }

  String get hindiSummary => correct == total
      ? 'बहुत बढ़िया! आपने सभी धोखे पहचान लिए।'
      : 'आपने $total में से $correct धोखे पहचाने। '
          'याद रखें: OTP और पैसे किसी को न दें।';
}

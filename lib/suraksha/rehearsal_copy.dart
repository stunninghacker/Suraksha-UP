import '../settings/app_language.dart';
import 'rehearsal.dart';

typedef RehearsalCopy = ({
  String title,
  String line,
  List<String> choices,
  String rule
});

RehearsalCopy rehearsalCopy(AppLanguage l, RehearsalScenario scenario) {
  if (l == AppLanguage.hindi) {
    return (
      title: scenario.hindiTitle,
      line: scenario.hindiScammerLine,
      choices: scenario.choices.map((c) => c.hindiText).toList(),
      rule: scenario.hindiRule
    );
  }
  return (l == AppLanguage.english ? _english : _roman)[scenario.id]!;
}

const _english = <String, RehearsalCopy>{
  'digital_arrest': (
    title: 'Fake police call',
    line:
        'I am a police officer. There is a warrant for your arrest. Stay on the video call and tell nobody.',
    choices: [
      'Hang up and tell family',
      'Stay on the video call',
      'Send money to close the case'
    ],
    rule:
        'Police do not arrest you on a video call or demand payment to close a case.',
  ),
  'parcel': (
    title: 'Fake parcel message',
    line:
        'Your parcel is on hold. Pay ₹25 through this link or it will be returned.',
    choices: ['Open the link and pay', 'Leave the link closed and ask family'],
    rule:
        'Avoid payment links from unknown senders. Check the delivery through the official service.',
  ),
  'job': (
    title: 'Fake job offer',
    line: 'Earn ₹3,000 a day from home. First send a ₹500 registration fee.',
    choices: ['Pay and start the job', 'Turn down the job that asks for money'],
    rule: 'An upfront registration fee for a job offer is a warning sign.',
  ),
  'loan': (
    title: 'Fake loan app',
    line:
        'Get a loan right now. Install this app and tell me your OTP so money can reach your account.',
    choices: [
      'Install the app and share my OTP',
      'Keep my OTP private and hang up'
    ],
    rule:
        'Keep your OTP private, even if the caller claims to work for a bank.',
  ),
};

const _roman = <String, RehearsalCopy>{
  'digital_arrest': (
    title: 'Nakli police call',
    line:
        'Main police afsar hoon. Aapke naam par warrant hai. Video call par rahein aur kisi ko mat batayein.',
    choices: [
      'Call kaat kar parivar ko bataayein',
      'Video call par rahein',
      'Maamla khatam karne ke liye paise bhejein'
    ],
    rule:
        'Police video call par giraftaar nahi karti aur maamla khatam karne ke liye paise nahi maangti.',
  ),
  'parcel': (
    title: 'Nakli parcel message',
    line:
        'Aapka parcel ruka hai. Is link se ₹25 dein, warna parcel laut jayega.',
    choices: [
      'Link kholkar paise dein',
      'Link band rakhein aur parivar se poochhein'
    ],
    rule:
        'Anjaan link se paise na dein. Delivery ki jaanch asli service se karein.',
  ),
  'job': (
    title: 'Nakli naukri',
    line: 'Ghar se roz ₹3,000 kamaayein. Pehle ₹500 registration fee bhejein.',
    choices: [
      'Fee dekar naukri shuru karein',
      'Paise maangne wali naukri mana karein'
    ],
    rule: 'Naukri se pehle registration fee maangna khatre ka sanket hai.',
  ),
  'loan': (
    title: 'Nakli loan app',
    line:
        'Turant loan chahiye? App install karein aur OTP batayein, paise khaate mein aa jayenge.',
    choices: [
      'App install karke OTP batayein',
      'OTP apne paas rakhein aur call kaat dein'
    ],
    rule: 'OTP kisi ko na dein, chahe caller khud ko bank ka afsar bataye.',
  ),
};

/// Language is scoped to the running Dart isolate, including Android's
/// headless engines. Selection and persistence live in language.dart.
AppLanguage strings = AppLanguage.en;

enum AppLanguage {
  en('English'),
  hi('हिन्दी'),
  gu('ગુજરાતી');

  const AppLanguage(this.nativeName);
  final String nativeName;

  static AppLanguage? fromCode(String? code) => values.where((v) => v.name == code).firstOrNull;

  String _pick(String english, String hindi, String gujarati) => switch (this) {
    AppLanguage.en => english,
    AppLanguage.hi => hindi,
    AppLanguage.gu => gujarati,
  };


  // Language and formatting
  String get shortDay => _pick('d', 'दि', 'દિ');
  String get shortWeek => _pick('w', 'ह', 'અઠ');
  String get shortFortnight => _pick('2w', 'प', 'પખ');
  String get shortMonth => _pick('m', 'मा', 'મ');
  String get shortYear => _pick('y', 'व', 'વ');
  String get withinLimit => _pick('Within limit', 'सीमा में', 'મર્યાદામાં');
  String get overLimitLabel => _pick('Over limit', 'सीमा पार', 'મર્યાદા વટાવી');

  String streakUnit(String unit, int count) {
    if (count == 1) return unit;
    if (this == AppLanguage.en) return '${unit}s';
    if (unit == week) return _pick('weeks', 'हफ़्ते', 'અઠવાડિયાં');
    if (unit == fortnight) return _pick('fortnights', 'पखवाड़े', 'પખવાડિયાં');
    if (unit == month) return _pick('months', 'महीने', 'મહિના');
    return unit;
  }

  String streakCaption(String unit, int count) {
    final label = streakUnit(unit, count);
    return _pick('$label streak', 'लगातार $label', 'સળંગ $label');
  }

  String paletteName(String id, String name) => switch (id) {
    'amoled' => _pick(name, 'काला', 'કાળો'),
    'ocean' => _pick(name, 'महासागर', 'મહાસાગર'),
    'forest' => _pick(name, 'जंगल', 'જંગલ'),
    'mint' => _pick(name, 'पुदीना', 'ફુદીનો'),
    'violet' => _pick(name, 'बैंगनी', 'જાંબલી'),
    'rose' => _pick(name, 'गुलाब', 'ગુલાબ'),
    'crimson' => _pick(name, 'सुर्ख़', 'ઘેરો લાલ'),
    'gold' => _pick(name, 'सुनहरा', 'સોનેરી'),
    'slate' => _pick(name, 'स्लेट', 'સ્લેટ'),
    'paper' => _pick(name, 'कागज़', 'કાગળ'),
    'daylight' => _pick(name, 'दिन', 'દિવસ'),
    'midnight' => _pick(name, 'आधी रात', 'મધરાત'),
    'sunset' => _pick(name, 'सूर्यास्त', 'સૂર્યાસ્ત'),
    'dusk' => _pick(name, 'शाम', 'સાંજ'),
    'berry' => _pick(name, 'बेरी', 'બેરી'),
    'aqua' => _pick(name, 'फ़िरोज़ी', 'ફિરોઝી'),
    'lime' => _pick(name, 'लाइम', 'લીંબુડી'),
    'coral' => _pick(name, 'मूँगा', 'પરવાળું'),
    'indigo' => _pick(name, 'नील', 'ગળી'),
    'copper' => _pick(name, 'ताँबा', 'તાંબું'),
    'sakura' => _pick(name, 'सकुरा', 'સાકુરા'),
    'emerald' => _pick(name, 'पन्ना', 'પન્નું'),
    'sand' => _pick(name, 'रेत', 'રેતી'),
    'steel' => _pick(name, 'इस्पात', 'સ્ટીલ'),
    'neon' => _pick(name, 'निऑन', 'નિયોન'),
    'cream' => _pick(name, 'क्रीम', 'ક્રીમ'),
    'sky' => _pick(name, 'आकाश', 'આકાશ'),
    'blush' => _pick(name, 'लाली', 'ગુલાબી'),
    'meadow' => _pick(name, 'हरा मैदान', 'મેદાન'),
    'lilac' => _pick(name, 'बकाइन', 'લાઇલેક'),
    'lemon' => _pick(name, 'नींबू', 'લીંબુ'),
    _ => name,
  };

  String get language => _pick('Language', 'भाषा', 'ભાષા');
  String get followPhone => _pick('Follow phone', 'फ़ोन की भाषा', 'ફોનની ભાષા');
  String goalChange(int change) {
    final count = change.abs();
    final noun = count == 1 ? 'goal' : 'goals';
    return change > 0
        ? _pick('$count more $noun met', '$count ज़्यादा लक्ष्य पूरे', '$count વધુ લક્ષ્યો પૂરાં')
        : _pick('$count fewer $noun met', '$count कम लक्ष्य पूरे', '$count ઓછાં લક્ષ્યો પૂરાં');
  }

  List<String> get dayInitials => switch (this) {
    AppLanguage.en => const ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    AppLanguage.hi => const ['सो', 'मं', 'बु', 'गु', 'शु', 'श', 'र'],
    AppLanguage.gu => const ['સો', 'મં', 'બુ', 'ગુ', 'શુ', 'શ', 'ર'],
  };

  String loggedHabit(String habitName) => _pick('Logged $habitName', '$habitName दर्ज किया', '$habitName નોંધ્યું');

  // Habit templates and Health Connect
  String get drinkWater => _pick('Drink water', 'पानी पिएँ', 'પાણી પીઓ');
  String get read => _pick('Read', 'पढ़ें', 'વાંચો');
  String get stepsUnit => _pick('steps', 'कदम', 'પગલાં');
  String get walkSteps => _pick('Walk 8,000 steps', '8,000 कदम चलें', '8,000 પગલાં ચાલો');
  String get meditate => _pick('Meditate', 'ध्यान करें', 'ધ્યાન કરો');
  String get workout => _pick('Workout', 'कसरत', 'કસરત');
  String get sleepHours => _pick('Sleep 8 hours', '8 घंटे सोएँ', '8 કલાક ઊંઘો');
  String get brushTeeth => _pick('Brush teeth', 'दाँत साफ़ करें', 'દાંત સાફ કરો');
  String get focusSessions => _pick('Focus sessions', 'एकाग्रता के सत्र', 'એકાગ્રતાનાં સત્રો');
  String get study => _pick('Study', 'पढ़ाई', 'અભ્યાસ');
  String get practiceCoding => _pick('Practice coding', 'कोडिंग का अभ्यास करें', 'કોડિંગની પ્રેક્ટિસ કરો');
  String get stretch => _pick('Stretch', 'स्ट्रेचिंग करें', 'સ્ટ્રેચિંગ કરો');
  String get writeInMyJournal => _pick('Write in my journal', 'डायरी लिखें', 'ડાયરી લખો');
  String get gratitudeTemplate => _pick(
        'Note something I am grateful for',
        'आभार की एक बात लिखें',
        'આભારની એક વાત લખો',
      );
  String get takeVitamins => _pick('Take vitamins', 'विटामिन लें', 'વિટામિન લો');
  String get takeMedicine => _pick('Take medicine', 'दवा लें', 'દવા લો');
  String get doses => _pick('doses', 'खुराक', 'ડોઝ');
  String get wakeUpEarly => _pick('Wake up early', 'जल्दी उठें', 'વહેલા ઊઠો');
  String get tidyUp => _pick('Tidy up', 'सामान व्यवस्थित करें', 'સામાન ગોઠવો');
  String get noSugar => _pick('No sugar', 'चीनी से परहेज़', 'ખાંડ ટાળો');
  String get noSmoking => _pick('No smoking', 'धूम्रपान न करें', 'ધૂમ્રપાન ટાળો');
  String get noEndlessScrolling => _pick(
        'No endless scrolling',
        'बेवजह स्क्रॉल न करें',
        'અમસ્તું સ્ક્રોલ કરવાનું ટાળો',
      );
  String get manual => _pick('Manual', 'खुद दर्ज करें', 'જાતે નોંધો');
  String get steps => _pick('Steps', 'कदम', 'પગલાં');
  String get workoutTime => _pick('Workout time', 'कसरत का समय', 'કસરતનો સમય');
  String get sleep => _pick('Sleep', 'नींद', 'ઊંઘ');
  String get dailyStepGoal => _pick('Daily step goal', 'रोज़ के कदमों का लक्ष्य', 'રોજનાં પગલાંનું લક્ષ્ય');
  String get dailyWorkoutGoal => _pick('Daily workout goal', 'रोज़ की कसरत का लक्ष्य', 'રોજની કસરતનું લક્ષ્ય');
  String get nightlySleepGoal => _pick('Nightly sleep goal', 'रात की नींद का लक्ष्य', 'રાતની ઊંઘનું લક્ષ્ય');
  String get minutes => _pick('minutes', 'मिनट', 'મિનિટ');

  // Schedules and streaks
  String get mon => _pick('Mon', 'सोम', 'સોમ');
  String get tue => _pick('Tue', 'मंगल', 'મંગળ');
  String get wed => _pick('Wed', 'बुध', 'બુધ');
  String get thu => _pick('Thu', 'गुरु', 'ગુરુ');
  String get fri => _pick('Fri', 'शुक्र', 'શુક્ર');
  String get sat => _pick('Sat', 'शनि', 'શનિ');
  String get sun => _pick('Sun', 'रवि', 'રવિ');
  String get everyDay => _pick('Every day', 'हर दिन', 'દરરોજ');
  String get noDaysSelected => _pick('No days selected', 'कोई दिन नहीं चुना', 'કોઈ દિવસ પસંદ કર્યો નથી');
  String timesPerWeek(int count) => _pick(
        '$count times a week',
        'हफ़्ते में $count बार',
        'અઠવાડિયામાં $count વાર',
      );
  String everyNDays(int dayCount) => _pick('Every $dayCount days', 'हर $dayCount दिन में', 'દર $dayCount દિવસે');
  String get weekly => _pick('Weekly', 'हर हफ़्ते', 'દર અઠવાડિયે');
  String get everyTwoWeeks => _pick('Every 2 weeks', 'हर 2 हफ़्ते में', 'દર 2 અઠવાડિયે');
  String timesPerFortnight(int count) => _pick(
        '$count times per 2 weeks',
        '2 हफ़्ते में $count बार',
        '2 અઠવાડિયામાં $count વાર',
      );
  String get monthly => _pick('Monthly', 'हर महीने', 'દર મહિને');
  String timesPerMonth(int count) => _pick('$count times a month', 'महीने में $count बार', 'મહિનામાં $count વાર');
  String get yearly => _pick('Yearly', 'हर साल', 'દર વર્ષે');
  String timesPerYear(int count) => _pick('$count times a year', 'साल में $count बार', 'વર્ષમાં $count વાર');
  String get day => _pick('day', 'दिन', 'દિવસ');
  String get week => _pick('week', 'हफ़्ता', 'અઠવાડિયું');
  String get fortnight => _pick('fortnight', 'पखवाड़ा', 'પખવાડિયું');
  String get month => _pick('month', 'महीना', 'મહિનો');
  String get year => _pick('year', 'साल', 'વર્ષ');

  // Home-screen summary
  String get noHabitsToday => _pick('No habits today', 'आज कोई आदत नहीं', 'આજે કોઈ આદત નથી');
  String moreHabits(int count) => _pick('+$count more', '+$count और', 'વધુ $count');
  String widgetSummary(int finished, int total) => _pick(
        '$finished of $total done',
        '$total में से $finished पूरे',
        '$total માંથી $finished પૂરાં',
      );
  String widgetMinutes(String habitName, int elapsed, int target) => _pick(
        '○ $habitName  $elapsed/$target min',
        '○ $habitName  $elapsed/$target मिनट',
        '○ $habitName  $elapsed/$target મિનિટ',
      );

  // Backup validation and time off
  String get invalidBackup => _pick(
        'This file is not a valid backup.',
        'यह मान्य बैकअप फ़ाइल नहीं है।',
        'આ માન્ય બૅકઅપ ફાઇલ નથી.',
      );
  String get wrongBackupFormat => _pick(
        'This is not an Ember Arc backup file.',
        'यह Ember Arc की बैकअप फ़ाइल नहीं है।',
        'આ Ember Arcની બૅકઅપ ફાઇલ નથી.',
      );
  String get newerBackupVersion => _pick(
        'This backup was made by a newer version of Ember Arc. Update the app and try again.',
        'यह बैकअप Ember Arc के नए संस्करण में बना था। ऐप अपडेट करके फिर कोशिश करें।',
        'આ બૅકઅપ Ember Arcના નવા સંસ્કરણમાં બન્યું હતું. ઍપ અપડેટ કરીને ફરી પ્રયાસ કરો.',
      );
  String damagedField(String field) => _pick(
        'The backup is damaged ($field).',
        'बैकअप में खराबी है ($field)।',
        'બૅકઅપમાં ખામી છે ($field).',
      );
  String get damagedBackup => _pick(
        'The backup is damaged or incomplete.',
        'बैकअप खराब या अधूरा है।',
        'બૅકઅપ બગડેલું અથવા અધૂરું છે.',
      );
  String get backupHistoryMismatch => _pick(
        'The backup is damaged (habits do not match their history).',
        'बैकअप में आदतें और उनका इतिहास मेल नहीं खाते।',
        'બૅકઅપમાં આદતો અને તેમનો ઇતિહાસ મેળ ખાતાં નથી.',
      );
  String get emptyBackup => _pick(
        'This backup is empty. Your data has not been changed.',
        'बैकअप खाली है। आपका डेटा नहीं बदला गया।',
        'બૅકઅપ ખાલી છે. તમારો ડેટા બદલાયો નથી.',
      );
  String get overlappingVacations => _pick(
        'The backup contains overlapping vacations.',
        'बैकअप में छुट्टियों की तारीखें आपस में टकराती हैं।',
        'બૅકઅપમાં રજાઓની તારીખો એકબીજા સાથે અથડાય છે.',
      );
  String get invalidTimeOffOrChallenges => _pick(
        'The backup contains invalid time off or challenges.',
        'बैकअप में छुट्टी या चुनौती की जानकारी अमान्य है।',
        'બૅકઅપમાં રજા કે પડકારની માહિતી અમાન્ય છે.',
      );
  String get invalidBackupEntries => _pick(
        'The backup contains invalid or duplicate entries.',
        'बैकअप में अमान्य या दोहराई गई प्रविष्टियाँ हैं।',
        'બૅકઅપમાં અમાન્ય અથવા પુનરાવર્તિત નોંધો છે.',
      );
  String get thatFileIsEmpty => _pick('That file is empty.', 'फ़ाइल खाली है।', 'ફાઇલ ખાલી છે.');
  String get invalidHistoryCsv => _pick(
        'This does not look like an Ember Arc history file. It needs habit, date and amount columns.',
        'Ember Arc की इतिहास फ़ाइल में habit, date और amount कॉलम होने चाहिए।',
        'Ember Arcના ઇતિહાસની ફાઇલમાં habit, date અને amount કૉલમ જરૂરી છે.',
      );
  String get futureRangeRequired => _pick(
        'Choose a current or future date range.',
        'आज से या आगे की तारीखें चुनें।',
        'આજની કે પછીની તારીખો પસંદ કરો.',
      );
  String get vacationAlreadyPlanned => _pick(
        'A vacation is already planned.',
        'छुट्टी पहले से तय है।',
        'રજા પહેલેથી નક્કી છે.',
      );
  String get expectedAVacation => _pick('Expected a vacation.', 'छुट्टी की जानकारी चाहिए।', 'રજાની માહિતી જરૂરી છે.');

  // Milestones
  String get firstSpark => _pick('First spark', 'पहली चिंगारी', 'પહેલો તણખો');
  String get meetADailyGoal => _pick(
        'Meet a daily goal',
        'एक दिन का लक्ष्य पूरा करें',
        'એક દિવસનું લક્ષ્ય પૂરું કરો',
      );
  String get variety => _pick('Variety', 'विविधता', 'વિવિધતા');
  String get varietyDescription => _pick(
        'Meet goals for 3 different habits',
        '3 अलग-अलग आदतों के लक्ष्य पूरे करें',
        '3 જુદી જુદી આદતોનાં લક્ષ્યો પૂરાં કરો',
      );
  String get doubleDigits => _pick('Double digits', 'दहाई में पहुँचे', 'દસનો આંકડો');
  String get doubleDigitsDescription => _pick(
        'Meet 10 daily goals',
        '10 दैनिक लक्ष्य पूरे करें',
        'દૈનિક લક્ષ્ય 10 વાર પૂરું કરો',
      );
  String get onARoll => _pick('On a roll', 'लय में हैं', 'લયમાં છો');
  String get streakBadgeDescription => _pick(
        'Build a streak of 7 periods in one habit',
        'एक आदत में लगातार 7 अवधियों का लक्ष्य पूरा करें',
        'એક આદતમાં સતત 7 સમયગાળાનું લક્ષ્ય પૂરું કરો',
      );
  String get challengeWon => _pick('Challenge won', 'चुनौती जीती', 'પડકાર જીત્યો');
  String get finishAHabitChallenge => _pick(
        'Finish a habit challenge',
        'किसी आदत की चुनौती पूरी करें',
        'કોઈ આદતનો પડકાર પૂરો કરો',
      );
  String get century => _pick('Century', 'शतक', 'સદી');
  String get centuryDescription => _pick(
        'Meet 100 daily goals',
        '100 दैनिक लक्ष्य पूरे करें',
        'દૈનિક લક્ષ્ય 100 વાર પૂરું કરો',
      );
  String usedOf(String used, String limit) => _pick(
        'Used $used of $limit',
        '$limit में से $used इस्तेमाल किया',
        '$limit માંથી $used વાપર્યું',
      );

  // Notifications
  String get habitReminders => _pick('Habit reminders', 'आदतों के रिमाइंडर', 'આદતોનાં રિમાઇન્ડર');
  String get snoozedReminder => _pick(
        'Here’s the reminder you snoozed.',
        'यह वही रिमाइंडर है जिसे आपने टाला था।',
        'તમે મુલતવી રાખેલું રિમાઇન્ડર ફરી આવ્યું છે.',
      );
  String timeLeft(String duration) => _pick(
        '$duration left to reach your goal.',
        'लक्ष्य तक पहुँचने में $duration बाकी है।',
        'લક્ષ્ય સુધી પહોંચવા $duration બાકી છે.',
      );
  String moreToGoal(int count) => _pick(
        '$count more to reach your goal.',
        'लक्ष्य के लिए $count और चाहिए।',
        'લક્ષ્ય માટે હજુ $count બાકી છે.',
      );
  String amountLeft(int amount, String unit) => _pick(
        '$amount $unit left to reach your goal.',
        'लक्ष्य के लिए $amount $unit बाकी हैं।',
        'લક્ષ્ય માટે $amount $unit બાકી છે.',
      );
  String reminderNudge(String habitName) => _pick(
        'A second reminder for $habitName. Keep your momentum going.',
        '$habitName के लिए दूसरी याद। अपनी लय बनाए रखें।',
        '$habitName માટે બીજી યાદ. તમારી લય જાળવો.',
      );
  String extraReminder(String habitName) => _pick('Time for $habitName.', '$habitName का समय हो गया।', '$habitName માટેનો સમય થયો.');
  String get mainReminder => _pick(
        'A small step today keeps your streak alive.',
        'आज का छोटा सा कदम आपकी लय बनाए रखेगा।',
        'આજનું એક નાનું પગલું તમારી લય જાળવશે.',
      );
  String get reminderChannelDescription => _pick(
        'Gentle reminders for the habits you choose.',
        'चुनी हुई आदतों के लिए रिमाइंडर।',
        'પસંદ કરેલી આદતો માટે રિમાઇન્ડર.',
      );
  String get done => _pick('Done', 'पूरा', 'પૂર્ણ');
  String snoozeMinutes(int minuteCount) => _pick('Snooze ${minuteCount}m', '$minuteCount मिनट बाद', '$minuteCount મિનિટ પછી');
  String get habitTimers => _pick('Habit timers', 'आदतों के टाइमर', 'આદતોનાં ટાઇમર');
  String get timerRunning => _pick('Timer running', 'टाइमर चल रहा है', 'ટાઇમર ચાલુ છે');
  String pausedAt(String duration) => _pick('Paused at $duration', '$duration पर रुका है', '$duration પર થોભ્યું છે');
  String get timerChannelDescription => _pick(
        'Shows a timer that is running for a habit.',
        'आदत का चालू टाइमर दिखाता है।',
        'આદતનું ચાલુ ટાઇમર બતાવે છે.',
      );
  String get pause => _pick('Pause', 'रोकें', 'થોભો');
  String get resume => _pick('Resume', 'फिर शुरू करें', 'ફરી શરૂ કરો');
  String get save => _pick('Save', 'सहेजें', 'સાચવો');
  String limitReached(String habitName) => _pick(
        '$habitName: limit reached',
        '$habitName की सीमा पूरी हुई',
        '$habitName ની મર્યાદા પૂરી થઈ',
      );
  String timerGoalMet(String habitName) => _pick(
        '$habitName: goal reached',
        '$habitName का लक्ष्य पूरा हुआ',
        '$habitName નું લક્ષ્ય પૂરું થયું',
      );
  String sessionDone(String habitName, int session, int total) => _pick(
        '$habitName: session $session of $total done',
        '$habitName · $total में से सत्र $session पूरा',
        '$habitName · $total માંથી સત્ર $session પૂરું',
      );
  String get limitAlert => _pick(
        'That is all the time you set for today. Open Ember Arc to stop the timer.',
        'आज की समय सीमा पूरी हुई। टाइमर रोकने के लिए Ember Arc खोलें।',
        'આજની સમયમર્યાદા પૂરી થઈ. ટાઇમર રોકવા Ember Arc ખોલો.',
      );
  String get goalAlert => _pick(
        'Nice work. Open Ember Arc to save your time.',
        'बहुत अच्छे! समय सहेजने के लिए Ember Arc खोलें।',
        'સરસ! સમય સાચવવા Ember Arc ખોલો.',
      );
  String get sessionAlert => _pick(
        'Take a short break, then start the next session.',
        'थोड़ा आराम करें, फिर अगला सत्र शुरू करें।',
        'થોડો આરામ કરો, પછી આગળનું સત્ર શરૂ કરો.',
      );

  // App lock
  String get unlockEmber => _pick('Unlock Ember Arc', 'Ember Arc अनलॉक करें', 'Ember Arc અનલૉક કરો');
  String get emberIsLocked => _pick('Ember Arc is locked', 'Ember Arc लॉक है', 'Ember Arc લૉક છે');
  String get unlock => _pick('Unlock', 'अनलॉक करें', 'અનલૉક કરો');

  // Habit setup
  String get basics => _pick('Basics', 'विवरण', 'વિગત');
  String get goal => _pick('Goal', 'लक्ष्य', 'લક્ષ્ય');
  String get schedule => _pick('Schedule', 'समय', 'સમય');
  String get review => _pick('Review', 'समीक्षा', 'સમીક્ષા');
  String setupStep(int index, int total, String title) => _pick(
        'Step $index of $total: $title',
        '$total में से चरण $index: $title',
        '$total માંથી પગલું $index: $title',
      );
  String get habitPreview => _pick('Habit preview', 'आदत की झलक', 'આદતની ઝલક');
  String get returnToReview => _pick('Return to review', 'समीक्षा पर लौटें', 'સમીક્ષા પર પાછા જાઓ');
  String get reviewChanges => _pick('Review changes', 'बदलाव जाँचें', 'ફેરફારો તપાસો');
  String get reviewChangesHint => _pick(
        'Check the draft before saving your changes.',
        'बदलाव सहेजने से पहले जाँच लें।',
        'ફેરફારો સાચવતાં પહેલાં તપાસો.',
      );
  String editSetupSection(String section) => _pick('Edit $section', '$section बदलें', '$section બદલો');
  String get noCategorySet => _pick('No category', 'कोई श्रेणी नहीं', 'કોઈ શ્રેણી નથી');
  String get noEndDateSet => _pick('No end date', 'कोई आखिरी तारीख नहीं', 'કોઈ અંતિમ તારીખ નથી');
  String get noRemindersSet => _pick('Reminders off', 'रिमाइंडर बंद', 'રિમાઇન્ડર બંધ');
  String get savingHabit => _pick('Saving…', 'सहेज रहे हैं…', 'સાચવી રહ્યાં છીએ…');
  String get completionUnits => _pick('completions', 'बार', 'વાર');
  String setupSavedNumber(int number) => _pick(
        'Will be saved as $number.',
        '$number के रूप में सहेजा जाएगा।',
        '$number તરીકે સાચવાશે.',
      );
  String setupColor(String hex) => _pick('Colour $hex', 'रंग $hex', 'રંગ $hex');
  String get clearIconSearch => _pick('Clear icon search', 'चिह्न की खोज हटाएँ', 'ચિહ્નની શોધ સાફ કરો');
  String get selectWeekdays => _pick('Mon–Fri', 'सोम–शुक्र', 'સોમ–શુક્ર');
  String get selectWeekend => _pick('Sat–Sun', 'शनि–रवि', 'શનિ–રવિ');
  String get selectAllDays => _pick('All days', 'सभी दिन', 'બધા દિવસ');
  String sessionsWithFinal(int count, String regular, String last) => _pick(
        '$count sessions · $regular each, last $last. You get an alert as each one ends.',
        '$count सत्र · हर एक $regular, आखिरी $last। हर सत्र के अंत में सूचना मिलेगी।',
        '$count સત્રો · દરેક $regular, છેલ્લું $last. દરેક સત્ર પૂરું થતાં સૂચના મળશે.',
      );
  String get learningReminder => _pick(
        'Using your chosen time until 3 days show a pattern.',
        'तीन दिनों में एक जैसा समय दिखने तक आपका चुना समय इस्तेमाल होगा।',
        'ત્રણ દિવસનો સમય સરખો જણાય ત્યાં સુધી તમે પસંદ કરેલો સમય વપરાશે.',
      );
  String smartTime(String time) => _pick(
        'Smart reminder at $time today',
        'आज का स्मार्ट रिमाइंडर $time बजे',
        'આજનું સ્માર્ટ રિમાઇન્ડર $time વાગ્યે',
      );
  String sessionsSummary(int count, int minuteCount) => _pick(
        '$count sessions of $minuteCount min. You get an alert as each one ends.',
        '$count सत्र, हर एक $minuteCount मिनट का। हर सत्र के अंत में सूचना मिलेगी।',
        '$minuteCount મિનિટનાં $count સત્રો. દરેક સત્ર પૂરું થતાં સૂચના મળશે.',
      );
  String get healthUnavailable => _pick(
        'Ember Arc can\'t read Health Connect yet. Install or open Health Connect and allow access, then '
        'edit this habit again.',
        'Ember Arc अभी Health Connect नहीं पढ़ सकता। Health Connect इंस्टॉल करें या खोलें, अनुमति दें और '
        'फिर इस आदत को बदलें।',
        'Ember Arc હજી Health Connect વાંચી શકતું નથી. Health Connect ઇન્સ્ટૉલ કરો કે ખોલો, પરવાનગી આપો '
        'અને ફરી આ આદત સંપાદિત કરો.',
      );
  String get habitStartDate => _pick('Habit start date', 'आदत शुरू होने की तारीख', 'આદત શરૂ થવાની તારીખ');
  String get habitEndDate => _pick('Habit end date', 'आदत खत्म होने की तारीख', 'આદત પૂરી થવાની તારીખ');
  String get giveYourHabitAName => _pick(
        'Give your habit a name.',
        'अपनी आदत का नाम लिखें।',
        'તમારી આદતનું નામ લખો.',
      );
  String get pickAtLeastOneDay => _pick(
        'Pick at least one day.',
        'कम से कम एक दिन चुनें।',
        'ઓછામાં ઓછો એક દિવસ પસંદ કરો.',
      );
  String minutesValue(int minuteCount) => _pick('$minuteCount min', '$minuteCount मिनट', '$minuteCount મિનિટ');
  String hoursValue(int hours) => _pick('$hours hr', '$hours घंटे', '$hours કલાક');
  String hoursMinutes(int hours, int minuteCount) => _pick(
        '$hours hr $minuteCount min',
        '$hours घंटे $minuteCount मिनट',
        '$hours કલાક $minuteCount મિનિટ',
      );
  String healthSource(String source) => _pick('Health: $source', 'स्वास्थ्य · $source', 'આરોગ્ય · $source');
  String underLimit(String duration) => _pick('Under $duration', '$duration से कम', '$duration કરતાં ઓછું');
  String get avoidIt => _pick('Avoid it', 'परहेज़', 'ટાળો');
  String get once => _pick('Once', 'एक बार', 'એક વાર');
  String timesValue(int count) => _pick('$count times', '$count बार', '$count વાર');
  String endsOn(String date) => _pick('Ends $date', 'अंत $date', 'અંત $date');
  String smartFallback(String time) => _pick(
        'Smart · $time fallback',
        'स्मार्ट · वैकल्पिक समय $time',
        'સ્માર્ટ · વૈકલ્પિક સમય $time',
      );
  String get cancel => _pick('Cancel', 'रद्द करें', 'રદ કરો');
  String get invalidEndDate => _pick(
        'The end date must be on or after the start date.',
        'आखिरी तारीख शुरू होने की तारीख से पहले नहीं हो सकती।',
        'છેલ્લી તારીખ શરૂઆતની તારીખ પહેલાં ન હોઈ શકે.',
      );
  String get invalidLink => _pick(
        'That link does not look right. Try a web address like example.com.',
        'लिंक सही नहीं लगता। example.com जैसा पता आज़माएँ।',
        'લિંક સાચી લાગતી નથી. example.com જેવું સરનામું અજમાવો.',
      );
  String get notificationsDenied => _pick(
        'Allow notifications in Android settings to receive habit reminders.',
        'रिमाइंडर पाने के लिए Android सेटिंग में सूचनाओं की अनुमति दें।',
        'રિમાઇન્ડર મેળવવા Android સેટિંગમાં સૂચનાઓની પરવાનગી આપો.',
      );
  String get confirmStartChange => _pick(
        'Change the start date?',
        'शुरुआत की तारीख बदलें?',
        'શરૂઆતની તારીખ બદલવી છે?',
      );
  String get startChangeInfo => _pick(
        'Days before the new start date stop counting towards this habit, and days since an earlier '
        'start count as missed. Nothing you logged is deleted.',
        'नई तारीख से पहले के दिन नहीं गिने जाएँगे। पहले की तारीख चुनने पर खाली दिन चूके हुए माने '
        'जाएँगे। आपकी कोई भी प्रविष्टि नहीं मिटेगी।',
        'નવી તારીખ પહેલાના દિવસો ગણાશે નહીં. વહેલી તારીખ પસંદ કરશો તો ખાલી દિવસો ચૂકેલા ગણાશે. તમારી '
        'કોઈ નોંધ ભૂંસાશે નહીં.',
      );
  String get confirmChange => _pick('Change it', 'बदलें', 'બદલો');
  String get goalChangeTitle => _pick(
        'Apply the new goal from when?',
        'नया लक्ष्य कब से लागू करें?',
        'નવું લક્ષ્ય ક્યારથી લાગુ કરવું છે?',
      );
  String get goalChangeInfo => _pick(
        'Past days can keep the goal they had, so your streak and history stay as they were, or '
        'everything can be judged against the new goal.',
        'पुराने लक्ष्य रखने पर आपका पिछला रिकॉर्ड और सिलसिला वही रहेगा। आप सभी दिनों पर नया लक्ष्य भी '
        'लागू कर सकते हैं।',
        'જૂનાં લક્ષ્યો રાખવાથી તમારો અગાઉનો રેકૉર્ડ અને સળંગ ક્રમ જળવાશે. તમે બધા દિવસો માટે નવું '
        'લક્ષ્ય પણ લાગુ કરી શકો છો.',
      );
  String get allPastDays => _pick('All past days', 'सभी पिछले दिन', 'બધા અગાઉના દિવસો');
  String get fromToday => _pick('From today', 'आज से', 'આજથી');
  String get nameHabit => _pick('Name your habit', 'आदत का नाम रखें', 'આદતનું નામ આપો');
  String get setTheGoal => _pick('Set the goal', 'लक्ष्य तय करें', 'લક્ષ્ય નક્કી કરો');
  String get chooseASchedule => _pick('Choose a schedule', 'समय तय करें', 'સમય નક્કી કરો');
  String get reviewAndCreate => _pick('Review and create', 'जाँचें और बनाएँ', 'તપાસો અને બનાવો');
  String get nameHint => _pick(
        'Pick something small and clear. You can change anything later.',
        'शुरुआत छोटी और आसान रखें। बाद में सब बदल सकते हैं।',
        'નાની અને સરળ શરૂઆત કરો. પછી બધું બદલી શકશો.',
      );
  String get goalHint => _pick('What counts as done?', 'आदत कब पूरी मानी जाए?', 'આદત ક્યારે પૂરી ગણવી?');
  String get scheduleHint => _pick(
        'When does it repeat, and when should Ember Arc remind you?',
        'कितनी बार दोहराएँगे और Ember Arc कब याद दिलाए?',
        'કેટલી વાર કરશો અને Ember Arc ક્યારે યાદ અપાવે?',
      );
  String get reviewHint => _pick(
        'Check how it looks, then create it.',
        'देख लें कि सब ठीक है, फिर आदत बनाएँ।',
        'બધું બરાબર છે તે જોઈને આદત બનાવો.',
      );
  String get onceADayEveryDay => _pick('Once a day, every day.', 'रोज़ एक बार।', 'દરરોજ એક વાર.');
  String get specificDays => _pick('Specific days', 'चुने हुए दिन', 'પસંદ કરેલા દિવસો');
  String get weekdayHint => _pick(
        'Pick the weekdays it happens.',
        'हफ़्ते के दिन चुनें।',
        'અઠવાડિયાના દિવસો પસંદ કરો.',
      );
  String get weeklyCount => _pick('Times per week', 'हफ़्ते में कितनी बार', 'અઠવાડિયામાં કેટલી વાર');
  String get flexibleWeekHint => _pick(
        'Any days you like, a set number each week.',
        'हफ़्ते में तय संख्या में, अपनी पसंद के दिनों पर।',
        'દર અઠવાડિયે નક્કી કરેલી વાર, તમારી પસંદના દિવસોએ.',
      );
  String get everyFewDays => _pick('Every few days', 'हर कुछ दिनों में', 'દર થોડા દિવસે');
  String get intervalHint => _pick(
        'A repeating gap, like every 3 days.',
        'एक तय अंतर पर, जैसे हर 3 दिन में।',
        'નક્કી અંતરે, જેમ કે દર 3 દિવસે.',
      );
  String get weeklyGoal => _pick('Weekly goal', 'साप्ताहिक लक्ष्य', 'સાપ્તાહિક લક્ષ્ય');
  String get weeklyGoalHint => _pick(
        'A number of completions each week.',
        'हर हफ़्ते कितनी बार पूरा करना है।',
        'દર અઠવાડિયે કેટલી વાર પૂરું કરવું.',
      );
  String get fortnightlyGoal => _pick('Fortnightly goal', 'दो हफ़्तों का लक्ष्य', 'બે અઠવાડિયાનું લક્ષ્ય');
  String get fortnightlyGoalHint => _pick(
        'A number of completions every two weeks.',
        'हर दो हफ़्तों में कितनी बार पूरा करना है।',
        'દર બે અઠવાડિયે કેટલી વાર પૂરું કરવું.',
      );
  String get monthlyGoal => _pick('Monthly goal', 'मासिक लक्ष्य', 'માસિક લક્ષ્ય');
  String get monthlyGoalHint => _pick(
        'A number of completions each month.',
        'हर महीने कितनी बार पूरा करना है।',
        'દર મહિને કેટલી વાર પૂરું કરવું.',
      );
  String get yearlyGoal => _pick('Yearly goal', 'सालाना लक्ष्य', 'વાર્ષિક લક્ષ્ય');
  String get yearlyGoalHint => _pick(
        'A number of completions each year.',
        'हर साल कितनी बार पूरा करना है।',
        'દર વર્ષે કેટલી વાર પૂરું કરવું.',
      );
  String get editHabit => _pick('Edit habit', 'आदत बदलें', 'આદત બદલો');
  String get newHabit => _pick('New habit', 'नई आदत', 'નવી આદત');
  String get back => _pick('Back', 'पीछे', 'પાછળ');
  String get saveChanges => _pick('Save changes', 'बदलाव सहेजें', 'ફેરફારો સાચવો');
  String get createHabit => _pick('Create habit', 'आदत बनाएँ', 'આદત બનાવો');
  String get continueLabel => _pick('Continue', 'आगे बढ़ें', 'આગળ વધો');
  String get health => _pick('Health', 'स्वास्थ्य', 'આરોગ્ય');
  String get learning => _pick('Learning', 'सीखना', 'શિક્ષણ');
  String get work => _pick('Work', 'काम', 'કામ');
  String get personal => _pick('Personal', 'निजी', 'વ્યક્તિગત');
  String get habitName => _pick('Habit name', 'आदत का नाम', 'આદતનું નામ');
  String get quickStart => _pick('Quick start', 'तुरंत शुरू करें', 'ઝટપટ શરૂઆત');
  String get categoryOptional => _pick('Category (optional)', 'श्रेणी (वैकल्पिक)', 'શ્રેણી (વૈકલ્પિક)');
  String get categoryHint => _pick(
        'Choose below or type a new category',
        'नीचे चुनें या नई श्रेणी लिखें',
        'નીચે પસંદ કરો અથવા નવી શ્રેણી લખો',
      );
  String get clearCategory => _pick('Clear category', 'श्रेणी हटाएँ', 'શ્રેણી દૂર કરો');
  String get icon => _pick('Icon', 'चिह्न', 'ચિહ્ન');
  String get colour => _pick('Colour', 'रंग', 'રંગ');
  String get doIt => _pick('Do it', 'करें', 'કરો');
  String get positiveHabitHint => _pick(
        'Tick it off, or count it: 8 glasses, 20 pages.',
        'पूरा होने पर निशान लगाएँ या गिनें, जैसे 8 गिलास या 20 पन्ने।',
        'પૂરું થાય ત્યારે નિશાની કરો કે ગણો, જેમ કે 8 ગ્લાસ કે 20 પાનાં.',
      );
  String get negativeHabitHint => _pick(
        'Something to stay away from, like sugar or scrolling.',
        'जिससे बचना है, जैसे चीनी या स्क्रॉल करना।',
        'જે ટાળવું છે, જેમ કે ખાંડ કે સ્ક્રોલ કરવું.',
      );
  String get timed => _pick('Timed', 'समय मापें', 'સમય માપો');
  String get timedHabitHint => _pick(
        'Track time with a timer. Set a goal or a limit.',
        'टाइमर से समय मापें। लक्ष्य या सीमा तय करें।',
        'ટાઇમરથી સમય માપો. લક્ષ્ય કે મર્યાદા નક્કી કરો.',
      );
  String get dailyTimeLimit => _pick('Daily time limit', 'रोज़ की समय सीमा', 'રોજની સમયમર્યાદા');
  String get dailyTimeTarget => _pick('Daily time target', 'रोज़ के समय का लक्ष्य', 'રોજના સમયનું લક્ષ્ય');
  String get dailyCompletionTarget => _pick(
        'Daily completion target',
        'रोज़ कितनी बार पूरा करना है',
        'રોજ કેટલી વાર પૂરું કરવું',
      );
  String get type => _pick('Type', 'प्रकार', 'પ્રકાર');
  String get healthTypeHint => _pick(
        'The type is set by the Health Connect source below.',
        'प्रकार नीचे चुने गए Health Connect स्रोत से तय होता है।',
        'પ્રકાર નીચે પસંદ કરેલા Health Connect સ્રોતથી નક્કી થાય છે.',
      );
  String get applyTheDayRule => _pick('Apply the 2-day rule', '2 दिन का नियम लगाएँ', '2 દિવસનો નિયમ લાગુ કરો');
  String get twoDayExplanation => _pick(
        'One missed scheduled period is allowed; two in a row break the streak.',
        'एक बार चूक सकते हैं। लगातार दो बार चूकने पर सिलसिला टूटता है।',
        'એક વાર ચૂકી શકો છો. સળંગ બે વાર ચૂકવાથી ક્રમ તૂટે છે.',
      );
  String get keepUnderThisTime => _pick('Keep under this time', 'इस समय से कम रखें', 'આ સમયથી ઓછું રાખો');
  String get limitExplanation => _pick(
        'A limit, like 30 minutes of social media. The day stays done until the timer passes it.',
        'जैसे सोशल मीडिया पर 30 मिनट। समय सीमा पार होने तक दिन पूरा माना जाता है।',
        'જેમ કે સોશિયલ મીડિયા માટે 30 મિનિટ. મર્યાદા ઓળંગાય ત્યાં સુધી દિવસ પૂરો ગણાય છે.',
      );
  String get sessionOption => _pick(
        'Split into sessions (optional)',
        'सत्रों में बाँटें (वैकल्पिक)',
        'સત્રોમાં વહેંચો (વૈકલ્પિક)',
      );
  String get minutesEach => _pick('minutes each', 'मिनट प्रति सत्र', 'મિનિટ પ્રતિ સત્ર');
  String get sessionLengthHint => _pick(
        'e.g. 25 for focus rounds',
        'जैसे ध्यान लगाने के लिए 25',
        'જેમ કે એકાગ્રતા માટે 25',
      );
  String get countedInOptional => _pick('Counted in (optional)', 'इकाई (वैकल्पिक)', 'એકમ (વૈકલ્પિક)');
  String get mlPagesDoses => _pick('ml, pages, doses...', 'मिली, पन्ने, खुराक…', 'મિલી, પાનાં, ડોઝ…');
  String get eachTapAdds => _pick('Each tap adds', 'हर टैप पर जोड़ें', 'દરેક ટૅપે ઉમેરો');
  String get saveToHealthConnect => _pick(
        'Save to Health Connect',
        'Health Connect में सहेजें',
        'Health Connectમાં સાચવો',
      );
  String get waterSyncHint => _pick(
        'Adds each drink you log to Health Connect as water',
        'दर्ज किए हर पेय को Health Connect में पानी के रूप में जोड़ता है',
        'નોંધેલું દરેક પીણું Health Connectમાં પાણી તરીકે ઉમેરે છે',
      );
  String get waterSyncDenied => _pick(
        'Health Connect did not allow writing water.',
        'Health Connect ने पानी दर्ज करने की अनुमति नहीं दी।',
        'Health Connectએ પાણી નોંધવાની પરવાનગી આપી નથી.',
      );
  String get fillInAutomatically => _pick('Fill in automatically', 'अपने आप भरें', 'આપમેળે ભરો');
  String get noIWillLogItMyself => _pick('No, I will log it myself', 'नहीं, खुद दर्ज करें', 'ના, જાતે નોંધો');
  String fromHealth(String source) => _pick(
        'From Health Connect: $source',
        'Health Connect से · $source',
        'Health Connectમાંથી · $source',
      );
  String get healthHint => _pick(
        'Ember Arc reads this from Health Connect when you open the app. Tapping the habit refreshes it.',
        'ऐप खुलने पर Ember Arc इसे Health Connect से पढ़ता है। आदत पर टैप करके अपडेट करें।',
        'ઍપ ખોલો ત્યારે Ember Arc આ માહિતી Health Connectમાંથી વાંચે છે. અપડેટ કરવા આદત પર ટૅપ કરો.',
      );
  String get completionsPerWeek => _pick(
        'Completions per week',
        'हफ़्ते में कितनी बार पूरा करें',
        'અઠવાડિયામાં કેટલી વાર પૂરું કરવું',
      );
  String get repeatEveryNDays => _pick('Repeat every N days', 'कितने दिनों में दोहराएँ', 'કેટલા દિવસે ફરી કરવું');
  String get periodGoal => _pick(
        'Goal completions in this period',
        'इस अवधि में कितनी बार पूरा करें',
        'આ સમયગાળામાં કેટલી વાર પૂરું કરવું',
      );
  String get repeat => _pick('Repeat', 'दोहराएँ', 'ફરી કરો');
  String get dates => _pick('Dates', 'तारीखें', 'તારીખો');
  String get startDateHint => _pick(
        'Starts on. Pick an earlier day to log past days.',
        'शुरुआत। पिछले दिनों की प्रगति दर्ज करने के लिए पहले की तारीख चुनें।',
        'શરૂઆત. અગાઉના દિવસોની પ્રગતિ નોંધવા પહેલાની તારીખ પસંદ કરો.',
      );
  String get setAnEndDate => _pick('Set an end date', 'आखिरी तारीख तय करें', 'છેલ્લી તારીખ નક્કી કરો');
  String get endDateHint => _pick(
        'For a challenge or a short sprint. Your history stays after it ends.',
        'चुनौती या छोटे लक्ष्य के लिए। बाद में भी रिकॉर्ड रहेगा।',
        'પડકાર કે ટૂંકા લક્ષ્ય માટે. તમારો ઇતિહાસ જળવાશે.',
      );
  String endDateSummary(String dayCount) => _pick('Ends on. $dayCount', 'आखिरी दिन। $dayCount', 'છેલ્લો દિવસ. $dayCount');
  // Smart habit recovery
  String get recoveryTitle => _pick('Habit recovery', 'आदत फिर शुरू करें', 'આદત ફરી શરૂ કરો');
  String get recoveryFreshStart => _pick('A fresh start', 'एक नई शुरुआत', 'એક નવી શરૂઆત');
  String get recoveryEncouragement => _pick(
    'An unfinished goal does not erase earlier progress. Choose a habit and take one realistic next step.',
    'अधूरा लक्ष्य पिछली प्रगति को नहीं मिटाता। एक आदत चुनें और एक व्यावहारिक अगला कदम लें।',
    'અધૂરું લક્ષ્ય અગાઉની પ્રગતિને ભૂંસતું નથી. એક આદત પસંદ કરો અને શક્ય હોય તેવું એક આગળનું પગલું ભરો.',
  );
  String recoveryReadyCount(int count) => _pick(
    '$count ${count == 1 ? 'habit ready' : 'habits ready'} for a fresh start',
    '$count आदतें नई शुरुआत के लिए तैयार हैं',
    '$count આદતો નવી શરૂઆત માટે તૈયાર છે',
  );
  String get recoveryHideToday => _pick('Hide recovery prompt today', 'आज यह सुझाव छिपाएँ', 'આજે આ સૂચન છુપાવો');
  String get recoveryReady => _pick('Ready to restart', 'फिर शुरू करने के लिए तैयार', 'ફરી શરૂ કરવા તૈયાર');
  String get recoveryRestarted => _pick('Back in motion today', 'आज फिर शुरुआत हुई', 'આજે ફરી શરૂઆત થઈ');
  String recoveryLastUnfinished(String date) => _pick(
    'Last unfinished goal period ended $date',
    'पिछली अधूरी लक्ष्य अवधि $date को समाप्त हुई',
    'છેલ્લો અધૂરો લક્ષ્ય સમયગાળો $date ના રોજ પૂરો થયો',
  );
  String recoveryUnfinishedPeriods(int count) => _pick(
    '$count recent consecutive unfinished ${count == 1 ? 'goal period' : 'goal periods'}',
    'हाल की लगातार $count अधूरी लक्ष्य अवधियाँ',
    'તાજેતરના સતત $count અધૂરા લક્ષ્ય સમયગાળા',
  );
  String recoveryPreviousWins(int count) => _pick(
    '$count recent completed ${count == 1 ? 'goal period still counts' : 'goal periods still count'}',
    'हाल की $count पूरी लक्ष्य अवधियाँ अब भी गिनी जाती हैं',
    'તાજેતરના $count પૂરા થયેલા લક્ષ્ય સમયગાળા હજુ ગણાય છે',
  );
  String get recoveryNextStep => _pick(
    'Start with a manageable step and record only what you actually do.',
    'एक आसान कदम से शुरू करें और केवल वही दर्ज करें जो आप वास्तव में करते हैं।',
    'શક્ય હોય એવા પગલાથી શરૂઆત કરો અને ખરેખર જે કરો તે જ નોંધો.',
  );
  String get recoveryLoggedToday => _pick(
    'You have recorded real progress today. That is a fresh start, even if the goal is not complete yet.',
    'आज आपने वास्तविक प्रगति दर्ज की है। यह नई शुरुआत है, भले ही लक्ष्य अभी पूरा न हुआ हो।',
    'આજે તમે ખરેખર પ્રગતિ નોંધાવી છે. લક્ષ્ય હજુ પૂરું ન થયું હોય તો પણ આ નવી શરૂઆત છે.',
  );
  String get recoveryOpenHabit => _pick('Open check-in', 'प्रविष्टि खोलें', 'નોંધ ખોલો');
  String get recoveryViewProgress => _pick('View progress', 'प्रगति देखें', 'પ્રગતિ જુઓ');
  String get recoveryReviewGoal => _pick('Review goal', 'लक्ष्य की समीक्षा करें', 'લક્ષ્યની સમીક્ષા કરો');
  String get recoveryAdjustHint => _pick(
    'If you change your goal, choose From today to keep earlier goals as they were.',
    'लक्ष्य बदलने पर पुराने लक्ष्यों को वैसे ही रखने के लिए आज से चुनें।',
    'લક્ષ્ય બદલો તો અગાઉના લક્ષ્યો યથાવત્ રાખવા આજથી પસંદ કરો.',
  );
  String get recoveryEmptyTitle => _pick('No restart suggestions today', 'आज फिर शुरू करने का कोई सुझाव नहीं', 'આજે ફરી શરૂ કરવાનું કોઈ સૂચન નથી');
  String get recoveryEmptyHint => _pick(
    'Keep following your own schedule. Come back here whenever you want to review a fresh start.',
    'अपने तय कार्यक्रम का पालन करते रहें। जब नई शुरुआत की समीक्षा करनी हो, यहाँ लौटें।',
    'તમારા પોતાના સમયપત્રક પ્રમાણે ચાલતા રહો. નવી શરૂઆતની સમીક્ષા કરવી હોય ત્યારે અહીં પાછા આવો.',
  );
  String get recoveryNeedBreak => _pick('Need a break?', 'विराम चाहिए?', 'વિરામ જોઈએ છે?');
  String get recoveryBreakHint => _pick(
    'You can plan time off using your existing time-off controls. Nothing is changed automatically.',
    'मौजूदा छुट्टी नियंत्रण से विराम की योजना बना सकते हैं। कुछ भी अपने आप नहीं बदलता।',
    'હાલના રજાના નિયંત્રણથી વિરામનું આયોજન કરી શકો છો. કંઈ પણ આપમેળે બદલાતું નથી.',
  );
  String get recoveryRulesHint => _pick(
    'Suggestions use finished goal periods from the last 28 habit days, exclude protected and off days under the goal rules, and skip inactive, Health Connect and limit habits. They never change logs, streaks or goals.',
    'सुझाव पिछले 28 आदत दिनों की समाप्त लक्ष्य अवधियों पर आधारित हैं। लक्ष्य नियमों के अनुसार सुरक्षित और विराम के दिन, निष्क्रिय आदतें, Health Connect और सीमा वाली आदतें शामिल नहीं होतीं। रिकॉर्ड, सिलसिले या लक्ष्य कभी अपने आप नहीं बदलते।',
    'સૂચનો છેલ્લા 28 આદતના દિવસોના પૂરા થયેલા લક્ષ્ય સમયગાળા પરથી આવે છે. લક્ષ્યના નિયમો મુજબ સુરક્ષિત દિવસો, વિરામના દિવસો, નિષ્ક્રિય આદતો, Health Connect અને મર્યાદાવાળી આદતો સામેલ નથી. નોંધો, સળંગ ક્રમ કે લક્ષ્યો આપમેળે બદલાતા નથી.',
  );

  // Shareable images
  String get shareCardTitle => _pick('Share progress card', 'प्रगति कार्ड साझा करें', 'પ્રગતિ કાર્ડ શેર કરો');
  String get shareCardFormat => _pick('Image format', 'चित्र का प्रारूप', 'ચિત્રનું સ્વરૂપ');
  String get shareSquare => _pick('Square', 'चौकोर', 'ચોરસ');
  String get shareStory => _pick('Story (9:16)', 'स्टोरी (9:16)', 'સ્ટોરી (9:16)');
  String get shareCardStyle => _pick('Card style', 'कार्ड की शैली', 'કાર્ડની શૈલી');
  String get shareStyleEmber => _pick('Ember', 'एम्बर', 'એમ્બર');
  String get shareStyleCream => _pick('Cream', 'क्रीम', 'ક્રીમ');
  String get shareStyleOcean => _pick('Ocean', 'महासागर', 'મહાસાગર');
  String get shareCardPrivacy => _pick('Privacy', 'निजता', 'ગોપનીયતા');
  String get shareIncludeName => _pick('Include habit name', 'आदत का नाम शामिल करें', 'આદતનું નામ સામેલ કરો');
  String get shareIncludeDate => _pick('Include date', 'तारीख शामिल करें', 'તારીખ સામેલ કરો');
  String get shareCardPrivacyHint => _pick(
    'Only the visible card is shared. Notes and individual logs are never included. Review the image before choosing an app.',
    'केवल दिखाई देने वाला कार्ड साझा होगा। नोट और अलग-अलग रिकॉर्ड कभी शामिल नहीं होते। ऐप चुनने से पहले चित्र देखें।',
    'ફક્ત દેખાતું કાર્ડ શેર થશે. નોંધો અને વ્યક્તિગત લૉગ ક્યારેય સામેલ થતા નથી. ઍપ પસંદ કરતા પહેલાં ચિત્ર જુઓ.',
  );
  String get shareStreakTitle => _pick('Habit streak', 'आदत का सिलसिला', 'આદતનો સળંગ ક્રમ');
  String get shareBadgeTitle => _pick('Badge earned', 'बैज अर्जित', 'બૅજ મેળવ્યો');
  String get sharePng => _pick('Share PNG', 'PNG साझा करें', 'PNG શેર કરો');
  String get sharePreparingImage => _pick('Preparing image…', 'चित्र तैयार कर रहे हैं…', 'ચિત્ર તૈયાર થઈ રહ્યું છે…');
  String get shareCardFailed => _pick('Could not prepare the card. Please try again.', 'कार्ड तैयार नहीं हो सका। दोबारा कोशिश करें।', 'કાર્ડ તૈયાર થઈ શક્યું નથી. ફરી પ્રયાસ કરો.');

  // Unified reminder center
  String get reminderCenter => _pick('Reminder center', 'रिमाइंडर केंद्र', 'રિમાઇન્ડર કેન્દ્ર');
  String get reminderCenterHint => _pick('Review upcoming reminders and edit their times', 'आने वाले रिमाइंडर और उनके समय बदलें', 'આગામી રિમાઇન્ડર જુઓ અને સમય બદલો');
  String get reminderUpcoming => _pick('Upcoming', 'आगामी', 'આગામી');
  String get reminderManage => _pick('Manage reminders', 'रिमाइंडर प्रबंधित करें', 'રિમાઇન્ડર સંચાલિત કરો');
  String get reminderOn => _pick('Reminders on', 'रिमाइंडर चालू', 'રિમાઇન્ડર ચાલુ');
  String get reminderInactive => _pick('Inactive', 'निष्क्रिय', 'નિષ્ક્રિય');
  String get reminderInactiveHint => _pick('Reminders are inactive for this habit.', 'इस आदत के रिमाइंडर निष्क्रिय हैं।', 'આ આદતના રિમાઇન્ડર નિષ્ક્રિય છે.');
  String get reminderFutureStart => _pick('Starts later', 'बाद में शुरू होगी', 'પછી શરૂ થશે');
  String get reminderTimesPassed => _pick('Today’s reminder times have passed', 'आज के रिमाइंडर का समय बीत गया है', 'આજના રિમાઇન્ડરનો સમય વીતી ગયો છે');
  String get reminderPlannedToday => _pick('Planned today', 'आज निर्धारित', 'આજે આયોજન છે');
  String get reminderCheckingPermission => _pick('Checking notification permission…', 'सूचना की अनुमति जाँच रहे हैं…', 'સૂચનાની પરવાનગી તપાસી રહ્યા છીએ…');
  String get reminderPermissionOn => _pick('Notifications allowed', 'सूचनाओं की अनुमति है', 'સૂચનાઓની પરવાનગી છે');
  String get reminderPermissionOff => _pick('Notifications blocked', 'सूचनाएँ बंद हैं', 'સૂચનાઓ બંધ છે');
  String get reminderPermissionUnknown => _pick('Notification permission unavailable', 'सूचना की अनुमति की जानकारी उपलब्ध नहीं', 'સૂચનાની પરવાનગીની માહિતી ઉપલબ્ધ નથી');
  String get reminderCheckPermission => _pick('Check notification permission', 'सूचना की अनुमति जाँचें', 'સૂચનાની પરવાનગી તપાસો');
  String get reminderAllowNotifications => _pick('Allow notifications', 'सूचनाओं की अनुमति दें', 'સૂચનાઓની પરવાનગી આપો');
  String reminderTodaySummary(int count) => _pick('$count planned today', 'आज $count रिमाइंडर निर्धारित', 'આજે $count રિમાઇન્ડરનું આયોજન');
  String reminderActiveSummary(int count) => _pick('$count habits with reminders on', '$count आदतों के रिमाइंडर चालू', '$count આદતોના રિમાઇન્ડર ચાલુ');
  String get reminderNext => _pick('Next planned', 'अगला निर्धारित', 'આગામી આયોજન');
  String reminderNextDays(int count) => _pick('Next $count habit days', 'अगले $count आदत के दिन', 'આગામી $count આદતના દિવસો');
  String get reminderForecastHint => _pick(
    'A forecast from your saved settings, not a delivery log. Android may deliver later; snoozed reminders are not included.',
    'सहेजी गई सेटिंग के आधार पर अनुमान है, भेजी गई सूचनाओं की सूची नहीं। Android देर से सूचना दे सकता है; स्नूज़ किए रिमाइंडर शामिल नहीं हैं।',
    'સાચવેલી સેટિંગ પરથી અંદાજ છે, મોકલેલી સૂચનાઓની યાદી નથી. Android મોડેથી સૂચના આપી શકે છે; સ્નૂઝ કરેલા રિમાઇન્ડર સામેલ નથી.',
  );
  String get reminderNothingPlanned => _pick('No reminders planned for this period.', 'इस अवधि के लिए कोई रिमाइंडर निर्धारित नहीं है।', 'આ સમયગાળા માટે કોઈ રિમાઇન્ડરનું આયોજન નથી.');
  String get reminderExtraTime => _pick('Extra reminder', 'अतिरिक्त रिमाइंडर', 'વધારાનો રિમાઇન્ડર');
  String get reminderEdit => _pick('Edit reminders', 'रिमाइंडर बदलें', 'રિમાઇન્ડર બદલો');
  String get reminderKeepTimes => _pick('Turn off without losing your saved times.', 'सहेजे गए समय खोए बिना बंद करें।', 'સાચવેલા સમય ગુમાવ્યા વિના બંધ કરો.');
  String get reminderDuplicateHint => _pick('Reminders at the same time are combined.', 'एक ही समय के रिमाइंडर को मिलाया जाता है।', 'એક જ સમયના રિમાઇન્ડર ભેગા થાય છે.');
  String get reminderEditConflict => _pick('This habit or its reminders changed. Open it again to edit.', 'यह आदत या इसके रिमाइंडर बदल गए हैं। बदलने के लिए दोबारा खोलें।', 'આ આદત અથવા તેના રિમાઇન્ડર બદલાયા છે. ફેરફાર કરવા ફરી ખોલો.');

  String get reminders => _pick('Reminders', 'रिमाइंडर', 'રિમાઇન્ડર');
  String get dailyReminder => _pick('Daily reminder', 'रोज़ का रिमाइंडर', 'રોજનું રિમાઇન્ડર');
  String get reminderHint => _pick(
        'On scheduled days. Snooze for 10 or 30 minutes from the notification.',
        'तय दिनों पर। सूचना से 10 या 30 मिनट के लिए टालें।',
        'નક્કી કરેલા દિવસોએ. સૂચનામાંથી 10 કે 30 મિનિટ માટે મુલતવી રાખો.',
      );
  String get fallbackTime => _pick('Fallback time', 'वैकल्पिक समय', 'વૈકલ્પિક સમય');
  String get reminderTime => _pick('Reminder time', 'रिमाइंडर का समय', 'રિમાઇન્ડરનો સમય');
  String get smartReminders => _pick('Smart reminders', 'स्मार्ट रिमाइंडर', 'સ્માર્ટ રિમાઇન્ડર');
  String get smartReminderHint => _pick(
        'Save the first check-in time each day on this phone. Use the last 28 days to remind you 15 '
        'minutes before your usual time.',
        'रोज़ पहली प्रविष्टि का समय इस फ़ोन पर सहेजें। पिछले 28 दिनों के आधार पर आपके सामान्य समय से '
        '15 मिनट पहले याद दिलाएँ।',
        'રોજ પહેલી નોંધનો સમય આ ફોનમાં સાચવો. છેલ્લા 28 દિવસના આધારે તમારા સામાન્ય સમયની 15 મિનિટ '
        'પહેલાં યાદ અપાવો.',
      );
  String get addDoseReminder => _pick(
        'Add another time (other doses)',
        'और समय जोड़ें (अन्य खुराक)',
        'બીજો સમય ઉમેરો (બીજા ડોઝ)',
      );
  String get addAnotherTime => _pick('Add another time', 'और समय जोड़ें', 'બીજો સમય ઉમેરો');
  String get partialProgressNudge => _pick('Partial-progress nudge', 'अधूरी प्रगति की याद', 'અધૂરી પ્રગતિની યાદ');
  String get nudgeHint => _pick(
        'Send a second reminder later in the day',
        'दिन में बाद में फिर याद दिलाएँ',
        'દિવસમાં પછીથી ફરી યાદ અપાવો',
      );
  String get nudgeTime => _pick('Nudge time', 'दोबारा याद दिलाने का समय', 'ફરી યાદ અપાવવાનો સમય');
  String get dayInTotal => _pick('1 day in total.', 'कुल 1 दिन।', 'કુલ 1 દિવસ.');
  String daysTotal(int dayCount) => _pick('$dayCount days in total.', 'कुल $dayCount दिन।', 'કુલ $dayCount દિવસ.');
  String get linkOptional => _pick('Link (optional)', 'लिंक (वैकल्पिक)', 'લિંક (વૈકલ્પિક)');
  String get linkExample => _pick(
        'example.com or an app link',
        'example.com या ऐप लिंक',
        'example.com કે ઍપની લિંક',
      );
  String get linkHint => _pick(
        'Adds an "Open link" button to the habit, for a website or an app.',
        'वेबसाइट या ऐप के लिए आदत में लिंक खोलने का बटन जोड़ता है।',
        'વેબસાઇટ કે ઍપ માટે આદતમાં લિંક ખોલવાનું બટન ઉમેરે છે.',
      );
  String get optional => _pick('Optional', 'वैकल्पिक', 'વૈકલ્પિક');
  String get yourHabit => _pick('Your habit', 'आपकी आदत', 'તમારી આદત');
  String get firstCheckInToday => _pick(
        'Your first check-in is today. Make it count.',
        'पहली बार आज दर्ज करें। अच्छी शुरुआत करें।',
        'આજે પહેલી નોંધ કરો. સારી શરૂઆત કરો.',
      );
  String firstCheckInDate(String date) => _pick(
        'Your first check-in is on $date.',
        'पहली प्रविष्टि $date को करें।',
        'પહેલી નોંધ $date ના રોજ કરો.',
      );
  String get close => _pick('Close', 'बंद करें', 'બંધ કરો');
  String get habitCreated => _pick('Habit created!', 'आदत बन गई!', 'આદત બની ગઈ!');
  String get letsGo => _pick('Let\'s go', 'चलें', 'ચાલો');
  String get iconSearchHint => _pick(
        'Search icons (run, book, money...)',
        'चिह्न खोजें (दौड़, किताब, पैसे…)',
        'ચિહ્ન શોધો (દોડ, પુસ્તક, પૈસા…)',
      );
  String get noIconMatchesThat => _pick(
        'No icon matches that.',
        'ऐसा कोई चिह्न नहीं मिला।',
        'આવું કોઈ ચિહ્ન મળ્યું નથી.',
      );
  String get showFewerIcons => _pick('Show fewer icons', 'कम चिह्न दिखाएँ', 'ઓછાં ચિહ્નો બતાવો');
  String allIcons(int count) => _pick(
        'Show all $count icons',
        'सभी $count चिह्न दिखाएँ',
        'બધાં $count ચિહ્નો બતાવો',
      );

  // Appearance
  String get lookAndDay => _pick('Look and day', 'रूप और दिन', 'દેખાવ અને દિવસ');
  String get accessibilityControls => _pick('Accessibility & controls', 'सुलभता और नियंत्रण', 'સુલભતા અને નિયંત્રણો');
  String get accessibilityControlsHint => _pick('Contrast, one-handed actions and gesture alternatives', 'कॉन्ट्रास्ट, एक हाथ से इस्तेमाल और जेस्चर के विकल्प', 'કોન્ટ્રાસ્ટ, એક હાથે ઉપયોગ અને હાવભાવના વિકલ્પો');
  String get higherContrast => _pick('Higher contrast', 'ज़्यादा कॉन्ट्रास्ट', 'વધુ કોન્ટ્રાસ્ટ');
  String get higherContrastHint => _pick('Make text and control outlines easier to distinguish. Also respects your phone’s contrast setting.', 'टेक्स्ट और नियंत्रणों की सीमाएँ स्पष्ट करें। फ़ोन की कॉन्ट्रास्ट सेटिंग का भी पालन करता है।', 'લખાણ અને નિયંત્રણોની કિનારીઓ વધુ સ્પષ્ટ બનાવો. ફોનની કોન્ટ્રાસ્ટ સેટિંગનું પણ પાલન કરે છે.');
  String get reachableActions => _pick('One-handed actions', 'एक हाथ से नियंत्रण', 'એક હાથે નિયંત્રણો');
  String get reachableActionsHint => _pick('Move Add habit and Quick check-in near your thumb on the Today screen.', 'आज की स्क्रीन पर आदत जोड़ना और तुरंत दर्ज करना अंगूठे के पास रखें।', 'આજની સ્ક્રીન પર આદત ઉમેરવા અને ઝટપટ નોંધવાના બટન અંગૂઠાની નજીક રાખો.');
  String get reachStandard => _pick('Standard', 'सामान्य', 'સામાન્ય');
  String get reachLeft => _pick('Left hand', 'बायाँ हाथ', 'ડાબો હાથ');
  String get reachRight => _pick('Right hand', 'दायाँ हाथ', 'જમણો હાથ');
  String get visibleHabitMenus => _pick('Visible habit menu buttons', 'आदत मेनू के स्पष्ट बटन', 'આદત મેનૂનાં દેખાતાં બટન');
  String get visibleHabitMenusHint => _pick('Show a dedicated details button on every habit card instead of requiring a long press.', 'लंबे समय तक दबाने के बजाय हर आदत कार्ड पर जानकारी का अलग बटन दिखाएँ।', 'લાંબું દબાવવાને બદલે દરેક આદત કાર્ડ પર વિગતોનું અલગ બટન બતાવો.');
  String habitDetailsFor(String name) => _pick('Habit details: $name', 'आदत की जानकारी: $name', 'આદતની વિગતો: $name');
  String habitStreakOnly(String streak) => _pick('Streak $streak', 'सिलसिला $streak', 'સળંગ $streak');

  String get motionAndFeedback => _pick('Motion and feedback', 'एनिमेशन और स्पर्श प्रतिक्रिया', 'એનિમેશન અને સ્પર્શ પ્રતિસાદ');
  String get reduceMotion => _pick('Reduce motion', 'एनिमेशन कम करें', 'એનિમેશન ઘટાડો');
  String get reduceMotionHint => _pick(
        'Skip decorative app animations. Always respects the phone’s accessibility setting.',
        'सजावटी ऐप एनिमेशन बंद करें। फ़ोन की सुलभता सेटिंग का हमेशा पालन होता है।',
        'એપનાં સજાવટી એનિમેશન બંધ કરો. ફોનની સુલભતા સેટિંગનું હંમેશાં પાલન થાય છે.',
      );
  String get hapticFeedback => _pick('Haptic feedback', 'स्पर्श कंपन', 'સ્પર્શ કંપન');
  String get hapticFeedbackHint => _pick(
        'Vibrate for habit actions and celebrations.',
        'आदत की कार्रवाइयों और उपलब्धियों पर कंपन।',
        'આદતની ક્રિયાઓ અને સિદ્ધિઓ પર કંપન.',
      );
  String get themeHint => _pick(
        'Pick a look. It applies right away.',
        'रूप चुनें। यह तुरंत लागू होगा।',
        'દેખાવ પસંદ કરો. તરત જ લાગુ થશે.',
      );
  String get matchMyPhone => _pick('Match my phone', 'फ़ोन के अनुसार', 'ફોન પ્રમાણે');
  String get automaticThemeInfo => _pick(
        'Uses your chosen dark or light look when the phone changes appearance.',
        'फ़ोन का रूप बदलने पर आपकी चुनी गहरी या हल्की थीम लागू होती है।',
        'ફોનનો દેખાવ બદલાય ત્યારે તમારી પસંદ કરેલી ઘેરી કે આછી થીમ લાગુ પડે છે.',
      );
  String get automaticThemeHint => _pick(
        'Switch between a dark and a light look with the phone.',
        'फ़ोन के साथ गहरे और हल्के रूप में बदलें।',
        'ફોન પ્રમાણે ઘેરો કે આછો દેખાવ અપનાવો.',
      );
  String get darkLook => _pick('Dark look', 'गहरा रूप', 'ઘેરો દેખાવ');
  String get dark => _pick('Dark', 'गहरा', 'ઘેરો');
  String get lightLook => _pick('Light look', 'हल्का रूप', 'આછો દેખાવ');
  String get light => _pick('Light', 'हल्का', 'આછો');
  String get dayStartsAt => _pick('Day starts at', 'दिन की शुरुआत', 'દિવસની શરૂઆત');
  String get dayStartInfo => _pick(
        'Stay up late? Until this time, what you log still counts for the day before.',
        'देर तक जागते हैं? इस समय से पहले की प्रविष्टियाँ पिछले दिन में गिनी जाएँगी।',
        'મોડે સુધી જાગો છો? આ સમય પહેલાં કરેલી નોંધો અગાઉના દિવસે ગણાશે.',
      );
  String get midnight => _pick('Midnight', 'आधी रात', 'મધરાત');
  String morningTime(int hours) => _pick('$hours AM', 'सुबह $hours बजे', 'સવારે $hours વાગ્યે');
  String errorMessage(Object error) => _pick(
        'Something went wrong: $error',
        'कुछ गड़बड़ हुई। $error',
        'કંઈક ખોટું થયું. $error',
      );

  // Backup and restore
  String get replaceEverything => _pick('Replace everything?', 'सब कुछ बदलें?', 'બધું બદલવું છે?');
  String restoreWarning(
    int habitCount,
    int loggedDays,
    int notes,
    int challengeCount,
    int protections,
  ) => _pick(
        'This backup contains $habitCount habits, $loggedDays logged days, $notes notes, $challengeCount challenges '
        'and $protections time-off entries.\n\nIt will replace your habits, history, notes, challenges and '
        'time off and clear active timers. This cannot be undone.',
        'इस बैकअप में $habitCount आदतें, $loggedDays दर्ज दिन, $notes नोट, $challengeCount चुनौतियाँ और छुट्टी की '
        '$protections प्रविष्टियाँ हैं।\n\nयह आपकी आदतों, इतिहास, नोट, चुनौतियों और छुट्टियों की जगह लेगा '
        'और सक्रिय टाइमर हटा देगा। इसे वापस नहीं लिया जा सकता।',
        'આ બૅકઅપમાં $habitCount આદતો, $loggedDays નોંધેલા દિવસો, $notes નોંધો, $challengeCount પડકારો અને રજાની $protections '
        'નોંધો છે.\n\nતે તમારી આદતો, ઇતિહાસ, નોંધો, પડકારો અને રજાઓની જગ્યા લેશે અને ચાલુ ટાઇમર '
        'હટાવશે. આ ફેરફાર પાછો લઈ શકાશે નહીં.',
      );
  String get replace => _pick('Replace', 'बदलें', 'બદલો');
  String restored(int habitCount, int loggedDays) => _pick(
        'Restored $habitCount habits and $loggedDays logged days.',
        '$habitCount आदतें और $loggedDays दिनों का रिकॉर्ड वापस मिला।',
        '$habitCount આદતો અને $loggedDays દિવસનો રેકૉર્ડ પાછો મળ્યો.',
      );
  String missingHabits(String names) => _pick(
        ' Not found in Ember Arc: $names.',
        ' Ember Arc में ये नहीं मिले। $names।',
        ' Ember Arcમાં આ મળ્યાં નથી. $names.',
      );
  String imported(int loggedDays, int habitCount, int skipped, String missing) => _pick(
        'Added $loggedDays days across $habitCount habits, skipped $skipped rows.$missing',
        '$habitCount आदतों में $loggedDays दिन जोड़े। $skipped पंक्तियाँ छोड़ीं।$missing',
        '$habitCount આદતોમાં $loggedDays દિવસ ઉમેર્યા. $skipped પંક્તિઓ છોડી.$missing',
      );
  String get backUpRestore => _pick('Back up & restore', 'बैकअप और बहाली', 'બૅકઅપ અને પુનઃસ્થાપન');
  String get backupInfo => _pick(
        'Everything in Ember Arc stays on this phone. A backup file lets you move to a new phone or '
        'recover after a reset. Save it somewhere safe, such as Google Drive.',
        'Ember Arc का सारा डेटा इसी फ़ोन पर रहता है। नए फ़ोन पर जाने या रीसेट के बाद डेटा वापस पाने के '
        'लिए बैकअप को Google Drive जैसी सुरक्षित जगह रखें।',
        'Ember Arcનો બધો ડેટા આ ફોનમાં રહે છે. નવા ફોનમાં ખસેડવા કે રીસેટ પછી ડેટા પાછો મેળવવા બૅકઅપ '
        'Google Drive જેવી સુરક્ષિત જગ્યાએ રાખો.',
      );
  String get backUpNow => _pick('Back up now', 'अभी बैकअप लें', 'હમણાં બૅકઅપ લો');
  String get backupContents => _pick(
        'Habits, goals, history and notes as one file',
        'आदतें, लक्ष्य, इतिहास और नोट एक फ़ाइल में',
        'આદતો, લક્ષ્યો, ઇતિહાસ અને નોંધો એક ફાઇલમાં',
      );
  String get restoreFromABackup => _pick('Restore from a backup', 'बैकअप से वापस लाएँ', 'બૅકઅપમાંથી પાછું મેળવો');
  String get restoreHint => _pick(
        'Replaces everything in Ember Arc with a backup file',
        'Ember Arc का सारा डेटा बैकअप के डेटा से बदलता है',
        'Ember Arcનો બધો ડેટા બૅકઅપના ડેટાથી બદલે છે',
      );
  String get exportHistoryAsCsv => _pick('Export history as CSV', 'इतिहास CSV में सहेजें', 'ઇતિહાસ CSVમાં સાચવો');
  String get exportCsvHint => _pick(
        'One row per logged day, for spreadsheets',
        'स्प्रेडशीट में हर दर्ज दिन की अलग पंक्ति',
        'સ્પ્રેડશીટમાં દરેક નોંધેલા દિવસની અલગ પંક્તિ',
      );
  String get importHistoryFromCsv => _pick(
        'Import history from CSV',
        'CSV से इतिहास जोड़ें',
        'CSVમાંથી ઇતિહાસ ઉમેરો',
      );
  String get importCsvHint => _pick(
        'Adds logged days for habits you already have. Nothing is lowered or removed',
        'मौजूदा आदतों में दर्ज दिन जोड़ता है। कुछ भी घटता या मिटता नहीं है।',
        'હાલની આદતોમાં નોંધેલા દિવસો ઉમેરે છે. કશું ઓછું થતું કે ભૂંસાતું નથી.',
      );
  String get privacyAutomation => _pick('Privacy & automation', 'निजता और ऑटोमेशन', 'ગોપનીયતા અને ઑટોમેશન');
  String get privacyHint => _pick(
        'App lock, Tasker actions and the quick settings tile',
        'ऐप लॉक, Tasker के काम और क्विक सेटिंग टाइल',
        'ઍપ લૉક, Taskerની ક્રિયાઓ અને ક્વિક સેટિંગ ટાઇલ',
      );
  String logTimeFor(String habitName) => _pick('Log time · $habitName', 'समय दर्ज करें · $habitName', 'સમય નોંધો · $habitName');
  String get minutesCompleted => _pick('Minutes completed', 'पूरे किए गए मिनट', 'પૂરી કરેલી મિનિટ');
  String get min => _pick('min', 'मिनट', 'મિનિટ');
  String get clearLoggedTime => _pick('Clear logged time', 'दर्ज समय मिटाएँ', 'નોંધેલો સમય ભૂંસો');
  String get amountToAdd => _pick('Amount to add', 'कितनी मात्रा जोड़ें', 'કેટલું ઉમેરવું છે');
  String get add => _pick('Add', 'जोड़ें', 'ઉમેરો');

  // Dashboard
  String get all => _pick('All', 'सभी', 'બધી');
  String get toDo => _pick('To do', 'बाकी', 'બાકી');
  String get offDay => _pick('Off day', 'विराम', 'વિરામ');
  String get uncategorized => _pick('Uncategorized', 'बिना श्रेणी', 'શ્રેણી વગર');
  String get allCategories => _pick('All categories', 'सभी श्रेणियाँ', 'બધી શ્રેણીઓ');
  String get clearCategoryFilter => _pick(
        'Clear category filter',
        'श्रेणी फ़िल्टर हटाएँ',
        'શ્રેણીનું ફિલ્ટર દૂર કરો',
      );
  String get groupRings => _pick('Group rings', 'घेरों को समूह में दिखाएँ', 'વર્તુળો જૂથમાં બતાવો');
  String get noHabitsMatchTheseFilters => _pick(
        'No habits match these filters',
        'इन फ़िल्टर से कोई आदत नहीं मिली',
        'આ ફિલ્ટરથી કોઈ આદત મળી નથી',
      );
  String get clearFilters => _pick('Clear filters', 'फ़िल्टर हटाएँ', 'ફિલ્ટર દૂર કરો');

  // Habit details
  String get current => _pick('Current', 'अभी', 'હાલ');
  String get best => _pick('Best', 'सर्वश्रेष्ठ', 'શ્રેષ્ઠ');
  String get completion => _pick('Completion', 'प्रगति', 'પ્રગતિ');
  String get openLink => _pick('Open link', 'लिंक खोलें', 'લિંક ખોલો');
  String get couldNotOpenThatLink => _pick('Could not open that link.', 'लिंक नहीं खुला।', 'લિંક ખૂલી નથી.');
  String get timer => _pick('Timer', 'टाइमर', 'ટાઇમર');
  String get timerHint => _pick(
        'Time it live, with a notification',
        'सूचना के साथ समय मापें',
        'સૂચના સાથે સમય માપો',
      );
  String get logAnAmount => _pick('Log an amount', 'मात्रा दर्ज करें', 'માત્રા નોંધો');
  String addAmountFor(String unit, String date) => _pick(
        'Add any amount$unit for $date',
        '$date के लिए मात्रा जोड़ें$unit',
        '$date માટે માત્રા ઉમેરો$unit',
      );
  String get statsHistory => _pick('Stats & history', 'आँकड़े और इतिहास', 'આંકડા અને ઇતિહાસ');
  String get historyHint => _pick(
        'Calendar, streaks and charts',
        'कैलेंडर, सिलसिले और चार्ट',
        'કૅલેન્ડર, સળંગ ક્રમ અને ચાર્ટ',
      );
  String get dayNote => _pick('Day note', 'दिन का नोट', 'દિવસની નોંધ');
  String noteFor(String date) => _pick(
        'Add a note for $date',
        '$date के लिए नोट जोड़ें',
        '$date માટે નોંધ ઉમેરો',
      );
  String get dailyNote => _pick('Daily note', 'रोज़ का नोट', 'રોજની નોંધ');
  String get howDidThisDayGo => _pick('How did this day go?', 'आज का दिन कैसा रहा?', 'આજનો દિવસ કેવો રહ્યો?');
  String get pauseHint => _pick(
        'Temporarily exclude it from your daily list',
        'कुछ समय के लिए रोज़ की सूची से हटाएँ',
        'થોડા સમય માટે રોજની યાદીમાંથી દૂર કરો',
      );
  String get archive => _pick('Archive', 'संग्रह में रखें', 'સંગ્રહમાં મૂકો');
  String get archiveHint => _pick(
        'Hide it but keep its history',
        'इतिहास रखकर आदत छिपाएँ',
        'ઇતિહાસ રાખીને આદત છુપાવો',
      );
  String get delete => _pick('Delete', 'मिटाएँ', 'કાઢી નાખો');
  String get deleteHint => _pick(
        'Remove it and its history permanently',
        'आदत और उसका इतिहास हमेशा के लिए मिटाएँ',
        'આદત અને તેનો ઇતિહાસ કાયમ માટે કાઢી નાખો',
      );
  String get deleteHabit => _pick('Delete habit?', 'आदत मिटाएँ?', 'આદત કાઢી નાખવી છે?');
  String deleteWarning(String habitName) => _pick(
        '"$habitName" and its whole history will be removed. This cannot be undone.',
        '“$habitName” और उसका पूरा इतिहास मिट जाएगा। इसे वापस नहीं लिया जा सकता।',
        '“$habitName” અને તેનો બધો ઇતિહાસ ભૂંસાઈ જશે. આ ફેરફાર પાછો લઈ શકાશે નહીં.',
      );
  String get reviewDayHint => _pick(
        'Choose a day to review or log',
        'देखने या दर्ज करने के लिए दिन चुनें',
        'જોવા કે નોંધવા માટે દિવસ પસંદ કરો',
      );
  String get updatedFromHealthConnect => _pick(
        'Updated from Health Connect',
        'Health Connect से अपडेट हुआ',
        'Health Connectમાંથી અપડેટ થયું',
      );
  String get nothingNewInHealthConnect => _pick(
        'Nothing new in Health Connect',
        'Health Connect में कोई नई जानकारी नहीं',
        'Health Connectમાં નવી માહિતી નથી',
      );
  String markedIncomplete(String habitName) => _pick(
        '$habitName marked incomplete',
        '$habitName को अधूरा चिह्नित किया',
        '$habitName અધૂરું ચિહ્નિત કર્યું',
      );
  String habitLogged(String habitName) => _pick('$habitName logged', '$habitName दर्ज किया', '$habitName નોંધ્યું');
  String timeCleared(String habitName) => _pick('$habitName time cleared', '$habitName का समय मिटाया', '$habitName નો સમય ભૂંસ્યો');
  String minutesLogged(String habitName, int minuteCount) => _pick(
        '$habitName: $minuteCount min logged',
        '$habitName के लिए $minuteCount मिनट दर्ज किए',
        '$habitName માટે $minuteCount મિનિટ નોંધી',
      );
  String get undo => _pick('Undo', 'वापस लें', 'પાછું લો');
  String datedNote(String date) => _pick('Note · $date', 'नोट · $date', 'નોંધ · $date');
  String get whatHappenedToday => _pick('What happened today?', 'आज क्या हुआ?', 'આજે શું થયું?');
  String get vacationActive => _pick('Vacation active', 'छुट्टी जारी है', 'રજા ચાલુ છે');
  String through(String date) => _pick('Through $date', '$date तक', '$date સુધી');
  String get milestones => _pick('Milestones', 'उपलब्धियाँ', 'સિદ્ધિઓ');
  String get habitLibrary => _pick('Habit library', 'आदतों का संग्रह', 'આદતોનો સંગ્રહ');
  String get pastDayEditYourHistory => _pick(
        'Past day · edit your history',
        'पिछला दिन · रिकॉर्ड बदलें',
        'અગાઉનો દિવસ · નોંધ બદલો',
      );
  String get today => _pick('Today', 'आज', 'આજે');
  String get insights => _pick('Insights', 'विश्लेषण', 'વિશ્લેષણ');
  String get allNotes => _pick('All notes', 'सभी नोट', 'બધી નોંધો');
  String dueSummary(int finished, int total) => _pick(
        '$finished of $total due habits done',
        'तय $total में से $finished आदतें पूरी',
        'નક્કી કરેલી $total માંથી $finished આદતો પૂરી',
      );
  String get dueHabitsCompleted => _pick('Due habits completed', 'तय आदतें पूरी हुईं', 'નક્કી કરેલી આદતો પૂરી થઈ');
  String get noHabitsDueOnThisDay => _pick(
        'No habits due on this day',
        'इस दिन कोई आदत तय नहीं है',
        'આ દિવસે કોઈ આદત નક્કી નથી',
      );
  String get dailyGoalsComplete => _pick('Today’s goals complete!', 'आज के लक्ष्य पूरे!', 'આજનાં લક્ષ્યો પૂરાં!');
  String get allSparksLit => _pick('All sparks lit', 'सभी लक्ष्य पूरे!', 'બધાં લક્ષ્યો પૂરાં!');
  String get allDueComplete => _pick(
        'Every habit due on this day is complete.',
        'इस दिन की हर तय आदत पूरी हुई।',
        'આ દિવસની દરેક નક્કી કરેલી આદત પૂરી થઈ.',
      );
  String get upNext => _pick('UP NEXT', 'अब आगे', 'હવે આગળ');
  String remaining(int count) => _pick('$count remaining', '$count बाकी', '$count બાકી');
  String get completed => _pick('Completed', 'पूरा हुआ', 'પૂરું થયું');
  String get streakProtected => _pick('Streak protected', 'सिलसिला सुरक्षित है', 'સળંગ ક્રમ સુરક્ષિત છે');
  String get readyWhenYouAre => _pick('Ready when you are', 'जब चाहें शुरू करें', 'ઇચ્છો ત્યારે શરૂ કરો');
  String get undoCompletion => _pick('Undo completion', 'पूरा होने का निशान हटाएँ', 'પૂર્ણની નિશાની દૂર કરો');
  String get markComplete => _pick('Mark complete', 'पूरा चिह्नित करें', 'પૂર્ણ ચિહ્નિત કરો');
  String get noHabitsOnThisDay => _pick('No habits on this day', 'इस दिन कोई आदत नहीं है', 'આ દિવસે કોઈ આદત નથી');
  String get lightYourFirstEmber => _pick(
        'Light your first ember',
        'अपनी पहली आदत शुरू करें',
        'તમારી પહેલી આદત શરૂ કરો',
      );
  String get pastDayEmpty => _pick(
        'Your habits start on a later day. Go back to today to log them.',
        'आपकी आदतें बाद में शुरू होती हैं। दर्ज करने के लिए आज पर लौटें।',
        'તમારી આદતો પછીથી શરૂ થાય છે. નોંધવા માટે આજના દિવસે પાછા ફરો.',
      );
  String get addFirstHabit => _pick(
        'Add a habit and keep it burning every day.',
        'एक आदत जोड़ें और रोज़ निभाएँ।',
        'એક આદત ઉમેરો અને રોજ પાળો.',
      );
  String get backToToday => _pick('Back to today', 'आज पर लौटें', 'આજે પાછા ફરો');
  String get addAHabit => _pick('Add a habit', 'आदत जोड़ें', 'આદત ઉમેરો');

  // Habit library
  String get reviewTitle => _pick('Daily & weekly review', 'दैनिक और साप्ताहिक समीक्षा', 'દૈનિક અને સાપ્તાહિક સમીક્ષા');
  String get reviewDaily => _pick('Daily review', 'दैनिक समीक्षा', 'દૈનિક સમીક્ષા');
  String get reviewWeekly => _pick('Weekly review', 'साप्ताहिक समीक्षा', 'સાપ્તાહિક સમીક્ષા');
  String get reviewPreviousWeek => _pick('Previous week', 'पिछला हफ़्ता', 'અગાઉનું અઠવાડિયું');
  String get reviewNextWeek => _pick('Next week', 'अगला हफ़्ता', 'આગામી અઠવાડિયું');
  String get reviewCurrentWeek => _pick('This week', 'इस हफ़्ते', 'આ અઠવાડિયે');
  String get reviewOpenDay => _pick('Day in progress', 'दिन अभी जारी है', 'દિવસ હજુ ચાલુ છે');
  String get reviewOpenWeek => _pick('Week in progress', 'हफ़्ता अभी जारी है', 'અઠવાડિયું હજુ ચાલુ છે');
  String get reviewFixedGoals => _pick('Daily goals met', 'दैनिक लक्ष्य पूरे', 'દૈનિક લક્ષ્યો પૂરાં');
  String get reviewNoFixedGoals => _pick('No fixed daily goals', 'कोई तय दैनिक लक्ष्य नहीं', 'કોઈ નક્કી દૈનિક લક્ષ્યો નથી');
  String get reviewFlexible => _pick('Flexible schedule', 'लचीला कार्यक्रम', 'લવચીક સમયપત્રક');
  String get reviewFlexibleHint => _pick('Flexible goals have no individual daily deadline. Weekly scores use finished goal periods.', 'लचीले लक्ष्यों की किसी एक दिन की समय-सीमा नहीं होती। साप्ताहिक स्कोर में समाप्त लक्ष्य अवधियाँ गिनी जाती हैं।', 'લવચીક લક્ષ્યોની કોઈ એક દિવસની સમયમર્યાદા નથી. સાપ્તાહિક સ્કોરમાં પૂરા લક્ષ્ય સમયગાળા ગણાય છે.');
  String get reviewHabitRecap => _pick('Habit recap', 'आदतों का सार', 'આદતોનો સાર');
  String get reviewDayByDay => _pick('Day by day', 'दिन-दर-दिन', 'દિવસ પ્રમાણે');
  String get reviewEmptyDay => _pick('No habits were active on this date.', 'इस तारीख़ पर कोई आदत सक्रिय नहीं थी।', 'આ તારીખે કોઈ આદત સક્રિય નહોતી.');
  String get reviewEmptyWeek => _pick('No habits were active this week.', 'इस हफ़्ते कोई आदत सक्रिय नहीं थी।', 'આ અઠવાડિયે કોઈ આદત સક્રિય નહોતી.');
  String reviewLogs(int count) => _pick('$count ${count == 1 ? 'habit log' : 'habit logs'}', '$count आदत रिकॉर्ड', '$count આદત નોંધો');
  String reviewLoggedDays(int count) => _pick('$count ${count == 1 ? 'day' : 'days'} logged', '$count दिन दर्ज', '$count દિવસ નોંધ્યા');
  String reviewMetDays(int count) => _pick('$count ${count == 1 ? 'day' : 'days'} met', '$count दिन लक्ष्य पूरे', '$count દિવસ લક્ષ્ય પૂરાં');
  String get reviewReflection => _pick('Daily reflection', 'दिन पर विचार', 'દિવસનું ચિંતન');
  String get reviewReflectionPrompt => _pick('What went well? What would you like to do differently?', 'क्या अच्छा रहा? आप क्या अलग करना चाहेंगे?', 'શું સારું થયું? તમે શું અલગ કરવા માંગો છો?');
  String get reviewAddReflection => _pick('Add reflection', 'विचार लिखें', 'ચિંતન ઉમેરો');
  String get reviewEditReflection => _pick('Edit reflection', 'विचार बदलें', 'ચિંતન બદલો');
  String get reviewReflections => _pick('Reflections this week', 'इस हफ़्ते के विचार', 'આ અઠવાડિયાનાં ચિંતન');
  String get reviewNoReflections => _pick('No reflections yet. Open a day to add one.', 'अभी कोई विचार नहीं। जोड़ने के लिए दिन खोलें।', 'હજી કોઈ ચિંતન નથી. ઉમેરવા દિવસ ખોલો.');
  String get reviewClosedGoals => _pick('Finished goal periods', 'समाप्त लक्ष्य अवधियाँ', 'પૂરા લક્ષ્ય સમયગાળા');
  String get reviewComparedLastWeek => _pick('Compared with the same closed days last week', 'पिछले हफ़्ते के समान समाप्त दिनों से तुलना', 'ગયા અઠવાડિયાના સમાન પૂરા દિવસો સાથે સરખામણી');
  String get reviewHistoryHint => _pick('Pause and archive dates follow saved history; earlier pause intervals are unavailable.', 'रोकने और संग्रह की तारीख़ें सहेजे गए इतिहास से आती हैं; पुरानी रोक की अवधियाँ उपलब्ध नहीं हैं।', 'વિરામ અને સંગ્રહની તારીખો સાચવેલા ઇતિહાસ મુજબ છે; અગાઉના વિરામના સમયગાળા ઉપલબ્ધ નથી.');
  String get reviewNoteUnavailable => _pick('Could not load reflections.', 'विचार लोड नहीं हो सके।', 'ચિંતન લોડ થઈ શક્યાં નહીં.');

  String get librarySearch => _pick('Search habits', 'आदतें खोजें', 'આદતો શોધો');
  String get libraryDefaultOrder => _pick('Default order', 'सामान्य क्रम', 'મૂળ ક્રમ');
  String get libraryNameOrder => _pick('Name (A–Z)', 'नाम (अ–ज्ञ)', 'નામ (અ–જ્ઞ)');
  String get libraryNewest => _pick('Newest first', 'नई आदतें पहले', 'નવી આદતો પહેલાં');
  String get libraryCompletionRate => _pick('Completion rate', 'पूरा होने की दर', 'પૂર્ણતાનો દર');
  String get librarySort => _pick('Sort habits', 'आदतों का क्रम', 'આદતોનો ક્રમ');
  String get libraryCategory => _pick('Filter by category', 'श्रेणी से फ़िल्टर करें', 'શ્રેણીથી ફિલ્ટર કરો');
  String get libraryMoveUp => _pick('Move up', 'ऊपर ले जाएँ', 'ઉપર ખસેડો');
  String get libraryMoveDown => _pick('Move down', 'नीचे ले जाएँ', 'નીચે ખસેડો');
  String get libraryReorderDisabled => _pick('Clear filters and select Default order to rearrange habits.', 'आदतों का क्रम बदलने के लिए फ़िल्टर हटाएँ और सामान्य क्रम चुनें।', 'આદતોનો ક્રમ બદલવા ફિલ્ટર દૂર કરો અને મૂળ ક્રમ પસંદ કરો.');
  String libraryResults(int count) => _pick('$count ${count == 1 ? 'habit' : 'habits'}', '$count आदतें', '$count આદતો');
  String libraryPausedOn(String date) => _pick('Paused $date', '$date को रुकी', '$date ના રોજ થોભાવેલી');
  String libraryArchivedOn(String date) => _pick('Archived $date', '$date को संग्रहित', '$date ના રોજ સંગ્રહિત');
  String libraryActionsFor(String name) => _pick('Actions: $name', 'कार्रवाइयाँ: $name', 'ક્રિયાઓ: $name');
  String get libraryArchiveConfirm => _pick('Archive this habit?', 'यह आदत संग्रहित करें?', 'આ આદત સંગ્રહિત કરવી?');
  String get libraryNoProgress => _pick('No progress yet', 'अभी प्रगति नहीं', 'હજુ પ્રગતિ નથી');
  String get libraryHistoryUnavailable => _pick('Progress unavailable', 'प्रगति उपलब्ध नहीं है', 'પ્રગતિ ઉપલબ્ધ નથી');

  String get reorder => _pick('Reorder', 'क्रम बदलें', 'ક્રમ બદલો');
  String get paused => _pick('Paused', 'रुकी हुई', 'થોભાવેલી');
  String get archived => _pick('Archived', 'संग्रहीत', 'સંગ્રહિત');
  String get ended => _pick('Ended', 'समाप्त', 'સમાપ્ત');
  String get dragToChangeDashboardOrder => _pick(
        'Drag to change dashboard order',
        'क्रम बदलने के लिए खींचें',
        'ક્રમ બદલવા ખેંચો',
      );
  String habitsError(Object error) => _pick(
        'Could not load habits: $error',
        'आदतें लोड नहीं हुईं। $error',
        'આદતો લોડ ન થઈ. $error',
      );
  String get noPausedHabits => _pick('No paused habits', 'कोई रुकी हुई आदत नहीं', 'થોભાવેલી કોઈ આદત નથી');
  String get noArchivedHabits => _pick('No archived habits', 'संग्रह में कोई आदत नहीं', 'સંગ્રહમાં કોઈ આદત નથી');
  String get restore => _pick('Restore', 'वापस लाएँ', 'પાછી લાવો');
  String get noEndedHabits => _pick('No ended habits', 'कोई समाप्त आदत नहीं', 'કોઈ આદત સમાપ્ત થઈ નથી');
  String endedOn(String date) => _pick('Ended $date', '$date को समाप्त', '$date ના રોજ સમાપ્ત');

  // Challenges and time off
  String get badges => _pick('Badges', 'बैज', 'બૅજ');
  String get challenges => _pick('Challenges', 'चुनौतियाँ', 'પડકારો');
  String get timeOff => _pick('Time off', 'छुट्टी', 'રજા');
  String get couldNotLoadMilestones => _pick(
        'Could not load milestones.',
        'उपलब्धियाँ लोड नहीं हुईं।',
        'સિદ્ધિઓ લોડ ન થઈ.',
      );
  String badgeCount(int finished, int total) => _pick(
        '$finished of $total badges earned',
        '$total में से $finished बैज मिले',
        '$total માંથી $finished બૅજ મળ્યા',
      );
  String get badgeProgressHint => _pick(
        'Badges reflect your saved history. Editing a log can change your progress.',
        'बैज आपके सहेजे गए इतिहास पर आधारित हैं। प्रविष्टि बदलने से प्रगति बदल सकती है।',
        'બૅજ તમારા સાચવેલા ઇતિહાસ પર આધારિત છે. નોંધ બદલવાથી પ્રગતિ બદલાઈ શકે છે.',
      );
  String get earned => _pick('Earned', 'अर्जित', 'મેળવ્યું');
  String get challengeLengthPrompt => _pick(
        'How many days do you want to meet your goal?',
        'कितने दिन अपना लक्ष्य पूरा करना चाहते हैं?',
        'કેટલા દિવસ તમારું લક્ષ્ય પૂરું કરવા માંગો છો?',
      );
  String daysValue(int dayCount) => _pick('$dayCount days', '$dayCount दिन', '$dayCount દિવસ');
  String get challengeRules => _pick(
        'Starts today. The days can be separate. A freeze never adds a win.',
        'आज से शुरू। दिन लगातार होना ज़रूरी नहीं। सिलसिला सुरक्षित रखने से जीत नहीं जुड़ती।',
        'આજથી શરૂ. દિવસો સળંગ હોવા જરૂરી નથી. ક્રમ સુરક્ષિત રાખવાથી જીત ઉમેરાતી નથી.',
      );
  String get startChallenge => _pick('Start challenge', 'चुनौती शुरू करें', 'પડકાર શરૂ કરો');
  String get newChallenge => _pick('New challenge', 'नई चुनौती', 'નવો પડકાર');
  String get challengeNeedsHabit => _pick(
        'Add or resume a habit to start a challenge.',
        'चुनौती के लिए आदत जोड़ें या फिर शुरू करें।',
        'પડકાર માટે આદત ઉમેરો અથવા ફરી શરૂ કરો.',
      );
  String get challengeLimit => _pick(
        'One challenge per habit. Start another the day after finishing.',
        'हर आदत की एक चुनौती। पूरी होने के अगले दिन दूसरी शुरू करें।',
        'દરેક આદત માટે એક પડકાર. પૂરો થાય તેના બીજા દિવસે નવો શરૂ કરો.',
      );
  String get challengeHint => _pick(
        'Choose a habit and reach its goal on 3, 7, 14 or 30 days. There is no deadline.',
        'एक आदत चुनें और 3, 7, 14 या 30 दिन उसका लक्ष्य पूरा करें। कोई समय सीमा नहीं है।',
        'આદત પસંદ કરો અને 3, 7, 14 કે 30 દિવસ તેનું લક્ષ્ય પૂરું કરો. કોઈ સમયમર્યાદા નથી.',
      );
  String get cancelChallenge => _pick('Cancel challenge', 'चुनौती रद्द करें', 'પડકાર રદ કરો');
  String get cancelChallengeTitle => _pick('Cancel challenge?', 'चुनौती रद्द करें?', 'પડકાર રદ કરવો છે?');
  String get cancelChallengeInfo => _pick(
        'Your habit, streak and logs will stay intact.',
        'आदत, सिलसिला और प्रविष्टियाँ बनी रहेंगी।',
        'આદત, સળંગ ક્રમ અને નોંધો જળવાશે.',
      );
  String completedOn(String date) => _pick('Completed $date', '$date को पूरी हुई', '$date ના રોજ પૂરું થયું');
  String challengeProgress(int finished, int total) => _pick(
        '$finished of $total days met',
        '$total में से $finished दिन लक्ष्य पूरा',
        '$total માંથી $finished દિવસ લક્ષ્ય પૂરું',
      );
  String startedOn(String date) => _pick('Started $date', '$date से शुरू', '$date થી શરૂ');
  String get inactiveHabit => _pick(
        'This habit is currently inactive.',
        'यह आदत अभी सक्रिय नहीं है।',
        'આ આદત હાલ સક્રિય નથી.',
      );
  String get goBack => _pick('Go back', 'वापस जाएँ', 'પાછા જાઓ');
  String get saveFailed => _pick(
        'Could not save this change. Try again.',
        'बदलाव सहेजा नहीं गया। फिर कोशिश करें।',
        'ફેરફાર સચવાયો નથી. ફરી પ્રયાસ કરો.',
      );
  String get vacationDates => _pick('Vacation dates', 'छुट्टी की तारीखें', 'રજાની તારીખો');
  String get todayOnly => _pick('Today only', 'सिर्फ़ आज', 'ફક્ત આજે');
  String get daysFromToday => _pick('7 days from today', 'आज से 7 दिन', 'આજથી 7 દિવસ');
  String get chooseDates => _pick('Choose dates', 'तारीखें चुनें', 'તારીખો પસંદ કરો');
  String get chooseVacationDates => _pick(
        'Choose vacation dates',
        'छुट्टी की तारीखें चुनें',
        'રજાની તારીખો પસંદ કરો',
      );
  String get scheduleVacation => _pick('Schedule vacation?', 'छुट्टी तय करें?', 'રજા નક્કી કરવી છે?');
  String vacationConfirmation(String start, String end) => _pick(
        '$start – $end, including both dates. Habit reminders will resume automatically. Running '
        'timers stay active.',
        '$start से $end तक, दोनों दिन शामिल हैं। आदतों के रिमाइंडर अपने आप फिर शुरू होंगे। चालू '
        'टाइमर चलते रहेंगे।',
        '$start થી $end સુધી, બંને દિવસ સહિત. આદતોનાં રિમાઇન્ડર આપમેળે ફરી શરૂ થશે. ચાલુ ટાઇમર ચાલુ રહેશે.',
      );
  String freezeFor(String habitName) => _pick(
        'Freeze a day for $habitName',
        '$habitName का एक दिन सुरक्षित करें',
        '$habitName માટે એક દિવસ સુરક્ષિત કરો',
      );
  String get yesterday => _pick('Yesterday', 'कल', 'ગઈકાલે');
  String get chooseAnUnfinishedDay => _pick('Choose an unfinished day', 'अधूरा दिन चुनें', 'અધૂરો દિવસ પસંદ કરો');
  String get chooseAnotherDate => _pick('Choose another date', 'दूसरी तारीख चुनें', 'બીજી તારીખ પસંદ કરો');
  String get freezeEligibility => _pick(
        'Only unfinished, unprotected days are available. You can remove a freeze later.',
        'सिर्फ़ अधूरे और असुरक्षित दिन चुन सकते हैं। सुरक्षा बाद में हटा सकते हैं।',
        'માત્ર અધૂરા અને અસુરક્ષિત દિવસો પસંદ કરી શકો છો. સુરક્ષા પછીથી દૂર કરી શકશો.',
      );
  String get vacationMode => _pick('Vacation mode', 'छुट्टी मोड', 'રજા મોડ');
  String get vacationInfo => _pick(
        'Protect all habits and silence habit reminders. You can still log progress.',
        'सभी आदतों के सिलसिले सुरक्षित रखें और रिमाइंडर बंद करें। प्रगति फिर भी दर्ज कर सकते हैं।',
        'બધી આદતોના સળંગ ક્રમ સુરક્ષિત રાખો અને રિમાઇન્ડર બંધ કરો. તમે પ્રગતિ નોંધવાનું ચાલુ રાખી શકો છો.',
      );
  String get planVacation => _pick('Plan vacation', 'छुट्टी तय करें', 'રજા નક્કી કરો');
  String get endVacationToday => _pick('End vacation today?', 'छुट्टी आज खत्म करें?', 'રજા આજે પૂરી કરવી છે?');
  String get cancelVacation => _pick('Cancel vacation?', 'छुट्टी रद्द करें?', 'રજા રદ કરવી છે?');
  String get endVacationInfo => _pick(
        'Earlier days stay protected. Your regular schedule will resume.',
        'पिछले दिन सुरक्षित रहेंगे। आपका नियमित कार्यक्रम फिर शुरू होगा।',
        'અગાઉના દિવસો સુરક્ષિત રહેશે. તમારું નિયમિત સમયપત્રક ફરી શરૂ થશે.',
      );
  String get confirm => _pick('Confirm', 'पुष्टि करें', 'ખાતરી કરો');
  String get endVacation => _pick('End vacation', 'छुट्टी खत्म करें', 'રજા પૂરી કરો');
  String get cancelVacationLabel => _pick('Cancel vacation', 'छुट्टी रद्द करें', 'રજા રદ કરો');
  String get streakFreezes => _pick('Streak freezes', 'सिलसिले की सुरक्षा', 'સળંગ ક્રમની સુરક્ષા');
  String get freezeInfo => _pick(
        'Protect one day for one habit. A protected day can cover one missed goal without adding to '
        'your streak.',
        'एक आदत का एक दिन सुरक्षित रखें। लक्ष्य चूकने पर भी सिलसिला नहीं टूटेगा और उसमें कोई दिन नहीं जुड़ेगा।',
        'એક આદત માટે એક દિવસ સુરક્ષિત રાખો. લક્ષ્ય ચૂકી જશો તો પણ સળંગ ક્રમ તૂટશે નહીં કે એમાં દિવસ '
        'ઉમેરાશે નહીં.',
      );
  String get freezeNeedsHabit => _pick(
        'Add or resume a habit to freeze a day.',
        'दिन सुरक्षित रखने के लिए आदत जोड़ें या फिर शुरू करें।',
        'દિવસ સુરક્ષિત રાખવા આદત ઉમેરો કે ફરી શરૂ કરો.',
      );
  String get freezeADay => _pick('Freeze a day', 'दिन सुरक्षित करें', 'દિવસ સુરક્ષિત કરો');
  String get habit => _pick('Habit', 'आदत', 'આદત');
  String get removeFreeze => _pick('Remove freeze', 'सुरक्षा हटाएँ', 'સુરક્ષા દૂર કરો');
  String get removeFreezeLabel => _pick('Remove freeze?', 'सुरक्षा हटाएँ?', 'સુરક્ષા દૂર કરવી છે?');
  String get removeFreezeInfo => _pick(
        'The original log will determine your streak.',
        'मूल प्रविष्टि के आधार पर सिलसिला गिना जाएगा।',
        'મૂળ નોંધના આધારે સળંગ ક્રમ ગણાશે.',
      );
  String get remove => _pick('Remove', 'हटाएँ', 'દૂર કરો');

  // Journal
  String get journalTitle => _pick('Journal', 'डायरी', 'ડાયરી');
  String get journalTimeline => _pick('Timeline', 'समयरेखा', 'સમયરેખા');
  String get journalCalendar => _pick('Calendar', 'कैलेंडर', 'કૅલેન્ડર');
  String get journalWriteToday => _pick('Write today', 'आज लिखें', 'આજે લખો');
  String get journalChooseDate => _pick('Choose a date', 'तारीख़ चुनें', 'તારીખ પસંદ કરો');
  String get journalPinned => _pick('Pinned', 'पिन किए गए', 'પિન કરેલી');
  String get journalPinnedOnly => _pick('Pinned only', 'सिर्फ़ पिन किए गए', 'માત્ર પિન કરેલી');
  String get journalClearSearch => _pick('Clear search', 'खोज हटाएँ', 'શોધ સાફ કરો');
  String journalEntryCount(int count) => _pick('$count ${count == 1 ? 'entry' : 'entries'}', '$count प्रविष्टियाँ', '$count નોંધો');
  String journalThisMonth(int count) => _pick('$count this month', 'इस महीने $count', 'આ મહિને $count');
  String get journalEmpty => _pick('Start with a small reflection whenever you feel ready.', 'जब आप तैयार हों, एक छोटा विचार लिखकर शुरू करें।', 'જ્યારે તૈયાર હો ત્યારે નાનકડા ચિંતનથી શરૂઆત કરો.');
  String get journalNoPinned => _pick('No pinned entries yet.', 'अभी कोई पिन की गई प्रविष्टि नहीं है।', 'હજી કોઈ પિન કરેલી નોંધ નથી.');
  String get journalHasEntry => _pick('Has journal entry', 'डायरी प्रविष्टि है', 'ડાયરી નોંધ છે');
  String get journalNoEntry => _pick('No journal entry', 'डायरी प्रविष्टि नहीं है', 'ડાયરી નોંધ નથી');
  String get journalCalendarHint => _pick('Choose any available day to write or revisit an entry.', 'लिखने या पुरानी प्रविष्टि देखने के लिए उपलब्ध दिन चुनें।', 'લખવા અથવા જૂની નોંધ જોવા ઉપલબ્ધ દિવસ પસંદ કરો.');
  String get journalLoadFailed => _pick('Could not load your journal.', 'डायरी लोड नहीं हो सकी।', 'ડાયરી લોડ થઈ શકી નહીં.');
  String get journalEntryTitle => _pick('Journal entry', 'डायरी प्रविष्टि', 'ડાયરી નોંધ');
  String get journalWriteHint => _pick('Write whatever is on your mind…', 'मन में जो है, लिखें…', 'મનમાં જે છે તે લખો…');
  String get journalPrompts => _pick('Writing prompts', 'लिखने के संकेत', 'લખવાના સંકેતો');
  String get journalPromptWin => _pick('What went well today?', 'आज क्या अच्छा रहा?', 'આજે શું સારું થયું?');
  String get journalPromptGratitude => _pick('What am I grateful for?', 'मैं किसके लिए आभारी हूँ?', 'હું શેના માટે આભારી છું?');
  String get journalPromptLearn => _pick('What did I learn?', 'मैंने क्या सीखा?', 'હું શું શીખ્યો?');
  String get journalPromptTomorrow => _pick('One small step for tomorrow?', 'कल के लिए एक छोटा कदम?', 'આવતીકાલ માટે એક નાનું પગલું?');
  String journalWords(int count) => _pick('$count ${count == 1 ? 'word' : 'words'}', '$count शब्द', '$count શબ્દો');
  String get journalLimitReached => _pick('This entry has reached its writing limit.', 'यह प्रविष्टि लिखने की सीमा तक पहुँच गई है।', 'આ નોંધ લખવાની મર્યાદાએ પહોંચી છે.');
  String get journalUnsaved => _pick('Discard unsaved writing?', 'बिना सहेजा लेखन छोड़ दें?', 'ન સાચવેલું લખાણ છોડી દો?');
  String get journalUnsavedHint => _pick('Your previously saved entry will not change.', 'पहले सहेजी गई प्रविष्टि नहीं बदलेगी।', 'અગાઉ સાચવેલી નોંધ બદલાશે નહીં.');
  String get journalKeepWriting => _pick('Keep writing', 'लिखते रहें', 'લખવાનું ચાલુ રાખો');
  String get journalDelete => _pick('Delete this entry?', 'यह प्रविष्टि मिटाएँ?', 'આ નોંધ કાઢી નાખવી છે?');
  String get journalDeleteHint => _pick('Only this journal entry will be removed. Habit logs are unchanged.', 'केवल यह डायरी प्रविष्टि मिटेगी। आदत रिकॉर्ड नहीं बदलेंगे।', 'માત્ર આ ડાયરી નોંધ કાઢી નખાશે. આદત નોંધો બદલાશે નહીં.');
  String get journalChanged => _pick('Entry changed elsewhere', 'प्रविष्टि कहीं और बदल गई', 'નોંધ બીજે બદલાઈ છે');
  String get quickNoteConflict => _pick(
    'This note changed elsewhere. Your draft is still here. Copy it or cancel and reopen the note before saving again.',
    'यह नोट कहीं और बदल गया है। आपका मसौदा यहीं है। उसे कॉपी करें या रद्द करके नोट फिर खोलें।',
    'આ નોંધ બીજે બદલાઈ છે. તમારો ડ્રાફ્ટ અહીં જ છે. તેને કૉપી કરો અથવા રદ કરીને નોંધ ફરી ખોલો.',
  );
  String get journalChangedHint => _pick('The saved entry has changed. Reload it to avoid overwriting your writing, or keep your draft open.', 'सहेजी गई प्रविष्टि बदल गई है। उसे फिर लोड करें ताकि लेखन न मिटे, या अपना मसौदा खुला रखें।', 'સાચવેલી નોંધ બદલાઈ છે. લખાણ ન ભૂંસાય તે માટે ફરી લોડ કરો અથવા ડ્રાફ્ટ ખુલ્લો રાખો.');
  String get journalReload => _pick('Reload entry', 'प्रविष्टि फिर लोड करें', 'નોંધ ફરી લોડ કરો');
  String get journalOpen => _pick('Open in journal', 'डायरी में खोलें', 'ડાયરીમાં ખોલો');

  // Notes
  String get searchNotes => _pick('Search notes', 'नोट खोजें', 'નોંધો શોધો');
  String get emptyNotes => _pick(
        'No notes yet. Add one from the note button on Home.',
        'अभी कोई नोट नहीं है। होम पर नोट बटन से एक जोड़ें।',
        'હજી કોઈ નોંધ નથી. હોમ પર નોંધના બટનથી ઉમેરો.',
      );
  String get noNoteMatchesThat => _pick('No note matches that.', 'ऐसा कोई नोट नहीं मिला।', 'આવી કોઈ નોંધ મળી નથી.');
  String get unpin => _pick('Unpin', 'पिन हटाएँ', 'પિન દૂર કરો');
  String get pinToTheTop => _pick('Pin to the top', 'ऊपर पिन करें', 'ઉપર પિન કરો');

  // Privacy and automation
  String get logActionHint => _pick(
        'Adds one step to the habit (a tap)',
        'आदत में एक कदम जोड़ता है (एक टैप)',
        'આદતમાં એક પગલું ઉમેરે છે (એક ટૅપ)',
      );
  String get completeActionHint => _pick(
        'Marks the habit done for today',
        'आज की आदत को पूरा चिह्नित करता है',
        'આજની આદત પૂર્ણ ચિહ્નિત કરે છે',
      );
  String get startActionHint => _pick(
        'Starts the habit\'s timer',
        'आदत का टाइमर शुरू करता है',
        'આદતનું ટાઇમર શરૂ કરે છે',
      );
  String get stopActionHint => _pick(
        'Stops the timer and saves the time',
        'टाइमर रोककर समय सहेजता है',
        'ટાઇમર રોકીને સમય સાચવે છે',
      );
  String get screenLockRequired => _pick(
        'Set up a screen lock or fingerprint on your phone first, then try again.',
        'पहले फ़ोन पर स्क्रीन लॉक या फ़िंगरप्रिंट सेट करें, फिर कोशिश करें।',
        'પહેલાં ફોન પર સ્ક્રીન લૉક કે ફિંગરપ્રિન્ટ સેટ કરો, પછી ફરી પ્રયાસ કરો.',
      );
  String get turnOnTheEmberLock => _pick('Turn on the Ember Arc lock', 'Ember Arc लॉक चालू करें', 'Ember Arc લૉક ચાલુ કરો');
  String get turnOffTheEmberLock => _pick('Turn off the Ember Arc lock', 'Ember Arc लॉक बंद करें', 'Ember Arc લૉક બંધ કરો');
  String get appLock => _pick('App lock', 'ऐप लॉक', 'ઍપ લૉક');
  String get askBeforeOpeningEmber => _pick(
        'Ask before opening Ember Arc',
        'Ember Arc खोलने से पहले पहचान जाँचें',
        'Ember Arc ખોલતાં પહેલાં ઓળખ તપાસો',
      );
  String get unlockHint => _pick(
        'Uses your fingerprint, face or your phone\'s PIN, pattern or password.',
        'फ़िंगरप्रिंट, चेहरे या फ़ोन के पिन, पैटर्न या पासवर्ड का इस्तेमाल करता है।',
        'ફિંગરપ્રિન્ટ, ચહેરો અથવા ફોનનો પિન, પેટર્ન કે પાસવર્ડ વાપરે છે.',
      );
  String get quickSettingsTile => _pick('Quick settings tile', 'क्विक सेटिंग टाइल', 'ક્વિક સેટિંગ ટાઇલ');
  String get tileInstructions => _pick(
        'Swipe down twice, tap the pencil and drag "Ember Arc" into your tiles. Tapping it logs your next '
        'habit that is still to do, without opening the app.',
        'दो बार नीचे स्वाइप करें, पेंसिल पर टैप करें और “Ember Arc” को टाइलों में खींचें। उस पर टैप करने '
        'से ऐप खोले बिना अगली बाकी आदत दर्ज होगी।',
        'બે વાર નીચે સ્વાઇપ કરો, પેન્સિલ પર ટૅપ કરો અને “Ember Arc”ને ટાઇલોમાં ખેંચો. એના પર ટૅપ કરવાથી '
        'ઍપ ખોલ્યા વગર આગળની બાકી આદત નોંધાશે.',
      );
  String get automationAdvanced => _pick('Automation (advanced)', 'ऑटोमेशन (उन्नत)', 'ઑટોમેશન (અદ્યતન)');
  String get automationHint => _pick(
        'For apps like Tasker or MacroDroid',
        'Tasker या MacroDroid जैसे ऐप के लिए',
        'Tasker કે MacroDroid જેવી ઍપ માટે',
      );
  String get automationInstructions => _pick(
        'You can ignore this unless you use an automation app. Those apps can tell Ember Arc to log a '
        'habit, for example when you reach the gym. Send a broadcast with one of the actions below '
        'and a text extra named habit holding the habit\'s name. Tap an action to copy it.',
        'ऑटोमेशन ऐप इस्तेमाल नहीं करते तो इसे छोड़ दें। ये ऐप जिम पहुँचने जैसे मौकों पर Ember Arc में आदत '
        'दर्ज कर सकते हैं। नीचे की एक क्रिया के साथ ब्रॉडकास्ट भेजें। habit नाम के टेक्स्ट एक्स्ट्रा '
        'में आदत का नाम दें। क्रिया कॉपी करने के लिए उस पर टैप करें।',
        'ઑટોમેશન ઍપ વાપરતા ન હો તો આ છોડી દો. આવી ઍપ તમે જિમ પહોંચો ત્યારે Ember Arcમાં આદત નોંધી શકે છે. '
        'નીચેની એક ક્રિયા સાથે બ્રૉડકાસ્ટ મોકલો. habit નામના ટેક્સ્ટ એક્સ્ટ્રામાં આદતનું નામ આપો. '
        'ક્રિયા કૉપી કરવા તેના પર ટૅપ કરો.',
      );
  String get copied => _pick('Copied', 'कॉपी हुआ', 'કૉપી થયું');

  // Statistics
  String get activityHeatmap => _pick('Activity heatmap', 'गतिविधि का नक्शा', 'પ્રવૃત્તિનો નકશો');
  String heatmapDates(String start, String end) => _pick(
        '$start – $end · Tap a day for details',
        '$start – $end · विवरण के लिए दिन पर टैप करें',
        '$start – $end · વિગત માટે દિવસ પર ટૅપ કરો',
      );
  String get heatmapNoProgress => _pick('No progress', 'कोई प्रगति नहीं', 'કોઈ પ્રગતિ નથી');
  String get heatmapScaleHint => _pick(
        'Colour intensity shows relative activity in this view.',
        'रंग की गहराई इस दृश्य में सापेक्ष गतिविधि दिखाती है।',
        'રંગની ગાઢતા આ દૃશ્યમાં સાપેક્ષ પ્રવૃત્તિ બતાવે છે.',
      );
  String get noGoal => _pick('No goal', 'कोई लक्ष्य नहीं', 'લક્ષ્ય નથી');
  String get less => _pick('Less', 'कम', 'ઓછું');
  String get more => _pick('More', 'ज़्यादा', 'વધુ');
  String dailyProgress(int met, int partial) => _pick(
        '$met goals met, $partial partial',
        '$met लक्ष्य पूरे, $partial अधूरे',
        '$met લક્ષ્યો પૂરાં, $partial અધૂરાં',
      );
  String get previousDay => _pick('Previous day', 'पिछला दिन', 'અગાઉનો દિવસ');
  String get nextDay => _pick('Next day', 'अगला दिन', 'આગળનો દિવસ');
  String get noGoalsOnThisDay => _pick('No goals on this day', 'इस दिन कोई लक्ष्य नहीं', 'આ દિવસે કોઈ લક્ષ્ય નથી');
  String get goalMet => _pick('Goal met', 'लक्ष्य पूरा', 'લક્ષ્ય પૂરું');
  String get over => _pick('Over', 'सीमा पार', 'મર્યાદા વટાવી');
  String get stats => _pick('Stats', 'आँकड़े', 'આંકડા');
  String get habitInsights => _pick('Habit insights', 'आदत का विश्लेषण', 'આદતનું વિશ્લેષણ');
  String get currentStreak => _pick('Current streak', 'मौजूदा सिलसिला', 'હાલનો સળંગ ક્રમ');
  String get streakBestComparison => _pick(
        'Current streak compared with your best',
        'सबसे लंबे सिलसिले की तुलना में मौजूदा सिलसिला',
        'સૌથી લાંબા ક્રમની સરખામણીમાં હાલનો ક્રમ',
      );
  String get bestStreak => _pick('Best streak', 'सबसे लंबा सिलसिला', 'સૌથી લાંબો ક્રમ');
  String get totalDone => _pick('Total done', 'कुल बार पूरा', 'કુલ વાર પૂરું');
  String doneCount(int count) => _pick('$count done', '$count पूरे', '$count પૂરાં');
  String get dayLabel => _pick('1 day', '1 दिन', '1 દિવસ');
  String chartSummary(String completedDays, int total, int average) => _pick(
        '$completedDays done out of $total · average $average%',
        '$total में से $completedDays पूरे · औसत $average%',
        '$total માંથી $completedDays પૂરાં · સરેરાશ $average%',
      );
  String get quickCheckIn => _pick('Quick check-in', 'तुरंत आदत दर्ज करें', 'ઝટપટ આદત નોંધો');
  String get quickCheckShowCompleted => _pick('Show completed habits', 'पूरी हुई आदतें दिखाएँ', 'પૂર્ણ આદતો બતાવો');
  String get quickCheckCustom => _pick('Custom', 'अपनी मात्रा', 'પોતાની માત્રા');
  String get quickCheckFinishGoal => _pick('Finish goal', 'लक्ष्य पूरा करें', 'લક્ષ્ય પૂરું કરો');
  String get quickCheckReset => _pick('Reset amount', 'मात्रा रीसेट करें', 'માત્રા રીસેટ કરો');
  String get quickCheckInvalidAmount => _pick('Enter a valid amount.', 'मान्य मात्रा दर्ज करें।', 'માન્ય માત્રા દાખલ કરો.');
  String get quickCheckUnavailable => _pick('The habit has changed. Check its current progress.', 'आदत बदल गई है। इसकी वर्तमान प्रगति देखें।', 'આદત બદલાઈ છે. તેની હાલની પ્રગતિ જુઓ.');
  String get quickCheckUndoChanged => _pick('Progress changed since this check-in. Nothing was overwritten.', 'इस प्रविष्टि के बाद प्रगति बदल गई है। कोई डेटा नहीं बदला गया।', 'આ નોંધ પછી પ્રગતિ બદલાઈ છે. કોઈ ડેટા બદલાયો નથી.');
  String quickCheckUndone(String name) => _pick('$name: check-in undone', '$name: प्रविष्टि वापस ली गई', '$name: નોંધ પાછી લીધી');
  String get quickCheckHealthReadOnly => _pick('Synced from Health Connect.', 'Health Connect से सिंक किया गया।', 'Health Connectમાંથી સિંક થયું.');
  String get quickCheckTimerActive => _pick('A timer is active. Open it to save time.', 'टाइमर सक्रिय है। समय सहेजने के लिए उसे खोलें।', 'ટાઇમર સક્રિય છે. સમય સાચવવા તેને ખોલો.');
  String get dashboardCustomize => _pick('Customize dashboard', 'डैशबोर्ड अपने अनुसार बनाएँ', 'ડૅશબોર્ડ કસ્ટમાઇઝ કરો');
  String get dashboardRingGrid => _pick('Ring grid', 'घेरों वाली ग्रिड', 'વર્તુળોની ગ્રિડ');
  String get dashboardRingGridHint => _pick('The signature Ember Arc progress rings', 'Ember Arc के खास प्रगति घेरे', 'Ember Arcનાં ખાસ પ્રગતિ વર્તુળો');
  String get dashboardCompactList => _pick('Compact checklist', 'संक्षिप्त सूची', 'ટૂંકી ચેકલિસ્ટ');
  String get dashboardCompactListHint => _pick('See more habits in less space', 'कम जगह में ज़्यादा आदतें देखें', 'ઓછી જગ્યામાં વધુ આદતો જુઓ');
  String get dashboardDetailedCards => _pick('Detailed cards', 'विस्तृत कार्ड', 'વિગતવાર કાર્ડ');
  String get dashboardDetailedCardsHint => _pick('Larger progress bars, amounts and streaks', 'बड़े प्रगति बार, मात्राएँ और सिलसिले', 'મોટા પ્રગતિ બાર, માત્રા અને સળંગ નોંધ');
  String get dashboardDensity => _pick('Card density', 'कार्ड का आकार', 'કાર્ડનું કદ');
  String get dashboardComfortable => _pick('Comfortable', 'आरामदायक', 'આરામદાયક');
  String get dashboardCompactDensity => _pick('Compact', 'संक्षिप्त', 'ટૂંકું');
  String get dashboardSections => _pick('Dashboard sections', 'डैशबोर्ड के खंड', 'ડૅશબોર્ડના વિભાગો');
  String get dashboardShowSummary => _pick('Daily progress summary', 'दैनिक प्रगति सारांश', 'દૈનિક પ્રગતિનો સારાંશ');
  String get dashboardShowUpNext => _pick('Show Up Next', 'अगली आदतें दिखाएँ', 'આગળની આદતો બતાવો');
  String get dashboardShowUpNextHint => _pick('Quick logging and drag to reorder', 'जल्दी दर्ज करें और खींचकर क्रम बदलें', 'ઝડપથી નોંધો અને ખેંચીને ક્રમ બદલો');
  String get dashboardCollapseCompleted => _pick('Collapse completed habits', 'पूरी हुई आदतें समेटें', 'પૂર્ણ આદતો સંકોચો');
  String get dashboardCollapseCompletedHint => _pick('Keep finished goals in a separate expandable section', 'पूरे लक्ष्य अलग खुलने वाले खंड में रखें', 'પૂર્ણ લક્ષ્યો અલગ ખોલી શકાય તેવા વિભાગમાં રાખો');
  String get dashboardPinned => _pick('Pinned', 'पिन की गई', 'પિન કરેલી');
  String get dashboardPin => _pick('Pin to dashboard', 'डैशबोर्ड पर पिन करें', 'ડૅશબોર્ડ પર પિન કરો');
  String get dashboardUnpin => _pick('Unpin from dashboard', 'डैशबोर्ड से पिन हटाएँ', 'ડૅશબોર્ડ પરથી પિન દૂર કરો');
  String get dashboardPinHint => _pick('Hold a habit and tap the pin to keep it at the top.', 'आदत दबाकर रखें और ऊपर रखने के लिए पिन टैप करें।', 'આદત દબાવી રાખો અને ઉપર રાખવા પિન ટૅપ કરો.');
  String get dashboardResetDisplay => _pick('Reset display', 'दिखावट रीसेट करें', 'દેખાવ રીસેટ કરો');
  String get dashboardGroupHabits => _pick('Group habits', 'आदतों को समूह में दिखाएँ', 'આદતો જૂથમાં બતાવો');
  String get navigationProgress => _pick('Progress', 'प्रगति', 'પ્રગતિ');
  String get navigationSettings => _pick('Settings', 'सेटिंग्स', 'સેટિંગ્સ');
  String get navigationActive => _pick('Active', 'सक्रिय', 'સક્રિય');
  String get navigationEmptyHabits => _pick('No active habits yet', 'अभी कोई सक्रिय आदत नहीं है', 'હજુ કોઈ સક્રિય આદત નથી');
  String get settingsPersonalize => _pick('Personalization', 'व्यक्तिगत पसंद', 'વ્યક્તિગત પસંદગી');
  String get settingsDataPrivacy => _pick('Data & privacy', 'डेटा और निजता', 'ડેટા અને ગોપનીયતા');
  String get settingsHelp => _pick('Help & about', 'मदद और जानकारी', 'મદદ અને માહિતી');
  String get settingsSearch => _pick('Search settings', 'सेटिंग्स खोजें', 'સેટિંગ્સ શોધો');
  String get settingsClearSearch => _pick('Clear search', 'खोज मिटाएँ', 'શોધ સાફ કરો');
  String get settingsNoResults => _pick('No matching settings', 'कोई मेल खाती सेटिंग नहीं', 'મેળ ખાતી સેટિંગ્સ નથી');
  String get settingsThemes => _pick('Themes', 'थीम', 'થીમ');
  String get settingsSearchThemes => _pick('Find a theme', 'थीम खोजें', 'થીમ શોધો');
  String get settingsNoThemes => _pick('No matching themes', 'कोई मेल खाती थीम नहीं', 'મેળ ખાતી થીમ નથી');
  String get settingsLockEnabled => _pick('App lock enabled', 'ऐप लॉक चालू है', 'ઍપ લૉક ચાલુ છે');
  String get settingsChooseLanguage => _pick('Choose language', 'भाषा चुनें', 'ભાષા પસંદ કરો');
  String get settingsDayStart => _pick('Day start', 'दिन शुरू होने का समय', 'દિવસ શરૂ થવાનો સમય');
  String get settingsSelectedTheme => _pick('Selected theme', 'चुनी हुई थीम', 'પસંદ કરેલી થીમ');
  String get navigationAppearanceHint => _pick('Themes, language, motion and day start', 'थीम, भाषा, एनिमेशन और दिन की शुरुआत', 'થીમ, ભાષા, એનિમેશન અને દિવસની શરૂઆત');
  String get navigationBackupHint => _pick('Local files and CSV history', 'स्थानीय फ़ाइलें और CSV इतिहास', 'સ્થાનિક ફાઇલો અને CSV ઇતિહાસ');
  String get navigationPrivacyHint => _pick('App lock, Quick Settings and automation', 'ऐप लॉक, क्विक सेटिंग्स और ऑटोमेशन', 'ઍપ લૉક, ક્વિક સેટિંગ્સ અને ઑટોમેશન');
  String get navigationAboutHint => _pick('Version, privacy policy and source code', 'संस्करण, निजता नीति और सोर्स कोड', 'વર્ઝન, ગોપનીયતા નીતિ અને સોર્સ કોડ');
  String get progressPerDay => _pick('Progress per day', 'रोज़ की प्रगति', 'રોજની પ્રગતિ');
  String yearSummary(String dayCount) => _pick(
        '$dayCount done in the last 12 months',
        'पिछले 12 महीनों में $dayCount पूरे',
        'છેલ્લા 12 મહિનામાં $dayCount પૂરા',
      );
  String get daysDonePerMonth => _pick(
        'Days done per month',
        'हर महीने पूरे किए गए दिन',
        'દર મહિને પૂરા કરેલા દિવસો',
      );
  String get weekLabel => _pick('Week', 'हफ़्ता', 'અઠવાડિયું');
  String get monthLabel => _pick('Month', 'महीना', 'મહિનો');
  String get yearLabel => _pick('Year', 'साल', 'વર્ષ');
  String get chartInteractionHint => _pick(
        'Touch or drag across the bars for details.',
        'विवरण के लिए बार छुएँ या उँगली खिसकाएँ।',
        'વિગત માટે પટ્ટીને સ્પર્શો કે આંગળી ફેરવો.',
      );

  // Insights
  String get allHabits => _pick('All habits', 'सभी आदतें', 'બધી આદતો');
  String get categories => _pick('Categories', 'श्रेणियाँ', 'શ્રેણીઓ');
  String get habits => _pick('Habits', 'आदतें', 'આદતો');
  String get howInsightsWork => _pick('How insights work', 'विश्लेषण कैसे होता है', 'વિશ્લેષણ કેવી રીતે થાય છે');
  String get insightsHelp => _pick(
        'A habit can meet its daily goal once per day. Partial logs add colour to the heatmap. '
        'Staying within a limit counts, including days with no time used. The brightest shade marks '
        'the most progress in the selected view.\n\nEach day uses the goal and schedule in effect '
        'then. For flexible schedules, each day you log counts toward activity. Weekly and monthly '
        'streaks still use their own quotas.\n\nThe view excludes paused and archived habits. Ended '
        'habits count through their final day. A dash means there were no eligible goals for that '
        'period.',
        'आदत का दैनिक लक्ष्य दिन में एक बार पूरा होता है। अधूरी प्रगति भी नक्शे में रंग भरती है। सीमा '
        'के अंदर रहना भी सफलता है, भले ही समय इस्तेमाल न किया हो। सबसे गहरा रंग सबसे ज़्यादा प्रगति '
        'दिखाता है।\n\nहर दिन उसी समय का लक्ष्य और कार्यक्रम लागू होता है। लचीले कार्यक्रम में हर '
        'दर्ज दिन गिना जाता है। साप्ताहिक और मासिक सिलसिले अपने तय लक्ष्य से गिने जाते हैं।\n\nरुकी '
        'और संग्रहीत आदतें इसमें नहीं दिखतीं। समाप्त आदतें आखिरी दिन तक गिनी जाती हैं। डैश का मतलब है '
        'कि उस अवधि में कोई लागू लक्ष्य नहीं था।',
        'આદતનું દૈનિક લક્ષ્ય દિવસમાં એક વાર પૂરું થાય છે. અધૂરી પ્રગતિ પણ નકશામાં રંગ ઉમેરે છે. સમય '
        'વાપર્યો ન હોય તો પણ મર્યાદામાં રહેવું સફળતા ગણાય છે. સૌથી ઘેરો રંગ સૌથી વધુ પ્રગતિ બતાવે '
        'છે.\n\nદરેક દિવસે તે વખતનું લક્ષ્ય અને સમયપત્રક લાગુ પડે છે. લવચીક સમયપત્રકમાં દરેક નોંધેલો '
        'દિવસ ગણાય છે. સાપ્તાહિક અને માસિક ક્રમ તેમનાં નક્કી કરેલાં લક્ષ્યો પ્રમાણે ગણાય '
        'છે.\n\nથોભાવેલી અને સંગ્રહિત આદતો અહીં દેખાતી નથી. સમાપ્ત થયેલી આદતો છેલ્લા દિવસ સુધી ગણાય '
        'છે. આડી લીટીનો અર્થ એ છે કે તે સમયમાં લાગુ પડતું લક્ષ્ય નહોતું.',
      );
  String get couldNotLoadHabitHistory => _pick(
        'Could not load habit history.',
        'आदत का इतिहास लोड नहीं हुआ।',
        'આદતનો ઇતિહાસ લોડ ન થયો.',
      );
  String get emptyInsights => _pick(
        'No habits in this period. Insights appear once a habit starts.',
        'इस अवधि में कोई आदत नहीं। आदत शुरू होने पर विश्लेषण दिखेगा।',
        'આ સમયગાળામાં કોઈ આદત નથી. આદત શરૂ થાય ત્યારે વિશ્લેષણ દેખાશે.',
      );
  String get showAllHabits => _pick('Show all habits', 'सभी आदतें दिखाएँ', 'બધી આદતો બતાવો');
  String get noEarlierGoalsToCompare => _pick(
        'No earlier goals to compare',
        'तुलना के लिए पुराने लक्ष्य नहीं हैं',
        'સરખામણી માટે અગાઉનાં લક્ષ્યો નથી',
      );
  String get noGoalsInTheLastDays => _pick(
        'No goals in the last 7 days',
        'पिछले 7 दिनों में कोई लक्ष्य नहीं',
        'છેલ્લા 7 દિવસમાં કોઈ લક્ષ્ય નથી',
      );
  String get sameNumberOfGoalsMet => _pick(
        'Same number of goals met',
        'उतने ही लक्ष्य पूरे हुए',
        'એટલાં જ લક્ષ્યો પૂરાં થયાં',
      );
  String get weeklyComparison => _pick('Weekly comparison', 'साप्ताहिक तुलना', 'સાપ્તાહિક સરખામણી');
  String get weekComparison => _pick(
        'Last 7 vs prior 7',
        'पिछले 7 बनाम उससे पहले के 7 दिन',
        'છેલ્લા 7 અને અગાઉના 7 દિવસ',
      );
  String get goalsMet => _pick('Goals met', 'पूरे लक्ष्य', 'પૂરાં લક્ષ્યો');
  String get partialGoals => _pick('Partial goals', 'अधूरे लक्ष्य', 'અધૂરાં લક્ષ્યો');
  String get daysWithProgress => _pick('Days with progress', 'प्रगति वाले दिन', 'પ્રગતિવાળા દિવસો');
  String get timeLogged => _pick('Time logged', 'दर्ज समय', 'નોંધેલો સમય');
  String get totalLogged => _pick('Total logged', 'कुल दर्ज', 'કુલ નોંધ્યું');
  String totalWithUnit(String unit) => _pick('Total ($unit)', 'कुल ($unit)', 'કુલ ($unit)');
  String get byHabit => _pick('By habit', 'आदत के अनुसार', 'આદત પ્રમાણે');
  String get goalComparison => _pick(
        'Days meeting the goal · Previous 7 → Latest 7',
        'लक्ष्य पूरे होने के दिन · पिछले 7 → नए 7',
        'લક્ષ્ય પૂરું થયેલા દિવસો · અગાઉના 7 → છેલ્લા 7',
      );
  String get lastDays => _pick('Last 7 days', 'पिछले 7 दिन', 'છેલ્લા 7 દિવસ');
  String sessionOf(int current, int total) => _pick(
        'Session $current of $total',
        '$total में से सत्र $current',
        '$total માંથી સત્ર $current',
      );
  String overLimit(String duration) => _pick(
        'Over the limit by $duration',
        'सीमा से $duration ज़्यादा',
        'મર્યાદા કરતાં $duration વધુ',
      );
  String timeRemaining(String left, String total) => _pick(
        '$left left of $total',
        '$total में से $left बाकी',
        '$total માંથી $left બાકી',
      );
  String overGoal(String duration) => _pick(
        'Goal reached · +$duration over',
        'लक्ष्य पूरा · $duration ज़्यादा',
        'લક્ષ્ય પૂરું · $duration વધુ',
      );
  String get goalReached => _pick('Goal reached', 'लक्ष्य पूरा', 'લક્ષ્ય પૂરું');
  String sessionProgress(String elapsed, String total) => _pick(
        '$elapsed of $total',
        '$total में से $elapsed',
        '$total માંથી $elapsed',
      );
  String goalTime(String duration) => _pick('Goal $duration', 'लक्ष्य $duration', 'લક્ષ્ય $duration');
  String timeLoggedAlready(String duration) => _pick(
        '$duration already logged',
        '$duration पहले से दर्ज',
        '$duration પહેલેથી નોંધ્યું',
      );

  // Timers
  String get timerFocusMode => _pick('Focus mode', 'एकाग्रता मोड', 'એકાગ્રતા મોડ');
  String get exitTimerFocus => _pick('Exit focus mode', 'एकाग्रता मोड से बाहर निकलें', 'એકાગ્રતા મોડમાંથી બહાર નીકળો');
  String get timerElapsed => _pick('Elapsed time', 'बीता समय', 'વીતેલો સમય');
  String get timerReady => _pick('Ready to start', 'शुरू करने के लिए तैयार', 'શરૂ કરવા તૈયાર');
  String get timerPaused => _pick('Timer paused', 'टाइमर रुका है', 'ટાઇમર થોભ્યો છે');
  String get timerPausedHint => _pick(
        'Take a break. Paused time is not counted.',
        'थोड़ा आराम करें। रुके हुए समय की गिनती नहीं होती।',
        'થોડો આરામ કરો. થોભેલો સમય ગણાતો નથી.',
      );
  String get timerSaveToLog => _pick(
        'Save time to add this session to your habit history.',
        'इस सत्र को आदत के इतिहास में जोड़ने के लिए समय सहेजें।',
        'આ સત્રને આદતના ઇતિહાસમાં ઉમેરવા માટે સમય સાચવો.',
      );
  String get timerLimitReached => _pick('Limit reached', 'सीमा पूरी हुई', 'મર્યાદા પહોંચી');
  String timerSessionsCompleted(int completed, int count) => _pick(
        '$completed of $count sessions completed',
        '$count में से $completed सत्र पूरे',
        '$count માંથી $completed સત્રો પૂરાં',
      );
  String get timerActionFailed => _pick(
        'Could not update the timer. Check its current state and try again.',
        'टाइमर अपडेट नहीं हुआ। उसकी मौजूदा स्थिति देखें और फिर कोशिश करें।',
        'ટાઇમર અપડેટ ન થયો. તેની હાલની સ્થિતિ તપાસો અને ફરી પ્રયાસ કરો.',
      );
  String get start => _pick('Start', 'शुरू करें', 'શરૂ કરો');
  String get saveAVeryLongSession => _pick(
        'Save a very long session?',
        'इतना लंबा सत्र सहेजें?',
        'આટલું લાંબું સત્ર સાચવવું છે?',
      );
  String longSessionMessage(String duration) => _pick(
        'This timer has run for $duration. Save all of it?',
        'टाइमर $duration से चल रहा है। पूरा समय सहेजें?',
        'ટાઇમર $duration થી ચાલી રહ્યું છે. બધો સમય સાચવવો છે?',
      );
  String timeSaved(String habitName, String duration) => _pick(
        '$habitName: $duration saved',
        '$habitName के लिए $duration सहेजा',
        '$habitName માટે $duration સાચવ્યું',
      );
  String get nothingToSaveYet => _pick(
        'Nothing to save yet',
        'अभी सहेजने के लिए कुछ नहीं',
        'હજી સાચવવા માટે કશું નથી',
      );
  String get saveTime => _pick('Save time', 'समय सहेजें', 'સમય સાચવો');
  String get discard => _pick('Discard', 'छोड़ दें', 'છોડી દો');

  // Widget cards
  String get jan => _pick('Jan', 'जन॰', 'જાન્યુ');
  String get feb => _pick('Feb', 'फ़र॰', 'ફેબ્રુ');
  String get mar => _pick('Mar', 'मार्च', 'માર્ચ');
  String get apr => _pick('Apr', 'अप्रैल', 'એપ્રિલ');
  String get may => _pick('May', 'मई', 'મે');
  String get jun => _pick('Jun', 'जून', 'જૂન');
  String get jul => _pick('Jul', 'जुल॰', 'જુલાઈ');
  String get aug => _pick('Aug', 'अग॰', 'ઑગ');
  String get sep => _pick('Sep', 'सित॰', 'સપ્ટે');
  String get oct => _pick('Oct', 'अक्तू॰', 'ઑક્ટો');
  String get nov => _pick('Nov', 'नव॰', 'નવે');
  String get dec => _pick('Dec', 'दिस॰', 'ડિસે');
  String timeUsed(String duration) => _pick('$duration used', '$duration इस्तेमाल हुआ', '$duration વપરાયું');
  String minutesProgress(int elapsed, int target) => _pick(
        '$elapsed/$target min',
        '$elapsed/$target मिनट',
        '$elapsed/$target મિનિટ',
      );
  String get todayHeading => _pick('TODAY', 'आज', 'આજે');
  String timeHabit(String habitName) => _pick('Time $habitName', '$habitName का समय मापें', '$habitName નો સમય માપો');
  String logHabit(String habitName) => _pick('Log $habitName', '$habitName दर्ज करें', '$habitName નોંધો');
  String startsOn(String date) => _pick('Starts $date', 'शुरुआत $date', 'શરૂઆત $date');

  // Welcome, about, privacy and accessibility
  String welcomeStep(int step, int total) => _pick(
        'Step $step of $total',
        '$total में से चरण $step',
        '$totalમાંથી પગલું $step',
      );
  String get welcomePrivateTitle => _pick(
        'Private by design',
        'निजता का ख़याल',
        'ગોપનીયતાનું ધ્યાન',
      );
  String get welcomePrivateInfo => _pick(
        'No account needed. Your habit log is stored on your device.',
        'किसी खाते की ज़रूरत नहीं। आपकी आदतों का रिकॉर्ड आपके फ़ोन पर रहता है।',
        'ખાતાની જરૂર નથી. તમારી આદતોની નોંધ તમારા ફોનમાં સચવાય છે.',
      );
  String get welcomeDemoTitle => _pick(
        'Try a check-in',
        'एक आदत दर्ज करके देखें',
        'એક આદત નોંધી જુઓ',
      );
  String get welcomeDemoInfo => _pick(
        'Tap the practice ring to complete it, then tap again to undo. This example saves nothing.',
        'अभ्यास के घेरे को पूरा करने के लिए टैप करें, फिर वापस लेने के लिए दोबारा टैप करें। यह उदाहरण कुछ भी सहेजता नहीं है।',
        'અભ્યાસનું વર્તુળ પૂર્ણ કરવા ટૅપ કરો, પછી પાછું લેવા ફરી ટૅપ કરો. આ ઉદાહરણ કંઈ સાચવતું નથી.',
      );
  String get welcomeDemoTap => _pick(
        'Tap to complete',
        'पूरा करने के लिए टैप करें',
        'પૂર્ણ કરવા ટૅપ કરો',
      );
  String get welcomeDemoUndo => _pick(
        'Completed · Tap to undo',
        'पूरा हुआ · वापस लेने के लिए टैप करें',
        'પૂર્ણ થયું · પાછું લેવા ટૅપ કરો',
      );
  String get welcomeStarterTitle => _pick(
        'Start with one habit',
        'एक आदत से शुरू करें',
        'એક આદતથી શરૂઆત કરો',
      );
  String get welcomeStarterInfo => _pick(
        'Choose a starting point. You can change every detail before you save.',
        'शुरुआत के लिए एक आदत चुनें। सहेजने से पहले हर जानकारी बदल सकते हैं।',
        'શરૂઆત માટે એક આદત પસંદ કરો. સાચવતાં પહેલાં દરેક વિગત બદલી શકો છો.',
      );
  String get welcomeCustomHabit => _pick(
        'Create my own habit',
        'अपनी आदत बनाएँ',
        'મારી પોતાની આદત બનાવો',
      );
  String get welcomeToEmber => _pick(
        'Welcome to Ember Arc',
        'Ember Arc में आपका स्वागत है',
        'Ember Arcમાં આપનું સ્વાગત છે',
      );
  String get welcomeIntro => _pick(
        'Build a little progress each day. Your habits stay under your control.',
        'हर दिन थोड़ा आगे बढ़ें। अपनी आदतों का नियंत्रण आपके हाथ में है।',
        'દરરોજ થોડી પ્રગતિ કરો. તમારી આદતોનો કાબૂ તમારા હાથમાં છે.',
      );
  String get welcomeLog => _pick(
        'Log with a tap',
        'टैप करके दर्ज करें',
        'ટૅપ કરીને નોંધો',
      );
  String get welcomeLogInfo => _pick(
        'Tap a habit ring to check in. Hold it for details, timers or history.',
        'दर्ज करने के लिए आदत के घेरे पर टैप करें। जानकारी, टाइमर या इतिहास के लिए दबाकर रखें।',
        'નોંધવા માટે આદતના વર્તુળ પર ટૅપ કરો. વિગતો, ટાઇમર કે ઇતિહાસ માટે દબાવી રાખો.',
      );
  String get welcomeStreaks => _pick(
        'Keep your streak going',
        'लगातार आगे बढ़ें',
        'સળંગ પ્રગતિ જાળવો',
      );
  String get welcomeStreaksInfo => _pick(
        'Choose a schedule and see your progress in streaks and charts.',
        'समय-सारणी चुनें और सिलसिले व चार्ट में प्रगति देखें।',
        'સમયપત્રક પસંદ કરો અને સળંગ દિવસો તથા ચાર્ટમાં પ્રગતિ જુઓ.',
      );
  String get welcomeReminders => _pick(
        'Reminders on your terms',
        'आपकी पसंद के रिमाइंडर',
        'તમારી પસંદગીના રિમાઇન્ડર',
      );
  String get welcomeRemindersInfo => _pick(
        'Turn on reminders when creating a habit. You can change them any time.',
        'आदत बनाते समय रिमाइंडर चालू करें। उन्हें कभी भी बदल सकते हैं।',
        'આદત બનાવતી વખતે રિમાઇન્ડર ચાલુ કરો. તેમને ગમે ત્યારે બદલી શકો છો.',
      );
  String get createFirstHabit => _pick(
        'Create my first habit',
        'मेरी पहली आदत बनाएँ',
        'મારી પહેલી આદત બનાવો',
      );
  String get skipWelcome => _pick(
        'Skip for now',
        'अभी छोड़ें',
        'હમણાં છોડો',
      );
  String get aboutEmber => _pick(
        'About Ember Arc',
        'Ember Arc के बारे में',
        'Ember Arc વિશે',
      );
  String get aboutDescription => _pick(
        'A private, open-source habit and streak tracker.',
        'आदतों और सिलसिलों के लिए निजी, ओपन सोर्स ट्रैकर।',
        'આદતો અને સળંગ પ્રગતિ માટે ખાનગી, ઓપન સોર્સ ટ્રૅકર.',
      );
  String get sourceCode => _pick(
        'Source code on GitHub',
        'GitHub पर स्रोत कोड',
        'GitHub પર સોર્સ કોડ',
      );
  String get reportProblem => _pick(
        'Report a problem',
        'समस्या की सूचना दें',
        'સમસ્યાની જાણ કરો',
      );
  String get reportProblemHint => _pick(
        'Avoid sharing personal or health information in public issues.',
        'सार्वजनिक इश्यू में निजी या स्वास्थ्य जानकारी साझा न करें।',
        'જાહેર ઇશ્યૂમાં અંગત કે આરોગ્યની માહિતી શેર ન કરો.',
      );
  String get openSourceLicenses => _pick(
        'Open-source licenses',
        'ओपन सोर्स लाइसेंस',
        'ઓપન સોર્સ લાઇસન્સ',
      );
  String get loadingVersion => _pick(
        'Reading version…',
        'संस्करण पढ़ रहे हैं…',
        'વર્ઝન વાંચી રહ્યા છીએ…',
      );
  String get versionUnavailable => _pick(
        'Version unavailable',
        'संस्करण उपलब्ध नहीं',
        'વર્ઝન ઉપલબ્ધ નથી',
      );
  String get privacyPolicy => _pick(
        'Privacy policy',
        'निजता नीति',
        'ગોપનીયતા નીતિ',
      );
  String get policyIntro => _pick(
        'Ember Arc does not require an account and has no advertising, app usage telemetry or Ember Arc-operated server.',
        'Ember Arc के लिए खाता ज़रूरी नहीं है। इसमें विज्ञापन, ऐप के उपयोग की निगरानी या Ember Arc का सर्वर नहीं है।',
        'Ember Arc માટે ખાતાની જરૂર નથી. તેમાં જાહેરાત, એપ વપરાશની દેખરેખ કે Ember Arcનું સર્વર નથી.',
      );
  String get policyLocalTitle => _pick(
        'Local data',
        'स्थानीय डेटा',
        'સ્થાનિક ડેટા',
      );
  String get policyLocal => _pick(
        'Habits, daily logs, goals, notes and settings are stored on your device. Ember Arc uses them to show progress and schedule reminders. Ember Arc does not send that information to its developer.',
        'आदतें, दैनिक रिकॉर्ड, लक्ष्य, नोट और सेटिंग आपके डिवाइस पर रहते हैं। Ember Arc उनसे प्रगति दिखाता है और रिमाइंडर तय करता है। यह जानकारी डेवलपर को नहीं भेजी जाती।',
        'આદતો, દૈનિક નોંધો, લક્ષ્યો, નોંધો અને સેટિંગ્સ તમારા ઉપકરણ પર રહે છે. Ember Arc તેનો ઉપયોગ પ્રગતિ બતાવવા અને રિમાઇન્ડર ગોઠવવા કરે છે. તે માહિતી ડેવલપરને મોકલતું નથી.',
      );
  String get policyHealthTitle => _pick(
        'Optional Health Connect',
        'वैकल्पिक Health Connect',
        'વૈકલ્પિક Health Connect',
      );
  String get policyHealth => _pick(
        'If you choose a health-linked habit and grant access, Ember Arc reads steps, exercise or sleep to update that habit. If you enable water syncing, Ember Arc writes the water you log to Health Connect. These features are optional. Revoke access in Health Connect settings; existing habit logs remain in Ember Arc until you remove them.',
        'स्वास्थ्य से जुड़ी आदत चुनकर अनुमति देने पर Ember Arc उसे अपडेट करने के लिए कदम, व्यायाम या नींद पढ़ता है। पानी सिंक चालू करने पर दर्ज पानी Health Connect में लिखा जाता है। ये सुविधाएँ वैकल्पिक हैं। Health Connect की सेटिंग में अनुमति वापस लें; पुराने रिकॉर्ड हटाने तक Ember Arc में रहेंगे।',
        'આરોગ્ય સાથે જોડાયેલી આદત પસંદ કરીને પરવાનગી આપો ત્યારે Ember Arc તે આદતને અપડેટ કરવા પગલાં, કસરત કે ઊંઘ વાંચે છે. પાણી સિંક ચાલુ કરો તો નોંધેલું પાણી Health Connectમાં લખે છે. આ સુવિધાઓ વૈકલ્પિક છે. Health Connect સેટિંગ્સમાં પરવાનગી પાછી ખેંચો. જૂની આદતની નોંધો કાઢો ત્યાં સુધી Ember Arcમાં રહેશે.',
      );
  String get policyExportTitle => _pick(
        'Backups and sharing',
        'बैकअप और साझा करना',
        'બૅકઅપ અને શેરિંગ',
      );
  String get policyExport => _pick(
        'You decide where to save or share JSON backups, CSV exports and progress card images. Progress cards contain only the previewed summary; habit names are optional. These files can contain personal information and are not encrypted by Ember Arc. Protect them and delete unwanted copies separately. Android backup or device transfer may also depend on your system settings.',
        'JSON बैकअप, CSV फ़ाइल और प्रगति कार्ड कहाँ सहेजने या भेजने हैं, यह आप तय करते हैं। कार्ड में केवल दिखाई देने वाला सारांश होता है; आदत का नाम वैकल्पिक है। इनमें निजी जानकारी हो सकती है और Ember Arc इन्हें एन्क्रिप्ट नहीं करता। इन्हें सुरक्षित रखें और अनचाही प्रतियाँ अलग से हटाएँ। Android बैकअप या डिवाइस ट्रांसफ़र भी सिस्टम सेटिंग पर निर्भर हो सकता है।',
        'JSON બૅકઅપ, CSV ફાઇલો અને પ્રગતિ કાર્ડ ક્યાં સાચવવા કે શેર કરવા તે તમે નક્કી કરો છો. કાર્ડમાં ફક્ત દેખાતો સારાંશ છે; આદતનું નામ વૈકલ્પિક છે. તેમાં અંગત માહિતી હોઈ શકે છે અને Ember Arc તેને એન્ક્રિપ્ટ કરતું નથી. તેને સુરક્ષિત રાખો અને બિનજરૂરી નકલો અલગથી કાઢો. Android બૅકઅપ કે ઉપકરણ ટ્રાન્સફર પણ સિસ્ટમ સેટિંગ્સ પર આધારિત હોઈ શકે છે.',
      );
  String get policyDeviceTitle => _pick(
        'Device access',
        'डिवाइस की पहुँच',
        'ઉપકરણની ઍક્સેસ',
      );
  String get policyDevice => _pick(
        'Notification and alarm access support reminders. App lock uses Android authentication and does not encrypt the database. Habit names may appear in notifications, home-screen widgets and shortcuts. Links you open use your chosen external app.',
        'सूचना और अलार्म की अनुमति रिमाइंडर के लिए है। ऐप लॉक Android की पहचान जाँच का उपयोग करता है और डेटाबेस एन्क्रिप्ट नहीं करता। आदतों के नाम सूचनाओं, होम स्क्रीन विजेट और शॉर्टकट में दिख सकते हैं। लिंक चुने गए बाहरी ऐप में खुलते हैं।',
        'સૂચના અને અલાર્મની પરવાનગી રિમાઇન્ડર માટે છે. એપ લૉક Android ઓળખ ચકાસણીનો ઉપયોગ કરે છે અને ડેટાબેઝ એન્ક્રિપ્ટ કરતું નથી. આદતનાં નામ સૂચના, હોમ સ્ક્રીન વિજેટ અને શૉર્ટકટમાં દેખાઈ શકે છે. લિંક પસંદ કરેલી બાહ્ય એપમાં ખૂલે છે.',
      );
  String get policyDeleteTitle => _pick(
        'Manage or remove your data',
        'अपना डेटा प्रबंधित या हटाएँ',
        'તમારો ડેટા સંભાળો કે કાઢો',
      );
  String get policyDelete => _pick(
        'Delete habits and notes inside Ember Arc, or clear its app storage in Android settings to remove local data. Manually exported files, system backups and data written to Health Connect are managed separately. Review permissions in Android settings.',
        'Ember Arc में आदतें और नोट हटाएँ या Android सेटिंग में ऐप स्टोरेज साफ़ करके स्थानीय डेटा हटाएँ। निर्यात की गई फ़ाइलें, सिस्टम बैकअप और Health Connect में लिखा डेटा अलग से प्रबंधित होता है। Android सेटिंग में अनुमतियाँ देखें।',
        'Ember Arcમાં આદતો અને નોંધો કાઢો અથવા Android સેટિંગ્સમાં એપ સ્ટોરેજ સાફ કરીને સ્થાનિક ડેટા કાઢો. એક્સપોર્ટ કરેલી ફાઇલો, સિસ્ટમ બૅકઅપ અને Health Connectમાં લખેલો ડેટા અલગથી સંભાળો. Android સેટિંગ્સમાં પરવાનગીઓ તપાસો.',
      );
  String get policyContactTitle => _pick(
        'Questions',
        'प्रश्न',
        'પ્રશ્નો',
      );
  String get policyContact => _pick(
        'For privacy questions, use the project’s public issue tracker. Do not post habit logs, health data or backup files.',
        'निजता संबंधी सवालों के लिए प्रोजेक्ट के सार्वजनिक इश्यू ट्रैकर का उपयोग करें। आदतों के रिकॉर्ड, स्वास्थ्य डेटा या बैकअप फ़ाइलें पोस्ट न करें।',
        'ગોપનીયતા અંગે પ્રશ્નો માટે પ્રોજેક્ટના જાહેર ઇશ્યૂ ટ્રૅકરનો ઉપયોગ કરો. આદતની નોંધો, આરોગ્ય ડેટા કે બૅકઅપ ફાઇલો પોસ્ટ ન કરો.',
      );
  String get loadingHabits => _pick(
        'Loading your habits…',
        'आपकी आदतें लोड हो रही हैं…',
        'તમારી આદતો લોડ થઈ રહી છે…',
      );
  String get habitsLoadFailed => _pick(
        'Could not load your habits.',
        'आपकी आदतें लोड नहीं हो सकीं।',
        'તમારી આદતો લોડ થઈ શકી નથી.',
      );
  String get retryLoadHint => _pick(
        'Try loading them again. Retrying does not clear saved data.',
        'फिर से लोड करके देखें। दोबारा कोशिश करने से सहेजा डेटा नहीं मिटता।',
        'ફરી લોડ કરીને જુઓ. ફરી પ્રયાસ કરવાથી સાચવેલો ડેટા ભૂંસાતો નથી.',
      );
  String get tryAgain => _pick(
        'Try again',
        'फिर कोशिश करें',
        'ફરી પ્રયાસ કરો',
      );
  String get habitRingHint => _pick(
        'Tap to log. Touch and hold for details.',
        'दर्ज करने के लिए टैप करें। जानकारी के लिए दबाकर रखें।',
        'નોંધવા ટૅપ કરો. વિગતો માટે દબાવી રાખો.',
      );
  String get habitListExpanded => _pick('Expanded', 'सूची खुली है', 'યાદી ખુલ્લી છે');
  String get habitListCollapsed => _pick('Collapsed', 'सूची बंद है', 'યાદી બંધ છે');
  String get habitDetailsAction => _pick('Habit details', 'आदत की जानकारी', 'આદતની વિગતો');
  String get streakRiskLabel => _pick('Streak at risk', 'सिलसिला टूट सकता है', 'સળંગ નોંધ તૂટી શકે છે');
  String get refreshHabitHealth => _pick('Refresh from Health Connect', 'Health Connect से अपडेट करें', 'Health Connectમાંથી અપડેટ કરો');
  String addHabitProgress(int step, String unit) => _pick(
        'Add $step${unit.isEmpty ? '' : ' $unit'}',
        '$step${unit.isEmpty ? '' : ' $unit'} जोड़ें',
        '$step${unit.isEmpty ? '' : ' $unit'} ઉમેરો',
      );
  String installedVersion(String version) => _pick('Version $version', 'संस्करण $version', 'વર્ઝન $version');
  String habitProgress(int percent, String streak) => _pick('$percent% · Streak $streak', '$percent% · सिलसिला $streak', '$percent% · સળંગ $streak');

  // Advanced local analytics
  String get weeklyOverview => _pick(
        'Overview',
        'सारांश',
        'સારાંશ',
      );
  String get advancedAnalytics => _pick(
        'Analytics',
        'विश्लेषण',
        'વિશ્લેષણ',
      );
  String get analysisRange => _pick(
        'Date range',
        'तारीख़ की सीमा',
        'તારીખની મર્યાદા',
      );
  String get analysisCustom => _pick(
        'Custom range',
        'अपनी तारीख़ें',
        'પસંદગીની તારીખો',
      );
  String get analysisRangeLimit => _pick(
        'Choose a range of at most 3,660 days.',
        'अधिकतम 3,660 दिनों की सीमा चुनें।',
        'વધુમાં વધુ 3,660 દિવસની મર્યાદા પસંદ કરો.',
      );
  String get analysisConsistency => _pick(
        'Consistency score',
        'नियमितता स्कोर',
        'નિયમિતતા સ્કોર',
      );
  String get analysisScoreHint => _pick(
        'The percentage of finished schedule periods in which you met the goal.',
        'समाप्त समय-अवधियों में लक्ष्य पूरा करने का प्रतिशत।',
        'પૂરા થયેલા સમયગાળામાં લક્ષ્ય હાંસલ કર્યાની ટકાવારી.',
      );
  String get analysisClosedHint => _pick(
        'Today and unfinished schedule periods are left out.',
        'आज और अधूरी निर्धारित अवधियाँ शामिल नहीं हैं।',
        'આજનો દિવસ અને અધૂરા સમયગાળા ગણાતા નથી.',
      );
  String get analysisNoPeriods => _pick(
        'No finished periods in this range yet.',
        'इस सीमा में अभी कोई निर्धारित अवधि पूरी नहीं हुई।',
        'આ મર્યાદામાં હજી કોઈ સમયગાળો પૂરો થયો નથી.',
      );
  String get analysisMet => _pick(
        'Completed periods',
        'पूरी अवधियाँ',
        'પૂરા સમયગાળા',
      );
  String get analysisPartial => _pick(
        'Partially completed',
        'आंशिक रूप से पूरी',
        'અંશતઃ પૂરા',
      );
  String get analysisMissed => _pick(
        'Missed periods',
        'छूटी अवधियाँ',
        'છૂટેલા સમયગાળા',
      );
  String get analysisTrend => _pick(
        'Performance trend',
        'प्रगति का रुझान',
        'પ્રગતિનું વલણ',
      );
  String get analysisPrevious => _pick(
        'Previous range',
        'पिछली सीमा',
        'અગાઉની મર્યાદા',
      );
  String get analysisCurrent => _pick(
        'Selected range',
        'चुनी सीमा',
        'પસંદ કરેલી મર્યાદા',
      );
  String get analysisNoComparison => _pick(
        'No comparable periods yet.',
        'अभी तुलना योग्य अवधियाँ नहीं हैं।',
        'હજી સરખામણી કરી શકાય તેવા સમયગાળા નથી.',
      );
  String get analysisSteady => _pick(
        'No change in consistency',
        'नियमितता में बदलाव नहीं',
        'નિયમિતતામાં ફેરફાર નથી',
      );
  String get analysisTrendHint => _pick(
        'Comparison uses habits with finished periods in both date ranges.',
        'तुलना में केवल दोनों तारीख़ सीमाओं में पूरी हुई अवधि वाली आदतें शामिल हैं।',
        'સરખામણીમાં બંને તારીખની મર્યાદામાં પૂરા સમયગાળા ધરાવતી આદતો ગણાય છે.',
      );
  String get analysisWeekdays => _pick(
        'Weekday performance',
        'हफ़्ते के दिनों का प्रदर्शन',
        'અઠવાડિયાના દિવસોનું પ્રદર્શન',
      );
  String get analysisWeekdayHint => _pick(
        'Daily and fixed-weekday habits only. Flexible quotas have no weekday deadline.',
        'केवल दैनिक और तय वार वाली आदतें। लचीले लक्ष्यों की किसी ख़ास दिन की समय-सीमा नहीं होती।',
        'માત્ર દૈનિક અને નક્કી કરેલા વારની આદતો. લવચીક લક્ષ્યો માટે કોઈ ખાસ વારની સમયમર્યાદા નથી.',
      );
  String get analysisNoBestDay => _pick(
        'At least two scored periods and one success on a weekday are needed to identify a strongest day.',
        'सबसे अच्छा वार जानने के लिए उस वार में कम से कम दो गिनी गई अवधियाँ और एक सफलता चाहिए।',
        'સૌથી સારો વાર જાણવા તે વારે ઓછામાં ઓછા બે ગણાયેલા સમયગાળા અને એક સફળતા જરૂરી છે.',
      );
  String get analysisMonthly => _pick(
        'Monthly reports',
        'मासिक रिपोर्ट',
        'માસિક અહેવાલ',
      );
  String get analysisMonthHint => _pick(
        'Schedule periods count in the month when they finish.',
        'निर्धारित अवधियाँ समाप्त होने वाले महीने में गिनी जाती हैं।',
        'સમયગાળો જે મહિનામાં પૂરો થાય તેમાં ગણાય છે.',
      );
  String get analysisByCategory => _pick(
        'By category',
        'श्रेणी के अनुसार',
        'શ્રેણી પ્રમાણે',
      );
  String get analysisPersonal => _pick(
        'Personal insights',
        'निजी सुझाव',
        'વ્યક્તિગત સૂચનો',
      );
  String get analysisMoreHistory => _pick(
        'Log a few finished schedule periods to see a suggestion based on your history.',
        'अपने इतिहास पर आधारित सुझाव के लिए कुछ निर्धारित अवधियों को दर्ज करें।',
        'તમારા ઇતિહાસ પરથી સૂચન મેળવવા થોડા પૂરા સમયગાળા નોંધો.',
      );
  String get analysisImprovingTip => _pick(
        'Your consistency has improved. Keep the routine that is working for you.',
        'आपकी नियमितता बढ़ी है। जो दिनचर्या काम कर रही है, उसे जारी रखें।',
        'તમારી નિયમિતતા વધી છે. અનુકૂળ દિનચર્યા જાળવો.',
      );
  String get analysisDecliningTip => _pick(
        'Consistency has dropped. Consider adjusting reminder times or reviewing your schedule.',
        'नियमितता घटी है। रिमाइंडर का समय या अपना कार्यक्रम बदलने पर विचार करें।',
        'નિયમિતતા ઘટી છે. રિમાઇન્ડરનો સમય કે સમયપત્રક અંગે વિચાર કરો.',
      );
  String get analysisPartialTip => _pick(
        'Some periods had progress but missed the goal. Consider setting a reminder to check in before the period ends.',
        'कुछ अवधियों में प्रगति हुई लेकिन लक्ष्य बाकी रहा। अवधि खत्म होने से पहले याद दिलाने वाला रिमाइंडर लगाने पर विचार करें।',
        'અમુક સમયગાળામાં પ્રગતિ થઈ પણ લક્ષ્ય બાકી રહ્યું. સમયગાળો પૂરો થાય પહેલાં નોંધવા રિમાઇન્ડર ગોઠવવાનો વિચાર કરો.',
      );
  String get analysisReviewTip => _pick(
        'Many goals were missed. Review whether your schedule is realistic for your routine.',
        'कई लक्ष्य छूटे हैं। देखें कि आपका कार्यक्रम आपकी दिनचर्या के अनुकूल है या नहीं।',
        'ઘણાં લક્ષ્યો ચૂકી ગયા. તમારું સમયપત્રક તમારી દિનચર્યા માટે યોગ્ય છે કે નહીં તે જુઓ.',
      );
  String get analysisSteadyTip => _pick(
        'Keep checking in consistently and review your monthly pattern as more history builds up.',
        'नियमित रूप से दर्ज करते रहें और अधिक इतिहास बनने पर मासिक पैटर्न देखें।',
        'નિયમિત નોંધ કરતા રહો અને વધુ ઇતિહાસ બને ત્યારે માસિક પેટર્ન જુવો.',
      );
  String get analysisNoHabit => _pick(
        'No matching habits in these dates.',
        'इन तारीख़ों में मेल खाती कोई आदत नहीं।',
        'આ તારીખોમાં મેળ ખાતી કોઈ આદત નથી.',
      );
  String get analysisHelp => _pick(
        'Analytics scores only whole, closed schedule periods inside the chosen dates and habit lifetime. A weekly or monthly quota counts once when its required number of days is met. Each day uses its saved target. Periods interrupted by schedule changes or covered by protected days are omitted when relevant. The current pause or archive date ends a habit\'s active history; earlier pause intervals are unavailable. Today\'s open periods are excluded. The comparison uses the preceding date range of the same length and habits with scores in both ranges. Tips are computed from local history.',
        'विश्लेषण चुनी तारीख़ों और आदत की सक्रिय अवधि के भीतर केवल पूरी तरह समाप्त निर्धारित अवधियों को गिनता है। साप्ताहिक या मासिक लक्ष्य ज़रूरी दिनों के पूरा होने पर एक बार गिना जाता है। हर दिन उसका सहेजा लक्ष्य लागू होता है। कार्यक्रम बदलने से टूटी या सुरक्षित दिनों से माफ़ हुई अवधियाँ जहाँ लागू हो छोड़ दी जाती हैं। अभी की रोक या संग्रह की तारीख़ पर सक्रिय इतिहास समाप्त होता है; पुरानी रोक की अवधियाँ उपलब्ध नहीं हैं। आज की खुली अवधियाँ नहीं गिनी जातीं। तुलना पिछली उतनी ही लंबी तारीख़ सीमा और दोनों में स्कोर वाली आदतों से होती है। सुझाव स्थानीय इतिहास से बनते हैं।',
        'વિશ્લેષણ પસંદ કરેલી તારીખો અને આદતના સક્રિય સમયની અંદર માત્ર સંપૂર્ણ બંધ સમયગાળા ગણે છે. સાપ્તાહિક કે માસિક લક્ષ્ય જરૂરી દિવસો પૂરા થાય ત્યારે એક વાર ગણાય છે. દરેક દિવસે તેનો સંગ્રહિત લક્ષ્ય લાગુ પડે છે. સમયપત્રક બદલાવાથી તૂટેલા કે સુરક્ષિત દિવસોથી માફ થયેલા સમયગાળા જ્યાં લાગુ પડે ત્યાં છોડાય છે. હાલની વિરામ કે સંગ્રહની તારીખ સક્રિય ઇતિહાસનો અંત છે; જૂના વિરામના સમયગાળા ઉપલબ્ધ નથી. આજના ખુલ્લા સમયગાળા ગણાતા નથી. સરખામણી અગાઉની સમાન લંબાઈની તારીખ મર્યાદા અને બંનેમાં સ્કોર ધરાવતી આદતો સાથે થાય છે. સૂચનો સ્થાનિક ઇતિહાસ પરથી બને છે.',
      );
  String analysisDays(int days) => _pick('$days days', '$days दिन', '$days દિવસ');
  String analysisCompleted(int done, int total) => _pick('$done of $total completed', '$total में से $done पूरे', '$total માંથી $done પૂરાં');
  String analysisPoints(int points) => points >= 0
      ? _pick('+$points percentage points', '+$points प्रतिशत अंक', '+$points ટકાવારી પોઇન્ટ')
      : _pick('$points percentage points', '$points प्रतिशत अंक', '$points ટકાવારી પોઇન્ટ');
  String analysisBestDays(String days) => _pick('Strongest: $days', 'सबसे अच्छा: $days', 'સૌથી સારું: $days');
  String analysisMonthCounts(int completed, int partial, int missed) => _pick(
        '$completed completed · $partial partial · $missed missed',
        '$completed पूरे · $partial आंशिक · $missed छूटे',
        '$completed પૂરાં · $partial અંશતઃ · $missed છૂટેલાં',
      );
  // Habit calendar and read-only day review
  String get calendarPreviousMonth => _pick('Previous month', 'पिछला महीना', 'અગાઉનો મહિનો');
  String get calendarNextMonth => _pick('Next month', 'अगला महीना', 'આગળનો મહિનો');
  String get calendarLatestMonth => _pick('Latest month', 'नवीनतम महीना', 'તાજેતરનો મહિનો');
  String get calendarListView => _pick('List view', 'सूची दृश्य', 'યાદી દૃશ્ય');
  String get calendarReviewDays => _pick('Review days', 'दिनों की समीक्षा', 'દિવસો તપાસો');
  String get calendarReviewHint => _pick('Tap a day to review without changing your log.', 'रिकॉर्ड बदले बिना दिन देखने के लिए टैप करें।', 'નોંધ બદલ્યા વિના દિવસ જોવા ટેપ કરો.');
  String get calendarQuickLogHint => _pick('Tap to log or reset. Hold a day to review.', 'दर्ज करने या रीसेट करने के लिए टैप करें। दिन देखने के लिए दबाए रखें।', 'નોંધવા અથવા રીસેટ કરવા ટેપ કરો. દિવસ જોવા દબાવી રાખો.');
  String get calendarReadOnlyHint => _pick('Review only · your history stays unchanged.', 'केवल समीक्षा · आपका रिकॉर्ड नहीं बदलता।', 'માત્ર સમીક્ષા · તમારી નોંધ બદલાતી નથી.');
  String get calendarPartial => _pick('Partial', 'आंशिक', 'અંશતઃ');
  String get calendarMissed => _pick('Missed', 'छूटा', 'ચૂકી ગયા');
  String get calendarNoLog => _pick('No log', 'कोई रिकॉर्ड नहीं', 'કોઈ નોંધ નથી');
  String get calendarBeforeStart => _pick('Before the habit started', 'आदत शुरू होने से पहले', 'આદત શરૂ થઈ તે પહેલાં');
  String get calendarAfterEnd => _pick('After the habit ended', 'आदत खत्म होने के बाद', 'આદત પૂરી થઈ તે પછી');
  String get calendarFuture => _pick('Future day', 'आने वाला दिन', 'આવનારો દિવસ');
  String get calendarUnavailableHint => _pick('Faded dates are unavailable', 'फीकी तारीख़ें उपलब्ध नहीं हैं', 'ઝાંખી તારીખો ઉપલબ્ધ નથી');
  String get habitDetailLogTime => _pick('Log time', 'समय दर्ज करें', 'સમય નોંધો');
  String get calendarLogged => _pick('Logged on this day', 'इस दिन दर्ज किया', 'આ દિવસે નોંધ્યું');
  String get calendarGoalThatDay => _pick('Goal on this day', 'इस दिन का लक्ष्य', 'આ દિવસનું લક્ષ્ય');
  String get calendarDailyLimit => _pick('Limit on this day', 'इस दिन की सीमा', 'આ દિવસની મર્યાદા');
  String calendarPartialCount(int count) => _pick('$count partial', '$count आंशिक', '$count અંશતઃ');
  String calendarMissedCount(int count) => _pick('$count missed', '$count छूटे', '$count ચૂકેલા');
  String calendarProtectedCount(int count) => _pick('$count protected', '$count सुरक्षित', '$count સુરક્ષિત');
  String calendarWithinCount(int count) => _pick('$count within limit', '$count सीमा में', '$count મર્યાદામાં');
  String calendarOverCount(int count) => _pick('$count over limit', '$count सीमा पार', '$count મર્યાદાથી વધુ');

  // Home-screen widget cards
  String get widgetLast30Days => _pick('Last 30 days', 'पिछले 30 दिन', 'છેલ્લા 30 દિવસ');
  String get widgetTapToLog => _pick('Tap to log', 'दर्ज करने के लिए टैप करें', 'નોંધવા ટેપ કરો');
  String get widgetOpenHabit => _pick('Open app', 'ऐप खोलें', 'ઍપ ખોલો');
  String get widgetHabitGrid => _pick('My habits', 'मेरी आदतें', 'મારી આદતો');

}

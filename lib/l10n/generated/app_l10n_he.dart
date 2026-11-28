// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Hebrew (`he`).
class AppL10nHe extends AppL10n {
  AppL10nHe([String locale = 'he']) : super(locale);

  @override
  String get appTitle => 'ZT Doctor';

  @override
  String get settingsTooltip => 'הגדרות';

  @override
  String get introTitleComputer => 'למה המחשב הזה לא מתנהג כמו שצריך?';

  @override
  String get introTitlePhone => 'למה הטלפון הזה לא מתנהג כמו שצריך?';

  @override
  String get introBody =>
      'Doctor קורא איך המכשיר הזה מוגדר ומה מצבו. הוא מציג מה נראה לא תקין, למה, ומה אפשר לעשות. הוא רק קורא: שום דבר לא משתנה.';

  @override
  String get introChecksComputer =>
      'הוא בודק גישה מרחוק, הדפסה, רשת, שירותים ואת המערכת.';

  @override
  String get introChecksPhone => 'הוא בודק את הרשת, האחסון, המערכת והסוללה.';

  @override
  String get introInternetOn =>
      'בדיקת האינטרנט מחפשת שם אחד ופותחת שני חיבורים. לא נשלח מידע. אפשר לכבות אותה בהגדרות.';

  @override
  String get introInternetOff =>
      'בדיקת האינטרנט כבויה. שום דבר לא יוצא מהמכשיר.';

  @override
  String get runCheck => 'הרצת הבדיקה';

  @override
  String get runAgain => 'הרצה חוזרת';

  @override
  String get readingComputer => 'קורא את המחשב…';

  @override
  String get readingPhone => 'קורא את הטלפון…';

  @override
  String get readingHint => 'זה לוקח עד דקה.';

  @override
  String readFailed(String error) {
    return 'לא ניתן היה להריץ את הבדיקה: $error';
  }

  @override
  String get tryAgain => 'ניסיון חוזר';

  @override
  String get notSupported => 'ZT Doctor עדיין לא יודע לבדוק מכשיר מהסוג הזה.';

  @override
  String checkedAt(String time) {
    return 'נבדק בשעה $time';
  }

  @override
  String get sectionLook => 'כדאי להתחיל מאלה';

  @override
  String get sectionInfo => 'כדאי לדעת';

  @override
  String get sectionFine => 'נבדק ותקין';

  @override
  String get pickFinding =>
      'בחירה בשורה מהרשימה מציגה מה Doctor ראה ומה לעשות.';

  @override
  String get copyEvidence => 'העתקה';

  @override
  String get copied => 'הועתק';

  @override
  String get saveReport => 'שמירת דוח';

  @override
  String get shareReport => 'שיתוף דוח';

  @override
  String get saveTitle => 'שמירת הדוח';

  @override
  String get formatHtml => 'דף אינטרנט';

  @override
  String get formatHtmlHint => 'לקריאה, להדפסה או לשליחה למישהו';

  @override
  String get formatJson => 'JSON';

  @override
  String get formatJsonHint => 'לכלים אחרים';

  @override
  String get withoutNames => 'בלי שמות';

  @override
  String get withoutNamesHint =>
      'שמות המכשיר, המשתמש והמדפסות מוחלפים. הכתובות נשארות, כי מי שעוזר צריך אותן.';

  @override
  String get save => 'שמירה';

  @override
  String get share => 'שיתוף';

  @override
  String get cancel => 'ביטול';

  @override
  String savedTo(String path) {
    return 'נשמר ב-$path';
  }

  @override
  String get open => 'פתיחה';

  @override
  String saveFailed(String error) {
    return 'לא ניתן היה לשמור את הדוח: $error';
  }

  @override
  String get internetTest => 'בדיקת אינטרנט';

  @override
  String get internetTestHint =>
      'מחפשת את השם zerotrust.bz, ואז פותחת וסוגרת חיבור אחד אל zerotrust.bz וחיבור אחד אל 9.9.9.9. לא נשלח מידע. במחשב היא שולחת גם פינג אחד אל הנתב ברשת שלך. כשהיא כבויה, בדיקה לא שולחת שום דבר.';

  @override
  String get whatDoctorReads => 'מה Doctor קורא';

  @override
  String get whatDoctorReadsHint => 'כל הבדיקות, ועל מה כל אחת מסתכלת';

  @override
  String get readsIntro =>
      'Doctor רק קורא. הוא לא משנה אף הגדרה, לא עוצר אף שירות ולא כותב שום דבר מלבד הדוחות שנשמרים ביוזמתך. מה שהוא קורא נשאר במכשיר הזה.';

  @override
  String get readsUpdates =>
      'מלבד הבדיקה: כשפותחים את ההגדרות, האפליקציה שואלת את GitHub אם יצאה גרסה חדשה של ZT Doctor. \"בדיקת עדכונים\" בהגדרות מכבה את זה.';

  @override
  String get readsRights =>
      'חלק מהבדיקות דורשות הרשאות מנהל. בלעדיהן הדוח מציין אילו חלקים חסרים.';

  @override
  String get readsRemoteWindows =>
      'האם שולחן העבודה המרוחק מופעל והאם מדיניות מכבה אותו, הפורט שלו, אימות ברמת הרשת (NLA), שירות Remote Desktop, האם יש תוכנה שמאזינה בפורט, כללי חומת האש של Windows לפורט הזה, והודעות רישוי מ-7 הימים האחרונים.';

  @override
  String get readsPrintingWindows =>
      'שירות Print Spooler, המדפסות עם המצב, הפורט ומנהל ההתקן שלהן, העבודות שממתינות, ושגיאות שירות ההדפסה מ-7 הימים האחרונים.';

  @override
  String get readsNetworkWindows =>
      'המתאמים המחוברים והכתובות שלהם, השער והאם הוא עונה לפינג, שרתי ה-DNS, סוג הרשת (ציבורית, פרטית או דומיין) והפרוקסי של המערכת.';

  @override
  String get readsServicesWindows =>
      'שירותים שמוגדרים לעלות אוטומטית ולא פועלים, עם קודי היציאה שלהם, ושגיאות של Service Control Manager מ-7 הימים האחרונים.';

  @override
  String get readsSystemWindows =>
      'גרסת Windows, כמה זמן המחשב פועל, המקום הפנוי בכל דיסק, הזיכרון הפנוי, והאם ממתינה הפעלה מחדש.';

  @override
  String get readsRemoteLinux =>
      'האם שרת SSH ו-xrdp מותקנים, מופעלים ופועלים, באילו פורטים מאזינים, והאם חומת אש (ufw או firewalld) פועלת.';

  @override
  String get readsPrintingLinux =>
      'שירות CUPS, המדפסות והמצב שלהן, מדפסת ברירת המחדל והעבודות שממתינות.';

  @override
  String get readsNetworkLinux =>
      'המתאמים המחוברים והכתובות שלהם, השער והאם הוא עונה לפינג, שרתי ה-DNS והפרוקסי שמוגדר להפעלה הזו.';

  @override
  String get readsServicesLinux => 'שירותי systemd שנמצאים במצב failed.';

  @override
  String get readsSystemLinux =>
      'שם המערכת והקרנל, כמה זמן המחשב פועל, המקום הפנוי בכל דיסק, הזיכרון הפנוי, והאם ממתינה הפעלה מחדש.';

  @override
  String get readsNetworkAndroid =>
      'הרשת הפעילה והאם אנדרואיד מצא בה אינטרנט, דפי כניסה, DNS פרטי, VPN, עוצמת ה-Wi-Fi, מצב טיסה וחוסך הנתונים.';

  @override
  String get readsSystemAndroid =>
      'גרסת אנדרואיד, תאריך עדכון האבטחה, האחסון הפנוי, הזיכרון, כמה זמן הטלפון פועל, והאם השעון מכוון אוטומטית.';

  @override
  String get readsBatteryAndroid =>
      'טעינה, תקינות, טמפרטורה, מחזורי טעינה וחיסכון בסוללה.';
}

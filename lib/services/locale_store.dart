import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleStore extends ChangeNotifier {
  static const _key = 'helpdesk_language_v4';
  String languageCode = 'ar';
  bool get isArabic => languageCode == 'ar';
  Future<void> load() async { final p=await SharedPreferences.getInstance(); languageCode=p.getString(_key)??'ar'; notifyListeners(); }
  Future<void> setLanguage(String value) async { if(value!='ar'&&value!='en') return; languageCode=value; final p=await SharedPreferences.getInstance(); await p.setString(_key,value); notifyListeners(); }
}

class L10n {
  L10n(this.lang); final String lang;
  static const _v = <String, Map<String,String>>{
    'ar': {
      'app':'مركز الدعم','subtitle':'إدارة تذاكر Helpdesk','login':'تسجيل الدخول إلى Helpdesk','email':'البريد الإلكتروني','password':'كلمة المرور','signIn':'دخول','language':'اللغة','arabic':'العربية','english':'English','logout':'تسجيل الخروج','assets':'إدارة الأصول','users':'إدارة المستخدمين','newTicket':'تذكرة جديدة','tickets':'التذاكر','open':'مفتوحة','progress':'قيد المعالجة','resolved':'تم الحل','closed':'مغلقة','total':'الإجمالي','searchTickets':'البحث في التذاكر','cancelFilter':'إلغاء التصفية','noTickets':'لا توجد تذاكر مطابقة','roleUser':'مستخدم','roleTechnician':'فني','roleEngineer':'مهندس','roleAdmin':'مدير','newUser':'مستخدم جديد','newAsset':'إضافة أصل','available':'متاح','assigned':'مُسلّم','repair':'صيانة','retired':'مستبعد','searchAssets':'Asset ID / Serial / Model / User'
    },
    'en': {
      'app':'Helpdesk Center','subtitle':'Helpdesk Ticket Management','login':'Sign in to Helpdesk','email':'Email','password':'Password','signIn':'Sign In','language':'Language','arabic':'العربية','english':'English','logout':'Sign Out','assets':'Asset Management','users':'User Management','newTicket':'New Ticket','tickets':'Tickets','open':'Open','progress':'In Progress','resolved':'Resolved','closed':'Closed','total':'Total','searchTickets':'Search tickets','cancelFilter':'Clear filter','noTickets':'No matching tickets','roleUser':'User','roleTechnician':'Technician','roleEngineer':'Engineer','roleAdmin':'Admin','newUser':'New User','newAsset':'Add Asset','available':'Available','assigned':'Assigned','repair':'Repair','retired':'Retired','searchAssets':'Asset ID / Serial / Model / User'
    }
  };
  String t(String key)=>_v[lang]?[key]??_v['en']?[key]??key;
}



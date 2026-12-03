import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_store.dart';
import 'services/asset_store.dart';
import 'services/locale_store.dart';
import 'services/ticket_store.dart';

Future<void> main() async {
WidgetsFlutterBinding.ensureInitialized();

await Firebase.initializeApp(
options:DefaultFirebaseOptions.currentPlatform,
);

final tickets=TicketStore();
final auth=AuthStore();
final assets=AssetStore();
final locale=LocaleStore();

await Future.wait([
tickets.load(),
auth.load(),
assets.load(),
locale.load(),
]);

runApp(
HelpdeskApp(
tickets:tickets,
auth:auth,
assets:assets,
locale:locale,
),
);
}

class HelpdeskApp extends StatefulWidget {
const HelpdeskApp({
super.key,
required this.tickets,
required this.auth,
required this.assets,
required this.locale,
});

final TicketStore tickets;
final AuthStore auth;
final AssetStore assets;
final LocaleStore locale;

@override
State<HelpdeskApp> createState()=>_HelpdeskAppState();
}

class _HelpdeskAppState extends State<HelpdeskApp> {
String? _syncedUserId;

@override
void initState(){
super.initState();
widget.auth.addListener(_onAuthChanged);
widget.locale.addListener(_refresh);
_syncForCurrentUser();
}

void _onAuthChanged(){
_syncForCurrentUser();
_refresh();
}

void _refresh(){
if(mounted){
setState((){});
}
}

void _syncForCurrentUser(){
final uid=widget.auth.currentUser?.id;

if(uid==_syncedUserId){
return;
}

_syncedUserId=uid;

if(uid==null){
unawaited(widget.tickets.stopSync());
}else{
unawaited(widget.tickets.startSync());
}
}

@override
void dispose(){
widget.auth.removeListener(_onAuthChanged);
widget.locale.removeListener(_refresh);
super.dispose();
}

@override
Widget build(BuildContext context){
const seed=Color(0xFF006B5F);

return MaterialApp(
debugShowCheckedModeBanner:false,
title:widget.locale.isArabic
?'مركز الدعم'
:'Helpdesk Center',

locale:Locale(widget.locale.languageCode),

builder:(context,child)=>Directionality(
textDirection:widget.locale.isArabic
?TextDirection.rtl
:TextDirection.ltr,
child:child!,
),

theme:ThemeData(
colorScheme:ColorScheme.fromSeed(
seedColor:seed,
),
useMaterial3:true,
cardTheme:const CardThemeData(
elevation:0,
),
inputDecorationTheme:InputDecorationTheme(
border:OutlineInputBorder(
borderRadius:BorderRadius.circular(12),
),
),
),

darkTheme:ThemeData(
colorScheme:ColorScheme.fromSeed(
seedColor:seed,
brightness:Brightness.dark,
),
useMaterial3:true,
),

themeMode:ThemeMode.system,

home:widget.auth.currentUser==null
?LoginScreen(
auth:widget.auth,
locale:widget.locale,
)
:HomeScreen(
store:widget.tickets,
auth:widget.auth,
assets:widget.assets,
locale:widget.locale,
),
);
}
}

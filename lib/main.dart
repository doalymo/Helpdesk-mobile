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
int _syncGeneration=0;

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

if(uid==_syncedUserId)return;

_syncedUserId=uid;
final generation=++_syncGeneration

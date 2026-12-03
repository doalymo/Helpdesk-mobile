import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/ticket.dart';
import '../services/auth_store.dart';
import '../services/asset_store.dart';
import '../services/locale_store.dart';
import '../services/ticket_store.dart';
import '../widgets/ticket_card.dart';
import 'create_ticket_screen.dart';
import 'ticket_details_screen.dart';
import 'user_management_screen.dart';
import 'assets_screen.dart';

class HomeScreen extends StatefulWidget {
const HomeScreen({
super.key,
required this.store,
required this.auth,
required this.assets,
required this.locale,
});

final TicketStore store;
final AuthStore auth;
final AssetStore assets;
final LocaleStore locale;

@override
State<HomeScreen> createState()=>_HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
TicketStatus? filter;
String query='';

AppUser get me=>widget.auth.currentUser!;

@override
void initState(){
super.initState();
widget.store.addListener(refresh);
}

@override
void dispose(){
widget.store

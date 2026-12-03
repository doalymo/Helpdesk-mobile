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
widget.auth.addListener(refresh);
}

@override
void dispose(){
widget.store.removeListener(refresh);
widget.auth.removeListener(refresh);
super.dispose();
}

void refresh(){
if(mounted){
setState((){});
}
}

Future<void> refreshTickets() async {
try{
await widget.store.startSync();

if(!mounted)return;

if(widget.store.syncError!=null){
ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content:Text(widget.store.syncError!)),
);
}
}catch(e){
if(!mounted)return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content:Text('فشل تحديث التذاكر: $e')),
);
}
}

@override
Widget build(BuildContext context){
final l=L10n(widget.locale.languageCode);
final user=me;

final accessible=widget.store.tickets.where((ticket){
if(user.role==UserRole.admin||
user.role==UserRole.engineer){
return true;
}

if(user.role==UserRole.technician){
return ticket.technicianId==user.id||
ticket.requesterId==user.id;
}

return ticket.requesterId==user.id;
}).toList();

final tickets=accessible.where((ticket){
final q=query.toLowerCase();

return (filter==null||ticket.status==filter)&&
(q.isEmpty||
ticket.id.toLowerCase().contains(q)||
ticket.subject.toLowerCase().contains(q)||
ticket.requesterName.toLowerCase().contains(q));
}).toList();

return Scaffold(
appBar:AppBar(
title:Column(
crossAxisAlignment:CrossAxisAlignment.start,
children:[
Text(
l.t('app'),
style:const TextStyle(fontWeight:FontWeight.bold),
),
Text(
'${user.name} • ${roleArabic(user.role)}',
style:const TextStyle(fontSize:12),
),
],
),
actions:[
IconButton(
tooltip:l.t('assets'),
onPressed:(){
Navigator.push(
context,
MaterialPageRoute(
builder:(_)=>AssetsScreen(
store:widget.assets,
auth:widget.auth,
),
),
);
},
icon:const Icon(Icons.inventory_2_outlined),
),

if(user.canManageUsers)

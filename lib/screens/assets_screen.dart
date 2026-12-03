import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/asset.dart';
import '../services/asset_store.dart';
import '../services/auth_store.dart';

class AssetsScreen extends StatefulWidget {
const AssetsScreen({
super.key,
required this.store,
required this.auth,
});

final AssetStore store;
final AuthStore auth;

@override
State<AssetsScreen> createState()=>_AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen> {
String q='';

AppUser get me=>widget.auth.currentUser!;

bool get manage=>
me.role==UserRole.admin||
me.role==UserRole.engineer;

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

void showError(Object error){
if(!mounted)return;
ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content:Text('$error')),
);
}

Future<void> edit([Asset? asset]) async {
if(!manage)return;

final id=TextEditingController(
text:asset?.id??
'AST-${DateTime.now().millisecondsSinceEpoch}',
);
final sn=TextEditingController(text:asset?.serialNumber??'');
final model=TextEditingController(text:asset?.brandModel??'');
final dept=TextEditingController(text:asset?.department??'');
final loc=TextEditingController(text:asset?.location??'HQ');
final purchase=TextEditingController(text:asset?.purchaseDate??'');
final warranty=TextEditingController(text:asset?.warrantyEnd??'');
final notes=TextEditingController(text:asset?.notes??'');

var type=asset?.type??'Laptop';
var status=asset?.status??AssetStatus.available;
var uid=asset?.assignedUserId??'';
var saving=false;

final key=GlobalKey<FormState>();

final users=widget.auth.users.where((u)=>u.isActive).toList();

if(uid.isNotEmpty&&!users.any((u)=>u.id==uid)){
uid='';
}

final types=[
'Laptop',
'Desktop',
'Monitor',
'Printer',
'Phone/Tablet',
'Network',
'Accessory',
'Software/License',
'Other',
];

if(!types.contains(type)){
types.add(type);
}

try{
await showDialog(
context:context,
builder:(dialogContext)=>StatefulBuilder(
builder:(dialogContext,setDialog)=>AlertDialog(
title:Text(asset==null?'إضافة أصل':'تعديل الأصل'),
content:SizedBox(
width:500,
child:Form(
key:key,
child:SingleChildScrollView(
child:Column(
mainAxisSize:MainAxisSize.min,
children:[
TextFormField(
controller:id,
readOnly:asset!=null,
validator:req,
decoration:const InputDecoration(labelText:'Asset ID'),
),
const SizedBox(height:8),
TextFormField(
controller:sn,
decoration:const InputDecoration(labelText:'Serial Number'),
),
const SizedBox(height:8),
DropdownButtonFormField<String>(
initialValue:type,
items:types.map((x)=>DropdownMenuItem(
value:x,

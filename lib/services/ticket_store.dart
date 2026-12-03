import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ticket.dart';
import '../models/app_user.dart';

class TicketStore extends ChangeNotifier {
static const _storageKey='helpdesk_tickets_v1';

final FirebaseFirestore _db=FirebaseFirestore.instance;
final FirebaseAuth _auth=FirebaseAuth.instance;

final List<Ticket> _tickets=[];
final List<Ticket> _localBackup=[];

final List<StreamSubscription<QuerySnapshot<Map<String,dynamic>>>> _subscriptions=[];

final Map<String,Map<String,Ticket>> _queryResults={};

bool isLoaded=false;
bool isSyncing=false;
String? syncError;

int _generation=0;
String? _syncUid;
UserRole? _syncRole;

List<Ticket> get tickets=>List.unmodifiable(_tickets);
List<Ticket> get localBackup=>List.unmodifiable(_localBackup);

Future<void> load() async {
final prefs=await SharedPreferences.getInstance();
final raw=prefs.getStringList(_storageKey)??[];

_localBackup.clear();

for(final item in raw){
try{
_localBackup.add(Ticket.fromJson(item));
}catch(e){
debugPrint('Local ticket error: $e');
}
}

isLoaded=true;
notifyListeners();
}

Future<void> startSync() async {
final firebaseUser=_auth.currentUser;

if(firebaseUser==null){
syncError='يجب تسجيل الدخول أولاً';
notifyListeners();
return;
}

final generation=++_generation;

await _cancelSubscriptions();

if(generation!=_generation)return;

isSyncing=true;
syncError=null;
notifyListeners();

try{
final uid=firebaseUser.uid;

final profile=await _db
.collection('users')
.doc(uid)
.get();

if(generation!=_generation)return;

if(!profile.exists||profile.data()==null){
throw StateError('ملف المستخدم غير موجود'

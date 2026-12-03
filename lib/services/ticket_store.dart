import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ticket.dart';

class TicketStore extends ChangeNotifier {
static const _storageKey='helpdesk_tickets_v1';

final FirebaseFirestore _db=FirebaseFirestore.instance;
final FirebaseAuth _auth=FirebaseAuth.instance;

final List<Ticket> _tickets=[];
final List<Ticket> _localBackup=[];

StreamSubscription<QuerySnapshot<Map<String,dynamic>>>? _subscription;

bool isLoaded=false;
bool isSyncing=false;
String? syncError;

int _generation=0;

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
final user=_auth.currentUser;

if(user==null){
syncError='يجب تسجيل الدخول أولاً';
notifyListeners();
return;
}

final generation=++_generation;

await _subscription?.cancel();
_subscription=null;

if(generation!=_generation)return;

isSyncing=true;
syncError=null;
notifyListeners()

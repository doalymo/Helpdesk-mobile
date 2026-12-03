import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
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

_tickets.clear();
_tickets.addAll(_localBackup);

isLoaded=true;
notifyListeners();
}

Future<void> startSync() async {
if(_auth.currentUser==null){
syncError='يجب تسجيل الدخول أولاً';
notifyListeners();
return;
}

await _subscription?.cancel();

isSyncing=true;
syncError=null;
notifyListeners();

_subscription=_db.collection('tickets').snapshots().listen(
(snapshot){
final remoteTickets=<Ticket>[];

for(final doc in snapshot.docs){
try{
final data=doc.data();
data['id']=doc.id;
remoteTickets.add(Ticket.fromMap(data));
}catch(e){
debugPrint('Ticket parsing error: $e');
}
}

remoteTickets.sort(
(a,b)=>b.createdAt.compareTo(a.createdAt)
);

_tickets
..clear()
..addAll(remoteTickets);

isSyncing=false;
syncError=null;
notifyListeners();
},
onError:(Object error){
isSyncing=false;
syncError='فشلت مزامنة التذاكر: $error';
debugPrint(syncError);
notifyListeners();
},
);
}

Future<void> stopSync() async {
await _subscription?.cancel();
_subscription=null;
isSyncing=false;
_tickets.clear();
notifyListeners();
}

Future<void> add(Ticket ticket) async {
await _requireLogin();

await _db.collection('tickets')
.doc(ticket.id)
.set(ticket.toMap());
}

Future<void> updateStatus(
Ticket ticket,
TicketStatus status,{
String? technician,
}) async {
await _requireLogin();

final updates=<String,dynamic>{
'status':status.name,
'updatedAt':DateTime.now().toIso8601String(),
};

if(technician!=null){
updates['technician']=technician;
}

await _db.collection('tickets')
.doc(ticket.id)
.update(updates);
}

Future<void> assignTechnician(
Ticket ticket,
String technician,
) async {
await _requireLogin();

await _db.collection('tickets')
.doc(ticket.id)
.update({
'technician':technician,
'updatedAt':DateTime.now().toIso8601String(),
});
}

Future<void> addNote(
Ticket ticket,
String note,{
String userName='',
String userRole='',
}) async {
await _requireLogin();

final now=DateTime.now();

final date=
'${now.day.toString().padLeft(2,'0')}/'
'${now.month.toString().padLeft(2,'0')}/'
'${now.year}';

final time=
'${now.hour.toString().padLeft(2,'0')}:'
'${now.minute.toString().padLeft(2,'0')}';

String savedNote=note;

if(userName.isNotEmpty){
savedNote=
'👤 $userName\n'
'${userRole.isNotEmpty?'$userRole\n':''}'
'$note\n'
'🕒 $date - $time';
}

await _db.collection('tickets')
.doc(ticket.id)
.update({
'notes':FieldValue.arrayUnion([savedNote]),
'updatedAt':now.toIso8601String(),
});
}

Future<void> delete(Ticket ticket) async {
await _requireLogin();

await _db.collection('tickets')
.doc(ticket.id)
.delete();
}

Future<void> resetDemo() async {
throw UnsupportedError(
'Reset demo is disabled for central database safety',
);
}

Future<void> _requireLogin() async {
if(_auth.currentUser==null){
throw StateError('يجب تسجيل الدخول أولاً');
}
}

@override
void dispose(){
_subscription?.cancel();
super.dispose();
}
}

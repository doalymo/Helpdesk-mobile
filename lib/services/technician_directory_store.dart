import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class TechnicianDirectoryUser {
final String id;
final String name;
final String role;
final bool isActive;

TechnicianDirectoryUser({
required this.id,
required this.name,
required this.role,
required this.isActive,
});

factory TechnicianDirectoryUser.fromFirestore(
String id,
Map<String,dynamic> data,
){
return TechnicianDirectoryUser(
id:id,
name:data['name']?.toString()??'',
role:data['role']?.toString()??'',
isActive:data['isActive']==true,
);
}
}

class TechnicianDirectoryStore extends ChangeNotifier {
final FirebaseFirestore _db=FirebaseFirestore.instance;
final FirebaseAuth _auth=FirebaseAuth.instance;

final List<TechnicianDirectoryUser> _users=[];

StreamSubscription<QuerySnapshot<Map<String,dynamic>>>? _subscription;

bool isLoading=false;
String? error;

List<TechnicianDirectoryUser> get users=>
List.unmodifiable(_users);

Future<void> startSync() async {
await stopSync();

if(_auth.currentUser==null){
error='يجب تسجيل الدخول أولاً';
notifyListeners();
return;
}

isLoading=true;
error=null;
notifyListeners();

_subscription=_db
.collection('technician_directory')
.snapshots()
.listen(
(snapshot){
final loaded=<TechnicianDirectoryUser>[];

for(final doc in snapshot.docs){
final user=TechnicianDirectoryUser.fromFirestore(
doc.id,
doc.data(),
);

if(user.isActive&&
['technician','engineer','admin'].contains(user.role)){
loaded.add(user);
}
}

loaded.sort(
(a,b)=>a.name.toLowerCase().compareTo(
b.name.toLowerCase(),
),
);

_users
..clear()
..addAll(loaded);

isLoading=false;
error=null;
notifyListeners();
},
onError:(Object e){
isLoading=false;
error='تعذر تحميل دليل الفنيين: $e';
notifyListeners();
},
);
}

Future<void> stopSync() async {
await _subscription?.cancel();
_subscription=null;
_users.clear();
isLoading=false;
notifyListeners();
}

@override
void dispose(){
_subscription?.cancel();
super.dispose();
}
}

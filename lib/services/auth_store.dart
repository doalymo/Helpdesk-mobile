import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';

class AuthStore extends ChangeNotifier {
final FirebaseAuth _auth=FirebaseAuth.instance;
final FirebaseFirestore _db=FirebaseFirestore.instance;

final List<AppUser> _users=[];

AppUser? currentUser;

StreamSubscription<QuerySnapshot<Map<String,dynamic>>>? _usersSubscription;
StreamSubscription<DocumentSnapshot<Map<String,dynamic>>>? _profileSubscription;

int _generation=0;
String? usersError;

List<AppUser> get users=>List.unmodifiable(_users);

Future<void> load() async {
final firebaseUser=_auth.currentUser;

if(firebaseUser==null){
await _clearSession();
return;
}

try{
await _loadUser(firebaseUser.uid);
}catch(e){
debugPrint('Session error: $e');
await _auth.signOut();
await _clearSession();
}
}

Future<void> _loadUser(String uid) async {
final document=await _db.collection('users').doc(uid).get();

if(!document.exists||document.data()==null){
throw Exception('User document not found in Firestore');
}

final user=AppUser.fromFirestore(
uid,
document.data()!,
);

if(!user.isActive){
throw Exception('User account is inactive');
}

currentUser=user;
usersError=null;
notifyListeners();

await _startUserSync(uid);
}

Future<void> _startUserSync(String uid) async {
final generation=++_generation;

await _usersSubscription?.cancel();
await _profileSubscription?.cancel();

_usersSubscription=null;
_profileSubscription=null;

_users.clear();

if(currentUser!=null){
_users.add(currentUser!);
}

notifyListeners();

final role=currentUser?.role;

if(role==UserRole.admin||role==UserRole.engineer){

_usersSubscription=_db.collection('users').snapshots().listen(
(snapshot){
if(generation!=_generation)return;

final loaded=<AppUser>[];

for(final doc in snapshot.docs){
try{
loaded.add(
AppUser.fromFirestore(doc.id,doc.data()),
);
}catch(e){
debugPrint('User parsing error: $e');
}
}

loaded.sort(
(a,b)=>a.name.toLowerCase().compareTo(b.name.toLowerCase()),
);

_users
..clear()
..addAll(loaded);

final matches=loaded.where((u)=>u.id==uid).toList();

if(matches.isNotEmpty){
currentUser=matches.first;
}

usersError=null;
notifyListeners();
},
onError:(Object error){
if(generation!=_generation)return;
usersError='تعذر مزامنة المستخدمين: $error';
debugPrint(usersError);
notifyListeners();
},
);

}else{

_profileSubscription=_db.collection('users').doc(uid).snapshots().listen(
(snapshot){
if(generation!=_generation)return;

if(!snapshot.exists||snapshot.data()==null){
usersError='تعذر العثور على ملف المستخدم';
notifyListeners();
return;
}

final user=AppUser.fromFirestore(
uid,
snapshot.data()!,
);

currentUser=user;

_users
..clear()
..add(user);

usersError=null;
notifyListeners();
},
onError:(Object error){
if(generation!=_generation)return;
usersError='تعذر تحديث بيانات المستخدم: $error';
debugPrint(usersError);
notifyListeners();
},
);
}
}

Future<String?> login(String email,String password) async {
try{
final credential=await _auth.signInWithEmailAndPassword(
email:email.trim(),
password:password,
);

final firebaseUser=credential.user;

if(firebaseUser==null){
return 'فشل تسجيل الدخول';
}

await _loadUser(firebaseUser.uid);

return null;

}on FirebaseAuthException catch(e){

if(e.code=='invalid-credential'||
e.code=='wrong-password'||
e.code=='user-not-found'){
return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
}

if(e.code=='too-many-requests'){
return 'محاولات كثيرة، حاول لاحقًا';
}

if(e.code=='network-request-failed'){
return 'تحقق من اتصال الإنترنت';
}

return 'Authentication Error: ${e.code}';

}on FirebaseException catch(e){

await _auth.signOut();

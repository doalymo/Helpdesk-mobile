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
String? usersError;

StreamSubscription<QuerySnapshot<Map<String,dynamic>>>? _usersSubscription;
StreamSubscription<DocumentSnapshot<Map<String,dynamic>>>? _profileSubscription;

int _generation=0;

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
debugPrint('Session loading error: $e');
await _auth.signOut();
await _clearSession();
}
}

Future<void> _loadUser(String uid) async {
final document=await _db.collection('users').doc(uid).get();

if(!document.exists||document.data()==null){
throw StateError('User document not found in Firestore');
}

final user=AppUser.fromFirestore(
uid,
document.data()!,
);

if(!user.isActive){
throw StateError('User account is inactive');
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

if(generation!=_generation)return;

_usersSubscription=null;
_profileSubscription=null;

_users
..clear()
..add(currentUser!);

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
(a,b)=>a.name.toLowerCase().compareTo(
b.name.toLowerCase(),
),
);

final matches=loaded.where((u)=>u.id==uid).toList();

if(matches.isEmpty||!matches.first.isActive){
usersError='الحساب غير نشط أو غير موجود';
currentUser=null;
_users.clear();
notifyListeners();
unawaited(logout());
return;
}

final updatedUser=matches.first;
final oldRole=currentUser?.role;

currentUser=updatedUser;

_users
..clear()
..addAll(loaded);

usersError=null;
notifyListeners();

if(oldRole!=updatedUser.role){
unawaited(_startUserSync(uid));
}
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
usersError='ملف المستخدم غير موجود';
currentUser=null;
_users.clear();
notifyListeners();
unawaited(logout());
return;
}

final user=AppUser.fromFirestore(
uid,
snapshot.data()!,
);

if(!user.isActive){
usersError='الحساب غير نشط';
currentUser=null;
_users.clear();
notifyListeners();
unawaited(logout());
return;
}

final oldRole=currentUser?.role;

currentUser=user;

_users
..clear()
..add(user);

usersError=null;
notifyListeners();

if(oldRole!=user.role){
unawaited(_startUserSync(uid));
}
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

Future<String?> login(
String email,
String password,
) async {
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

debugPrint('Firestore error: ${e.code}');

await _auth.signOut();
await _clearSession();

return 'Firestore Error: ${e.code}';

}catch(e){

debugPrint('Login error: $e');

await _auth.signOut();
await _clearSession();

return 'تعذر تسجيل الدخول أو تحميل بيانات المستخدم';
}
}

Future<void> logout() async {
await _auth.signOut();
await _clearSession();
}

Future<void> _clearSession() async {
_generation++;

await _usersSubscription?.cancel();
await _profileSubscription?.cancel();

_usersSubscription=null;
_profileSubscription=null;

currentUser=null;
_users.clear();
usersError=null;

notifyListeners();
}

Future<String?> addUser(AppUser user) async {
return 'إضافة المستخدمين تتم حاليًا من Firebase Console';
}

Future<String?> updateUser(AppUser user) async {
return 'تعديل المستخدمين يتم حاليًا من Firebase Console';
}

Future<void> deleteUser(AppUser user) async {
debugPrint('User deletion is disabled');
}

@override
void dispose(){
_generation++;
_usersSubscription?.cancel();
_profileSubscription?.cancel();
super.dispose();
}
}

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/asset.dart';
class AssetStore extends ChangeNotifier {
  static const key='helpdesk_assets_v3'; final List<Asset> _items=[]; List<Asset> get assets=>List.unmodifiable(_items);
  Future<void> load() async { final p=await SharedPreferences.getInstance(); final r=p.getStringList(key)??[]; _items..clear()..addAll(r.map(Asset.fromJson)); if(_items.isEmpty){_items.addAll([Asset(id:'AST-1001',serialNumber:'DL-784512',type:'Laptop',brandModel:'Dell Latitude',department:'IT',location:'HQ',status:AssetStatus.available,history:['تمت إضافة الأصل إلى المخزون']),Asset(id:'AST-1002',serialNumber:'HP-998821',type:'Desktop',brandModel:'HP EliteDesk',department:'Finance',location:'HQ',status:AssetStatus.assigned,assignedUserId:'USR-001',assignedUserName:'مستخدم تجريبي',history:['تم تسليم الأصل إلى مستخدم تجريبي'])]); await save();} notifyListeners(); }
  Future<void> save() async { final p=await SharedPreferences.getInstance(); await p.setStringList(key,_items.map((e)=>e.toJson()).toList()); }
  Future<String?> add(Asset a) async { if(_items.any((e)=>e.id.toLowerCase()==a.id.toLowerCase())) return 'رقم الأصل مستخدم بالفعل'; if(a.serialNumber.isNotEmpty&&_items.any((e)=>e.serialNumber.toLowerCase()==a.serialNumber.toLowerCase())) return 'الرقم التسلسلي مستخدم بالفعل'; _items.add(a); await save(); notifyListeners(); return null; }
  Future<void> update(Asset a,String history) async { a.history=[...a.history,history]; await save(); notifyListeners(); }
  Future<void> delete(Asset a) async {_items.remove(a);await save();notifyListeners();}
}



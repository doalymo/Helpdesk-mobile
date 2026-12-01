
import 'dart:convert';

enum AssetStatus { available, assigned, repair, retired }
String assetStatusArabic(AssetStatus s) => switch (s) {
  AssetStatus.available => 'متاح', AssetStatus.assigned => 'مُسلّم', AssetStatus.repair => 'صيانة', AssetStatus.retired => 'مستبعد'
};
class Asset {
  Asset({required this.id, required this.serialNumber, required this.type, required this.brandModel, required this.department, required this.location, required this.status, this.assignedUserId='', this.assignedUserName='', this.purchaseDate='', this.warrantyEnd='', this.notes='', this.history=const []});
  final String id; String serialNumber; String type; String brandModel; String department; String location; AssetStatus status; String assignedUserId; String assignedUserName; String purchaseDate; String warrantyEnd; String notes; List<String> history;
  Map<String,dynamic> toMap()=>{'id':id,'serialNumber':serialNumber,'type':type,'brandModel':brandModel,'department':department,'location':location,'status':status.name,'assignedUserId':assignedUserId,'assignedUserName':assignedUserName,'purchaseDate':purchaseDate,'warrantyEnd':warrantyEnd,'notes':notes,'history':history};
  factory Asset.fromMap(Map<String,dynamic> m)=>Asset(id:m['id'],serialNumber:m['serialNumber'],type:m['type'],brandModel:m['brandModel'],department:m['department'],location:m['location'],status:AssetStatus.values.firstWhere((e)=>e.name==m['status']),assignedUserId:m['assignedUserId']??'',assignedUserName:m['assignedUserName']??'',purchaseDate:m['purchaseDate']??'',warrantyEnd:m['warrantyEnd']??'',notes:m['notes']??'',history:List<String>.from(m['history']??[]));
  String toJson()=>jsonEncode(toMap()); factory Asset.fromJson(String s)=>Asset.fromMap(jsonDecode(s));
}


import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/ticket.dart';
import '../services/auth_store.dart';
import '../services/ticket_store.dart';

class TicketDetailsScreen extends StatefulWidget {
const TicketDetailsScreen({
super.key,
required this.ticket,
required this.store,
required this.auth,
});

final Ticket ticket;
final TicketStore store;
final AuthStore auth;

@override
State<TicketDetailsScreen> createState()=>_TicketDetailsScreenState();
}

class _TicketDetailsScreenState extends State<TicketDetailsScreen> {
final TextEditingController _note=TextEditingController();

bool _savingNote=false;
bool _savingStatus=false;
bool _savingTechnician=false;
bool _deleting=false;

Ticket get ticket {
for(final item in widget.store.tickets){
if(item.id==widget.ticket.id){
return item;
}
}
return widget.ticket;
}

@override
void initState(){
super.initState();
widget.store.addListener(_refresh);
}

@override
void dispose(){
widget.store.removeListener(_refresh);
_note.dispose();
super.dispose();
}

void _refresh(){
if(mounted){
setState((){});
}
}

void _showError(Object error){
if(!mounted)return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(
content:Text('حدث خطأ: $error'),
backgroundColor:Colors.red,
),
);
}

Future<void> _addNote() async {
if(_savingNote)return;

final value=_note.text.trim();

if(value.isEmpty)return;

final user=widget.auth.currentUser;

setState((){
_savingNote=true;
});

try{
await widget.store.addNote(
ticket,
value,
userName:user?.name??'',
userRole:user!=null?roleArabic(user.role):'',
);

if(!mounted)return;

_note.clear();

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content:Text('تم حفظ الملاحظة بنجاح'),
),
);
}catch(e){
_showError(e);
}finally{
if(mounted){
setState((){
_savingNote=false;
});
}
}
}

Future<void> _assignTechnician(String technician) async {
if(_savingTechnician)return;

setState((){
_savingTechnician=true;
});

try{
await widget.store.assignTechnician(
ticket,
technician,
);

if(!mounted)return;

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content:Text('تم تعيين الفني بنجاح'),
),
);
}catch(e){
_showError(e);
}finally{
if(mounted){
setState((){
_savingTechnician=false;
});
}
}
}

Future<void> _updateStatus(TicketStatus status) async {
if(_savingStatus)return;

setState((){
_savingStatus=true;
});

try{
await widget.store.updateStatus(
ticket,
status,
);

if(!mounted)return;

ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content:Text('تم تحديث حالة التذكرة'),
),
);
}catch(e){
_showError(e);
}finally{
if(mounted){
setState((){
_savingStatus=false;
});
}
}
}

Future<void> _deleteTicket() async {
if(_deleting)return;

final ok=await showDialog<bool>(
context:context,
builder:(dialogContext)=>AlertDialog(
title:const Text('حذف التذكرة؟'),
content:const Text('لا يمكن التراجع عن هذا الإجراء.'),
actions:[
TextButton(
onPressed:()=>Navigator.pop(dialogContext,false),
child:const Text('إلغاء'),
),
FilledButton(
onPressed:()=>Navigator.pop(dialogContext,true),
child:const Text('حذف'),
),
],
),
);

if(ok!=true||!mounted)return;

setState((){
_deleting=true;
});

try{
await widget.store.delete(ticket);

if(!mounted)return;

Navigator.pop(context);
}catch(e){
_showError(e);

if(mounted){
setState((){
_deleting=false;
});
}
}
}

Widget _row(
IconData icon,
String label,
String value,
){
return Padding(
padding:const EdgeInsets.symmetric(vertical:7),
child:Row(
crossAxisAlignment:CrossAxisAlignment.start,
children:[
Icon(icon,size:20),
const SizedBox(width:9),
SizedBox(
width:88,
child:Text(
label,
style:const TextStyle(fontWeight:FontWeight.bold),
),
),
Expanded(child:Text(value)),
],
),
);
}

@override
Widget build(BuildContext context){
final currentUser=widget.auth.currentUser;
final currentTicket=ticket;

final assignableUsers=widget.auth.users.where((user){
return user.isActive&&
(user.role==UserRole.technician||
user.role==UserRole.engineer||
user.role==UserRole.admin);
}).toList();

final technicianNames=assignableUsers
.map((user)=>user.name)
.toSet();

String? selectedTechnician;

if(currentTicket.technician.isNotEmpty&&
technicianNames.contains(currentTicket.technician)){
selectedTechnician=currentTicket.technician;
}

return Scaffold(
appBar:AppBar(
title:Text(currentTicket.id),
),

body:ListView(
padding:const EdgeInsets.all(18),
children:[
Text(
currentTicket.subject,
style:Theme.of(context).textTheme.headlineSmall?.copyWith(
fontWeight:FontWeight.bold,
),
),

const SizedBox(height:16),

Card(
child:Padding(
padding:const EdgeInsets.all(14),
child:Column(
children:[
_row(
Icons.person_outline,
'المستخدم',
currentTicket.requesterName,
),
_row(
Icons.badge_outlined,
'رقم الموظف',
currentTicket.employeeId,
),
_row(
Icons.business_outlined,
'القسم',
currentTicket.department,
),
_row(
Icons.category_outlined,
'النوع',
currentTicket.category,
),
_row(
Icons.flag_outlined,
'الأولوية',
priorityArabic(currentTicket.priority),
),
_row(
Icons.engineering_outlined,
'الفني',
currentTicket.technician.isEmpty
?'غير معيّن'
:currentTicket.technician,
),
_row(
Icons.sync,
'الحالة',
statusArabic(currentTicket.status),
),
],
),
),
),

const SizedBox(height:16),

if(currentUser!=null&&currentUser.canHandleTickets)...[
DropdownButtonFormField<String>(
key:ValueKey(
'technician-${currentTicket.id}-${currentTicket.technician}',
),
initialValue:selectedTechnician,
decoration:const InputDecoration(
labelText:'تعيين الفني',
prefixIcon:Icon(Icons.engineering_outlined),
border:OutlineInputBorder(),
),
hint:const Text('غير معيّن'),
items:assignableUsers.map((user){
return DropdownMenuItem<String>(
value:user.name,
child:Text(
'${user.name} - ${roleArabic(user.role)}',
),
);
}).toList(),
onChanged:_savingTechnician
?null
:(value){
if(value!=null){
_assignTechnician(value);
}
},
),

if(_savingTechnician)
const LinearProgressIndicator(),

const SizedBox(height:20),
],

Text(
'وصف المشكلة',
style:Theme.of(context).textTheme.titleMedium?.copyWith(
fontWeight:FontWeight.bold,
),
),

const SizedBox(height:8),

Text(currentTicket.description),

const SizedBox(height:20),

if(currentUser!=null&&currentUser.canHandleTickets)
DropdownButtonFormField<TicketStatus>(
key:ValueKey(
'status-${currentTicket.id}-${currentTicket.status.name}',
),
initialValue:currentTicket.status,
decoration:const InputDecoration(
labelText:'تحديث الحالة',
prefixIcon:Icon(Icons.sync),
border:OutlineInputBorder(),
),
items:TicketStatus.values.map((status){
return DropdownMenuItem<TicketStatus>(
value:status,
child:Text(statusArabic(status)),
);
}).toList(),
onChanged:_savingStatus
?null
:(value){
if(value!=null){
_updateStatus(value);
}
},
),

if(_savingStatus)
const LinearProgressIndicator(),

const SizedBox(height:20),

Text(
currentUser!=null&&currentUser.canHandleTickets
?'ملاحظات الفني'
:'تحديثات التذكرة',
style:Theme.of(context).textTheme.titleMedium?.copyWith(
fontWeight:FontWeight.bold,
),
),

const SizedBox(height:8),

if(currentTicket.notes.isEmpty)
const Text('لا توجد ملاحظات بعد.'),

...currentTicket.notes.map(
(note)=>Card(
color:Theme.of(context).colorScheme.surfaceContainerHighest,
child:Padding(
padding:const EdgeInsets.all(12),
child:Text(note),
),
),
),

const SizedBox(height:8),

if(currentUser!=null&&currentUser.canHandleTickets)
Row(
crossAxisAlignment:CrossAxisAlignment.end,
children:[
Expanded(
child:TextField(
controller:_note,
enabled:!_savingNote,
minLines:1,
maxLines:4,
decoration:const InputDecoration(
hintText:'أضف ملاحظة...',
border:OutlineInputBorder(),
),
),
),

const SizedBox(width:8),

IconButton.filled(
onPressed:_savingNote?null:_addNote,
icon:_savingNote
?const SizedBox(
width:20,
height:20,
child:CircularProgressIndicator(
strokeWidth:2,
),
)
:const Icon(Icons.add_comment_outlined),
),
],
),

const SizedBox(height:24),

if(currentUser!=null&&currentUser.canDeleteTickets)
OutlinedButton.icon(
style:OutlinedButton.styleFrom(
foregroundColor:Colors.red,
),
onPressed:_deleting?null:_deleteTicket,
icon:_deleting
?const SizedBox(
width:18,
height:18,
child:CircularProgressIndicator(
strokeWidth:2,
),
)
:const Icon(Icons.delete_outline),
label:Text(
_deleting?'جارٍ الحذف...':'حذف التذكرة',
),
),
],
),
);
}
}

import 'package:flutter/material.dart';
import '../models/ticket.dart';
import '../services/ticket_store.dart';
import '../services/auth_store.dart';

class CreateTicketScreen extends StatefulWidget {
const CreateTicketScreen({
super.key,
required this.store,
required this.auth,
});

final TicketStore store;
final AuthStore auth;

@override
State<CreateTicketScreen> createState()=>_CreateTicketScreenState();
}

class _CreateTicketScreenState extends State<CreateTicketScreen> {
final _formKey=GlobalKey<FormState>();

final _name=TextEditingController();
final _employee=TextEditingController();
final _department=TextEditingController();
final _subject=TextEditingController();
final _description=TextEditingController();

String _category='Outlook';
TicketPriority _priority=TicketPriority.medium;
bool _saving=false;

@override
void initState(){
super.initState();

final user=widget.auth.currentUser;

if(user!=null){
_name.text=user.name;
_employee.text=user.id;
_department.text=user.department;
}
}

String? _required(String? value){
return value==null||value.trim().isEmpty
?'هذا الحقل مطلوب'
:null;
}

@override
void dispose(){
_name.dispose();
_employee.dispose();
_department.dispose();
_subject.dispose();
_description.dispose();
super.dispose();
}

Future<void> _submit() async {
if(_saving)return;

final user=widget.auth.currentUser;

if(user==null){
ScaffoldMessenger.of(context).showSnackBar(
const SnackBar(
content:Text('يجب تسجيل الدخول أولاً'),
),
);
return;
}

if(!_formKey.currentState!.validate())return;

setState(()=>_saving=true);

try{
final now=DateTime.now();

final ticket=Ticket(
id:'INC-${now.microsecondsSinceEpoch}',
requesterId:user.id,
requesterName:_name.text.trim(),
employeeId:_employee.text.trim(),
department:_department.text.trim(),
category:_category,
subject:_subject.text.trim(),
description:_description.text.trim(),
priority:_priority,
status:TicketStatus.open,
createdAt:now,
updatedAt:now,
technician:'',
technicianId:'',
notes

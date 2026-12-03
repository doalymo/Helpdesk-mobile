import 'dart:convert';

enum TicketStatus {
open,
inProgress,
resolved,
closed
}

enum TicketPriority {
low,
medium,
high,
critical
}

class Ticket {
Ticket({
required this.id,
this.requesterId='',
required this.requesterName,
required this.employeeId,
required this.department,
required this.category,
required this.subject,
required this.description,
required this.priority,
required this.status,
required this.createdAt,
required this.updatedAt,
this.technician='',
this.technicianId='',
this.notes=const [],
});

final String id;
final String requesterId;
final String requesterName;
final String employeeId;
final String department;
final String category;
final String subject;
final String description;
final TicketPriority priority;

TicketStatus status;
DateTime createdAt;
DateTime updatedAt;

String technician;
String technicianId;

List<String> notes;

bool isAssignedTo(String uid){
return technicianId.isNotEmpty&&technicianId==uid;
}

bool isRequestedBy(String uid){
return requesterId.isNotEmpty&&requesterId==uid;
}

Map<String,dynamic> toMap()=>{
'id':id,
'requesterId':requesterId,
'requesterName':requesterName,
'employeeId':employeeId,
'department':department,
'category':category,
'subject':subject,
'description':description,
'priority':priority.name,
'status':status.name,
'createdAt':createdAt.toIso8601String(),
'updatedAt':updatedAt.toIso8601String(),
'technician':technician,
'technicianId':technicianId,
'notes':notes,
};

factory Ticket.fromMap(Map<String,dynamic> map){
return Ticket(
id:map['id']?.toString()??'',
requesterId:map['requesterId']?.toString()??'',
requesterName:map['requesterName']?.toString()??'',
employeeId:map['employeeId']?.toString()??'',
department:map['department'

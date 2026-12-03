import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ticket.dart';
import '../models/app_user.dart';

class TicketStore extends ChangeNotifier {
static const _storageKey='helpdesk_tickets_v1';

final FirebaseFirestore _db=FirebaseFirestore.instance;
final FirebaseAuth _auth=FirebaseAuth.instance;

final List<Ticket> _tickets=[];
final List<Ticket> _localBackup=[];

final List<StreamSubscription<QuerySnapshot<Map<String,dynamic>>>> _subscriptions=[];
final Map<String,Map<String,Ticket>> _queryResults={};

bool isLoaded=false;
bool isSyncing=false;
String? syncError;

int _generation=0;

List<Ticket> get tickets=>List.unmodifiable(_tickets);
List<Ticket> get localBackup=>List.unmodifiable(_localBackup);

Future<void> load() async {
final prefs=await 

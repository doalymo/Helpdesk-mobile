import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../models/ticket.dart';
import '../services/auth_store.dart';
import '../services/asset_store.dart';
import '../services/locale_store.dart';
import '../services/ticket_store.dart';
import '../widgets/ticket_card.dart';
import 'create_ticket_screen.dart';
import 'ticket_details_screen.dart';
import 'user_management_screen.dart';
import 'assets_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store, required this.auth, required this.assets, required this.locale});
  final TicketStore store; final AuthStore auth; final AssetStore assets; final LocaleStore locale;
  @override State<HomeScreen> createState() => _HomeScreenState();
}
class _HomeScreenState extends State<HomeScreen> {
  TicketStatus? filter; String query = '';
  AppUser get me => widget.auth.currentUser!;
  @override void initState() { super.initState(); widget.store.addListener(refresh); }
  @override void dispose() { widget.store.removeListener(refresh); super.dispose(); }
  void refresh() => mounted ? setState(() {}) : null;
  @override Widget build(BuildContext context) { final l=L10n(widget.locale.languageCode);
    final accessible = widget.store.tickets.where((t) => me.canSeeAllTickets || t.requesterId == me.id || (t.requesterId.isEmpty && t.requesterName == me.name)).toList();
    final tickets = accessible.where((t) { final q=query.toLowerCase(); return (filter==null || t.status==filter) && (q.isEmpty || t.id.toLowerCase().contains(q) || t.subject.toLowerCase().contains(q) || t.requesterName.toLowerCase().contains(q)); }).toList();
    return Scaffold(
      appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l.t('app'), style: TextStyle(fontWeight: FontWeight.bold)), Text('${me.name} • ${roleArabic(me.role)}', style: const TextStyle(fontSize: 12))]), actions: [
        IconButton(tooltip: l.t('assets'), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AssetsScreen(store: widget.assets, auth: widget.auth))), icon: const Icon(Icons.inventory_2_outlined)),
        if (me.canManageUsers) IconButton(tooltip: l.t('users'), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UserManagementScreen(auth: widget.auth))), icon: const Icon(Icons.manage_accounts_outlined)),
        PopupMenuButton<String>(onSelected: (v) { if(v=='logout') widget.auth.logout(); if(v=='lang') widget.locale.setLanguage(widget.locale.isArabic?'en':'ar'); if(v=='reset') widget.store.resetDemo(); }, itemBuilder: (_) => [PopupMenuItem(value:'lang', child:Text(widget.locale.isArabic ? 'English' : 'العربية')), if(me.canManageUsers) const PopupMenuItem(value:'reset', child:Text('إعادة بيانات التذاكر')), PopupMenuItem(value:'logout', child:Text(l.t('logout')))])]),
      body: RefreshIndicator(onRefresh: widget.store.load, child: ListView(padding: const EdgeInsets.all(16), children: [
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.7, children: [
          _Stat('مفتوحة', accessible.where((t)=>t.status==TicketStatus.open).length, Colors.orange, ()=>setState(()=>filter=TicketStatus.open)),
          _Stat('قيد المعالجة', accessible.where((t)=>t.status==TicketStatus.inProgress).length, Colors.blue, ()=>setState(()=>filter=TicketStatus.inProgress)),
          _Stat('تم الحل', accessible.where((t)=>t.status==TicketStatus.resolved).length, Colors.green, ()=>setState(()=>filter=TicketStatus.resolved)),
          _Stat('الإجمالي', accessible.length, Colors.teal, ()=>setState(()=>filter=null)),
        ]), const SizedBox(height:16),
        TextField(onChanged:(v)=>setState(()=>query=v), decoration: const InputDecoration(hintText:l.t('searchTickets'), prefixIcon:Icon(Icons.search))), const SizedBox(height:14),
        Row(children:[Text(filter==null?'التذاكر':'${statusArabic(filter!)}', style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)), const Spacer(), if(filter!=null) TextButton(onPressed:()=>setState(()=>filter=null), child:Text(l.t('cancelFilter')))]),
        if(tickets.isEmpty) Padding(padding:const EdgeInsets.all(36), child:Column(children:[const Icon(Icons.inbox_outlined,size:56),const SizedBox(height:8),Text(l.t('noTickets'))]))
        else ...tickets.map((t)=>TicketCard(ticket:t,onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>TicketDetailsScreen(ticket:t,store:widget.store,auth:widget.auth))))), const SizedBox(height:80),
      ])),
      floatingActionButton: FloatingActionButton.extended(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CreateTicketScreen(store:widget.store,auth:widget.auth))), icon:const Icon(Icons.add),label:Text(l.t('newTicket'))),
    );
  }
}
class _Stat extends StatelessWidget { const _Stat(this.label,this.value,this.color,this.tap); final String label; final int value; final Color color; final VoidCallback tap; @override Widget build(BuildContext c)=>Card(child:InkWell(onTap:tap,borderRadius:BorderRadius.circular(14),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[Container(width:8,height:44,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(8))),const SizedBox(width:10),Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$value',style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),Text(label,style:const TextStyle(fontSize:12))])])))); }



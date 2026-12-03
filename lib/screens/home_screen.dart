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
  const HomeScreen({
    super.key,
    required this.store,
    required this.auth,
    required this.assets,
    required this.locale,
  });

  final TicketStore store;
  final AuthStore auth;
  final AssetStore assets;
  final LocaleStore locale;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  TicketStatus? filter;
  String query = '';

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_refresh);
    widget.auth.addListener(_refresh);
    widget.locale.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    widget.auth.removeListener(_refresh);
    widget.locale.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshTickets() async {
    try {
      // Never call store.load() here: it loads the old local backup.
      await widget.store.startSync();
      if (!mounted) return;
      if (widget.store.syncError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.store.syncError!)),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحديث التذاكر: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n(widget.locale.languageCode);
    final user = widget.auth.currentUser;
    if (user == null || !user.isActive) {
      return const Scaffold(body: Center(child: Text('يرجى تسجيل الدخول')));
    }

    // Defense in depth: the Firestore queries and security rules must also
    // restrict access; filtering in the UI alone is not a security control.
    final accessible = widget.store.tickets.where((ticket) {
      if (user.role == UserRole.admin || user.role == UserRole.engineer) {
        return true;
      }
      if (user.role == UserRole.technician) {
        return ticket.technicianId == user.id || ticket.requesterId == user.id;
      }
      return ticket.requesterId == user.id;
    }).toList();

    final search = query.toLowerCase().trim();
    final tickets = accessible.where((ticket) {
      return (filter == null || ticket.status == filter) &&
          (search.isEmpty ||
              ticket.id.toLowerCase().contains(search) ||
              ticket.subject.toLowerCase().contains(search) ||
              ticket.requesterName.toLowerCase().contains(search));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.t('app'), style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('${user.name} • ${roleArabic(user.role)}',
                style: const TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l.t('assets'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AssetsScreen(
                store: widget.assets,
                auth: widget.auth,
              )),
            ),
            icon: const Icon(Icons.inventory_2_outlined),
          ),
          if (user.canManageUsers)
            IconButton(
              tooltip: l.t('users'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => UserManagementScreen(auth: widget.auth)),
              ),
              icon: const Icon(Icons.manage_accounts_outlined),
            ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'logout') {
                await widget.auth.logout();
              } else if (value == 'lang') {
                await widget.locale.setLanguage(widget.locale.isArabic ? 'en' : 'ar');
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'lang', child: Text(widget.locale.isArabic ? 'English' : 'العربية')),
              PopupMenuItem(value: 'logout', child: Text(l.t('logout'))),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshTickets,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.7,
              children: [
                _Stat('مفتوحة', accessible.where((t) => t.status == TicketStatus.open).length,
                    Colors.orange, () => setState(() => filter = TicketStatus.open)),
                _Stat('قيد المعالجة', accessible.where((t) => t.status == TicketStatus.inProgress).length,
                    Colors.blue, () => setState(() => filter = TicketStatus.inProgress)),
                _Stat('تم الحل', accessible.where((t) => t.status == TicketStatus.resolved).length,
                    Colors.green, () => setState(() => filter = TicketStatus.resolved)),
                _Stat('الإجمالي', accessible.length, Colors.teal,
                    () => setState(() => filter = null)),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: (value) => setState(() => query = value),
              decoration: InputDecoration(
                hintText: l.t('searchTickets'),
                prefixIcon: const Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(filter == null ? 'التذاكر' : statusArabic(filter!),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                if (filter != null)
                  TextButton(onPressed: () => setState(() => filter = null),
                      child: Text(l.t('cancelFilter'))),
              ],
            ),
            if (widget.store.isSyncing) const LinearProgressIndicator(),
            if (widget.store.syncError != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(widget.store.syncError!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (tickets.isEmpty)
              Padding(
                padding: const EdgeInsets.all(36),
                child: Column(children: [
                  const Icon(Icons.inbox_outlined, size: 56),
                  const SizedBox(height: 8),
                  Text(widget.store.isSyncing ? 'جارٍ تحميل التذاكر...' : l.t('noTickets')),
                ]),
              )
            else
              ...tickets.map((ticket) => TicketCard(
                ticket: ticket,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => TicketDetailsScreen(
                    ticket: ticket,
                    store: widget.store,
                    auth: widget.auth,
                  )),
                ),
              )),
            const SizedBox(height: 80),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => CreateTicketScreen(
            store: widget.store,
            auth: widget.auth,
          )),
        ),
        icon: const Icon(Icons.add),
        label: Text(l.t('newTicket')),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color, this.tap);
  final String label;
  final int value;
  final Color color;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(width: 8, height: 44,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8))),
            const SizedBox(width: 10),
            Expanded(child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Text(label, style: const TextStyle(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            )),
          ]),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/ticket.dart';

import '../services/auth_store.dart';
import '../services/asset_store.dart';
import '../services/locale_store.dart';
import '../services/ticket_store.dart';
import '../services/notification_store.dart';

import '../widgets/ticket_card.dart';

import 'create_ticket_screen.dart';
import 'ticket_details_screen.dart';
import 'user_management_screen.dart';
import 'assets_screen.dart';
import 'sla_management_screen.dart';
import 'reports_screen.dart';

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
  State<HomeScreen> createState() =>
      _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  TicketStatus? filter;
  String query = '';

  final NotificationStore notifications =
      NotificationStore();

  String? _notificationUserId;

  @override
  void initState() {
    super.initState();

    widget.store.addListener(_refresh);
    widget.auth.addListener(_onAuthChanged);
    widget.locale.addListener(_refresh);
    notifications.addListener(_refresh);

    _startNotifications();
  }

  // =====================================
  // NOTIFICATIONS
  // =====================================

  void _startNotifications() {
    final user = widget.auth.currentUser;

    if (user == null || !user.isActive) {
      notifications.stop();
      _notificationUserId = null;
      return;
    }

    if (_notificationUserId == user.id) {
      return;
    }

    _notificationUserId = user.id;

    notifications.start(
      user.id,
      widget.store,
    );
  }

  void _onAuthChanged() {
    _startNotifications();
    _refresh();
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    widget.auth.removeListener(_onAuthChanged);
    widget.locale.removeListener(_refresh);
    notifications.removeListener(_refresh);
    notifications.dispose();

    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  // =====================================
  // REFRESH TICKETS
  // =====================================

  Future<void> _refreshTickets() async {
    try {
      await widget.store.startSync();

      if (!mounted) return;

      if (widget.store.syncError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.store.syncError!,
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تعذر تحديث التذاكر: $error',
          ),
        ),
      );
    }
  }

  // =====================================
  // OPEN TICKET
  // =====================================

  void _openTicket(Ticket ticket) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TicketDetailsScreen(
          ticket: ticket,
          store: widget.store,
          auth: widget.auth,
        ),
      ),
    );
  }

  // =====================================
  // OPEN NOTIFICATIONS
  // =====================================

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _NotificationsScreen(
          notifications: notifications,
          store: widget.store,
          onOpenTicket: _openTicket,
        ),
      ),
    );
  }

  // =====================================
  // SLA MANAGEMENT
  // =====================================

  void _openSlaManagement() {
    final user = widget.auth.currentUser;

    if (user == null ||
        !user.isActive ||
        user.role != UserRole.admin) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SlaManagementScreen(
          store: widget.store,
          auth: widget.auth,
        ),
      ),
    );
  }

  // =====================================
  // REPORTS PERMISSIONS
  // =====================================

  bool get _canViewReports {
    final user = widget.auth.currentUser;

    return user != null &&
        user.isActive &&
        (user.role == UserRole.admin ||
            user.role == UserRole.engineer);
  }

  // =====================================
  // OPEN REPORTS
  // =====================================

  void _openReports() {
    if (!_canViewReports) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportsScreen(
          store: widget.store,
          auth: widget.auth,
        ),
      ),
    );
  }

  // =====================================
  // NOTIFICATION BUTTON
  // =====================================

  Widget _notificationButton() {
    return ListenableBuilder(
      listenable: notifications,
      builder: (context, child) {
        final count = notifications.unreadCount;

        return IconButton(
          tooltip: 'الإشعارات',
          onPressed: _openNotifications,
          icon: Badge(
            isLabelVisible: count > 0,
            label: Text(
              count > 99 ? '99+' : '$count',
            ),
            child: const Icon(
              Icons.notifications_outlined,
            ),
          ),
        );
      },
    );
  }

  // =====================================
  // TICKET ACCESS PERMISSIONS
  // =====================================

  bool _canViewTicket(
    AppUser user,
    Ticket ticket,
  ) {
    if (!user.isActive) {
      return false;
    }

    // Admin and Engineer see all tickets.
    if (user.role == UserRole.admin ||
        user.role == UserRole.engineer) {
      return true;
    }

    // Technician access.
    if (user.role == UserRole.technician) {
      return ticket.requesterId == user.id ||
          ticket.technicianId == user.id ||
          ticket.hasTaskAssignedTo(user.id);
    }

    // Regular users see their own tickets.
    return ticket.requesterId == user.id;
  }

  // =====================================
  // MAIN SCREEN
  // =====================================

  @override
  Widget build(BuildContext context) {
    final l = L10n(
      widget.locale.languageCode,
    );

    final user = widget.auth.currentUser;

    if (user == null || !user.isActive) {
      return const Scaffold(
        body: Center(
          child: Text('يرجى تسجيل الدخول'),
        ),
      );
    }

    final isAdmin =
        user.role == UserRole.admin;

    final canViewReports = _canViewReports;

    // =================================
    // ACCESSIBLE TICKETS
    // =================================

    final accessible = widget.store.tickets
        .where(
          (ticket) => _canViewTicket(
            user,
            ticket,
          ),
        )
        .toList();

    final search = query.toLowerCase().trim();

    final tickets = accessible.where(
      (ticket) {
        return (
              filter == null ||
              ticket.status == filter
            ) &&
            (
              search.isEmpty ||
              ticket.id
                  .toLowerCase()
                  .contains(search) ||
              ticket.subject
                  .toLowerCase()
                  .contains(search) ||
              ticket.requesterName
                  .toLowerCase()
                  .contains(search)
            );
      },
    ).toList();

    return Scaffold(
      // =================================
      // APP BAR
      // =================================

      appBar: AppBar(
        title: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Text(
              l.t('app'),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${user.name} • ${roleArabic(user.role)}',
              style: const TextStyle(
                fontSize: 12,
              ),
            ),
          ],
        ),

        actions: [
          // =============================
          // NOTIFICATIONS
          // =============================

          _notificationButton(),

          // =============================
          // REPORTS
          // Admin and Engineer only
          // =============================

          if (canViewReports)
            IconButton(
              tooltip: widget.locale.isArabic
                  ? 'التقارير'
                  : 'Reports',
              onPressed: _openReports,
              icon: const Icon(
                Icons.bar_chart_outlined,
              ),
            ),

          // =============================
          // ASSET MANAGEMENT
          // =============================

          IconButton(
            tooltip: l.t('assets'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AssetsScreen(
                  store: widget.assets,
                  auth: widget.auth,
                ),
              ),
            ),
            icon: const Icon(
              Icons.inventory_2_outlined,
            ),
          ),

          // =============================
          // USER MANAGEMENT
          // =============================

          if (user.canManageUsers)
            IconButton(
              tooltip: l.t('users'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      UserManagementScreen(
                    auth: widget.auth,
                  ),
                ),
              ),
              icon: const Icon(
                Icons.manage_accounts_outlined,
              ),
            ),

          // =============================
          // SLA MANAGEMENT
          // =============================

          if (isAdmin)
            IconButton(
              tooltip: 'SLA Management',
              onPressed: _openSlaManagement,
              icon: const Icon(
                Icons.timer_outlined,
              ),
            ),

          // =============================
          // MAIN MENU
          // =============================

          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'logout') {
                await widget.auth.logout();
              } else if (value == 'lang') {
                await widget.locale.setLanguage(
                  widget.locale.isArabic
                      ? 'en'
                      : 'ar',
                );
              } else if (value == 'sla') {
                _openSlaManagement();
              } else if (value == 'reports') {
                _openReports();
              }
            },

            itemBuilder: (_) => [
              // Reports menu
              if (canViewReports)
                PopupMenuItem(
                  value: 'reports',
                  child: Row(
                    children: [
                      const Icon(
                        Icons.bar_chart_outlined,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        widget.locale.isArabic
                            ? 'التقارير'
                            : 'Reports',
                      ),
                    ],
                  ),
                ),

              // SLA menu
              if (isAdmin)
                const PopupMenuItem(
                  value: 'sla',
                  child: Row(
                    children: [
                      Icon(Icons.timer_outlined),
                      SizedBox(width: 10),
                      Text('SLA Management'),
                    ],
                  ),
                ),

              PopupMenuItem(
                value: 'lang',
                child: Text(
                  widget.locale.isArabic
                      ? 'English'
                      : 'العربية',
                ),
              ),

              PopupMenuItem(
                value: 'logout',
                child: Text(
                  l.t('logout'),
                ),
              ),
            ],
          ),
        ],
      ),

      // =====================================
      // DASHBOARD
      // =====================================

      body: RefreshIndicator(
        onRefresh: _refreshTickets,
        child: ListView(
          physics:
              const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),

          children: [
            // =============================
            // TICKET STATISTICS
            // =============================

            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics:
                  const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.7,

              children: [
                _Stat(
                  'مفتوحة',
                  accessible
                      .where(
                        (t) =>
                            t.status ==
                            TicketStatus.open,
                      )
                      .length,
                  Colors.orange,
                  () => setState(
                    () => filter =
                        TicketStatus.open,
                  ),
                ),

                _Stat(
                  'قيد المعالجة',
                  accessible
                      .where(
                        (t) =>
                            t.status ==
                            TicketStatus.inProgress,
                      )
                      .length,
                  Colors.blue,
                  () => setState(
                    () => filter =
                        TicketStatus.inProgress,
                  ),
                ),

                _Stat(
                  'تم الحل',
                  accessible
                      .where(
                        (t) =>
                            t.status ==
                            TicketStatus.resolved,
                      )
                      .length,
                  Colors.green,
                  () => setState(
                    () => filter =
                        TicketStatus.resolved,
                  ),
                ),

                _Stat(
                  'الإجمالي',
                  accessible.length,
                  Colors.teal,
                  () => setState(
                    () => filter = null,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // =============================
            // PENDING STATUS SUMMARY
            // =============================

            Wrap(
              spacing: 8,
              runSpacing: 8,

              children: [
                ActionChip(
                  avatar: const Icon(
                    Icons.person_outline,
                    size: 18,
                    color: Colors.orange,
                  ),
                  label: Text(
                    'انتظار المستخدم: '
                    '${accessible.where(
                      (t) =>
                          t.status ==
                          TicketStatus.pendingUser,
                    ).length}',
                  ),
                  onPressed: () {
                    setState(() {
                      filter =
                          TicketStatus.pendingUser;
                    });
                  },
                ),

                ActionChip(
                  avatar: const Icon(
                    Icons.inventory_2_outlined,
                    size: 18,
                    color: Colors.purple,
                  ),
                  label: Text(
                    'انتظار المورّد: '
                    '${accessible.where(
                      (t) =>
                          t.status ==
                          TicketStatus.pendingVendor,
                    ).length}',
                  ),
                  onPressed: () {
                    setState(() {
                      filter =
                          TicketStatus.pendingVendor;
                    });
                  },
                ),
              ],
            ),

            const SizedBox(height: 16),

            // =============================
            // SEARCH
            // =============================

            TextField(
              onChanged: (value) {
                setState(() {
                  query = value;
                });
              },
              decoration: InputDecoration(
                hintText: l.t('searchTickets'),
                prefixIcon: const Icon(
                  Icons.search,
                ),
              ),
            ),

            const SizedBox(height: 14),

            // =============================
            // TICKET LIST HEADER
            // =============================

            Row(
              children: [
                Text(
                  filter == null
                      ? 'التذاكر'
                      : statusArabic(filter!),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(
                        fontWeight:
                            FontWeight.bold,
                      ),
                ),

                const Spacer(),

                if (filter != null)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        filter = null;
                      });
                    },
                    child: Text(
                      l.t('cancelFilter'),
                    ),
                  ),
              ],
            ),

            // =============================
            // SYNC STATUS
            // =============================

            if (widget.store.isSyncing)
              const LinearProgressIndicator(),

            if (widget.store.syncError != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  widget.store.syncError!,
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .error,
                  ),
                ),
              ),

            // =============================
            // TICKETS
            // =============================

            if (tickets.isEmpty)
              Padding(
                padding: const EdgeInsets.all(36),
                child: Column(
                  children: [
                    const Icon(
                      Icons.inbox_outlined,
                      size: 56,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.store.isSyncing
                          ? 'جارٍ تحميل التذاكر...'
                          : l.t('noTickets'),
                    ),
                  ],
                ),
              )
            else
              ...tickets.map(
                (ticket) => TicketCard(
                  ticket: ticket,
                  onTap: () =>
                      _openTicket(ticket),
                ),
              ),

            const SizedBox(height: 80),
          ],
        ),
      ),

      // =====================================
      // CREATE TICKET
      // =====================================

      floatingActionButton:
          FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CreateTicketScreen(
              store: widget.store,
              auth: widget.auth,
            ),
          ),
        ),
        icon: const Icon(Icons.add),
        label: Text(
          l.t('newTicket'),
        ),
      ),
    );
  }
}

// =====================================
// NOTIFICATIONS SCREEN
// =====================================

class _NotificationsScreen extends StatefulWidget {
  const _NotificationsScreen({
    required this.notifications,
    required this.store,
    required this.onOpenTicket,
  });

  final NotificationStore notifications;
  final TicketStore store;
  final void Function(Ticket) onOpenTicket;

  @override
  State<_NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState
    extends State<_NotificationsScreen> {
  @override
  void initState() {
    super.initState();

    widget.notifications.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.notifications.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openNotification(
    HelpdeskNotification notification,
  ) async {
    await widget.notifications.markAsRead(
      notification.id,
    );

    if (!mounted) return;

    Ticket? selectedTicket;

    for (final ticket in widget.store.tickets) {
      if (ticket.id == notification.ticketId) {
        selectedTicket = ticket;
        break;
      }
    }

    if (selectedTicket == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'التذكرة غير متاحة حاليًا',
          ),
        ),
      );
      return;
    }

    widget.onOpenTicket(selectedTicket);
  }

  @override
  Widget build(BuildContext context) {
    final items =
        widget.notifications.notifications;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإشعارات'),
        actions: [
          TextButton(
            onPressed: items.isEmpty
                ? null
                : () async {
                    await widget.notifications
                        .markAllAsRead();
                  },
            child: const Text('قراءة الكل'),
          ),
        ],
      ),

      body: items.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 64,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'لا توجد إشعارات حاليًا',
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: 6),

              itemBuilder: (context, index) {
                final notification =
                    items[index];

                final isRead =
                    widget.notifications.isRead(
                  notification.id,
                );

                return Card(
                  color: isRead
                      ? null
                      : Theme.of(context)
                          .colorScheme
                          .primaryContainer,

                  child: ListTile(
                    leading: Icon(
                      isRead
                          ? Icons.notifications_none
                          : Icons.notifications_active,
                    ),

                    title: Text(
                      notification.title,
                      style: TextStyle(
                        fontWeight: isRead
                            ? FontWeight.normal
                            : FontWeight.bold,
                      ),
                    ),

                    subtitle: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification.message,
                        ),

                        const SizedBox(height: 4),

                        Text(
                          '${notification.createdAt.day}/'
                          '${notification.createdAt.month}/'
                          '${notification.createdAt.year} '
                          '${notification.createdAt.hour.toString().padLeft(2, '0')}:'
                          '${notification.createdAt.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),

                    isThreeLine: true,

                    trailing: const Icon(
                      Icons.chevron_right,
                    ),

                    onTap: () =>
                        _openNotification(
                      notification,
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// =====================================
// STATISTICS CARD
// =====================================

class _Stat extends StatelessWidget {
  const _Stat(
    this.label,
    this.value,
    this.color,
    this.tap,
  );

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

          child: Row(
            children: [
              Container(
                width: 8,
                height: 44,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius:
                      BorderRadius.circular(8),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  mainAxisAlignment:
                      MainAxisAlignment.center,
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    Text(
                      '$value',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

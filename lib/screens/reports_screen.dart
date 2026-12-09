import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../models/app_user.dart';
import '../models/ticket.dart';
import '../services/auth_store.dart';
import '../services/ticket_store.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    required this.store,
    required this.auth,
  });

  final TicketStore store;
  final AuthStore auth;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String selectedCategory = 'all';
  String selectedPriority = 'all';
  String selectedPeriod = 'all';

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_refresh);
    widget.auth.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.store.removeListener(_refresh);
    widget.auth.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  bool get canViewReports {
    final user = widget.auth.currentUser;

    return user != null &&
        user.isActive &&
        (user.role == UserRole.admin ||
            user.role == UserRole.engineer);
  }

  List<Ticket> get filteredTickets {
    if (!canViewReports) {
      return [];
    }

    final now = DateTime.now();

    return widget.store.tickets.where((ticket) {
      if (selectedCategory != 'all' &&
          ticket.category != selectedCategory) {
        return false;
      }

      if (selectedPriority != 'all' &&
          ticket.priority.name != selectedPriority) {
        return false;
      }

      if (selectedPeriod != 'all') {
        final created = ticket.createdAt;

        if (selectedPeriod == 'today') {
          if (created.year != now.year ||
              created.month != now.month ||
              created.day != now.day) {
            return false;
          }
        }

        if (selectedPeriod == 'week') {
          final start = DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(
            Duration(days: now.weekday - 1),
          );

          if (created.isBefore(start) ||
              created.isAfter(now)) {
            return false;
          }
        }

        if (selectedPeriod == 'month') {
          if (created.year != now.year ||
              created.month != now.month) {
            return false;
          }
        }
      }

      return true;
    }).toList();
  }

  Map<String, int> get categoryStatistics {
    final result = <String, int>{};

    for (final ticket in filteredTickets) {
      final category = ticket.category.trim().isEmpty
          ? 'غير مصنف'
          : ticket.category.trim();

      result[category] = (result[category] ?? 0) + 1;
    }

    return result;
  }

  Widget _statCard(
    String title,
    int count,
    Color color,
    IconData icon,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: color,
              size: 30,
            ),
            const SizedBox(height: 8),
            Text(
              '$count',
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final categories = widget.store.tickets
        .map((ticket) => ticket.category)
        .where((category) => category.trim().isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Column(
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('category_$selectedCategory'),
          initialValue: selectedCategory,
          decoration: const InputDecoration(
            labelText: 'نوع المشكلة',
            prefixIcon: Icon(Icons.category_outlined),
          ),
          items: [
            const DropdownMenuItem(
              value: 'all',
              child: Text('جميع المشكلات'),
            ),
            ...categories.map(
              (category) => DropdownMenuItem(
                value: category,
                child: Text(
                  category,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: (value) {
            if (value == null) return;

            setState(() {
              selectedCategory = value;
            });
          },
        ),

        const SizedBox(height: 12),

        DropdownButtonFormField<String>(
          key: ValueKey('priority_$selectedPriority'),
          initialValue: selectedPriority,
          decoration: const InputDecoration(
            labelText: 'الأولوية',
            prefixIcon: Icon(Icons.flag_outlined),
          ),
          items: const [
            DropdownMenuItem(
              value: 'all',
              child: Text('جميع الأولويات'),
            ),
            DropdownMenuItem(
              value: 'low',
              child: Text('منخفضة'),
            ),
            DropdownMenuItem(
              value: 'medium',
              child: Text('متوسطة'),
            ),
            DropdownMenuItem(
              value: 'high',
              child: Text('عالية'),
            ),
            DropdownMenuItem(
              value: 'critical',
              child: Text('حرجة'),
            ),
          ],
          onChanged: (value) {
            if (value == null) return;

            setState(() {
              selectedPriority = value;
            });
          },
        ),

        const SizedBox(height: 12),

        DropdownButtonFormField<String>(
          key: ValueKey('period_$selectedPeriod'),
          initialValue: selectedPeriod,
          decoration: const InputDecoration(
            labelText: 'الفترة الزمنية',
            prefixIcon: Icon(Icons.date_range),
          ),
          items: const [
            DropdownMenuItem(
              value: 'all',
              child: Text('جميع الفترات'),
            ),
            DropdownMenuItem(
              value: 'today',
              child: Text('اليوم'),
            ),
            DropdownMenuItem(
              value: 'week',
              child: Text('هذا الأسبوع'),
            ),
            DropdownMenuItem(
              value: 'month',
              child: Text('هذا الشهر'),
            ),
          ],
          onChanged: (value) {
            if (value == null) return;

            setState(() {
              selectedPeriod = value;
            });
          },
        ),

        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              selectedCategory = 'all';
              selectedPriority = 'all';
              selectedPeriod = 'all';
            });
          },
          icon: const Icon(Icons.refresh),
          label: const Text('إعادة تعيين الفلاتر'),
        ),
      ],
    );
  }

  Widget _buildCategoryChart() {
    final entries = categoryStatistics.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('لا توجد بيانات لعرض الرسم البياني'),
        ),
      );
    }

    final maxValue = entries
        .map((entry) => entry.value)
        .reduce((a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'التذاكر حسب نوع المشكلة',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 24),

            SizedBox(
              height: 250,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: maxValue.toDouble() + 1,
                  barTouchData: BarTouchData(
                    enabled: true,
                  ),
                  titlesData: const FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 35,
                      ),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: false,
                      ),
                    ),
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: false,
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: false,
                      ),
                    ),
                  ),
                  borderData: FlBorderData(
                    show: false,
                  ),
                  barGroups: entries.asMap().entries.map(
                    (entry) {
                      return BarChartGroupData(
                        x: entry.key,
                        barRods: [
                          BarChartRodData(
                            toY: entry.value.value.toDouble(),
                            color: Colors.teal,
                            width: 18,
                            borderRadius:
                                BorderRadius.circular(5),
                          ),
                        ],
                      );
                    },
                  ).toList(),
                ),
              ),
            ),

            const SizedBox(height: 16),

            ...entries.map(
              (entry) => Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.circle,
                      color: Colors.teal,
                      size: 12,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(entry.key),
                    ),
                    Text(
                      '${entry.value}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!canViewReports) {
      return const Scaffold(
        body: Center(
          child: Text(
            'ليس لديك صلاحية لعرض التقارير',
          ),
        ),
      );
    }

    final tickets = filteredTickets;

    int countStatus(TicketStatus status) {
      return tickets
          .where((ticket) => ticket.status == status)
          .length;
    }

    final overdue = tickets.where(
      (ticket) =>
          ticket.isResponseOverdue ||
          ticket.isResolutionOverdue,
    ).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تقارير Helpdesk'),
        centerTitle: true,
      ),

      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'لوحة التقارير والإحصائيات',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'تحليل التذاكر والمشكلات باستخدام البيانات الحالية',
          ),

          const SizedBox(height: 20),

          _buildFilters(),

          const SizedBox(height: 20),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.5,
            children: [
              _statCard(
                'إجمالي التذاكر',
                tickets.length,
                Colors.teal,
                Icons.confirmation_number,
              ),
              _statCard(
                'مفتوحة',
                countStatus(TicketStatus.open),
                Colors.orange,
                Icons.mark_email_unread,
              ),
              _statCard(
                'قيد المعالجة',
                countStatus(TicketStatus.inProgress),
                Colors.blue,
                Icons.build_circle,
              ),
              _statCard(
                'تم الحل',
                countStatus(TicketStatus.resolved),
                Colors.green,
                Icons.check_circle,
              ),
              _statCard(
                'مغلقة',
                countStatus(TicketStatus.closed),
                Colors.green,
                Icons.task_alt,
              ),
              _statCard(
                'انتظار المستخدم',
                countStatus(TicketStatus.pendingUser),
                Colors.amber,
                Icons.person_outline,
              ),
              _statCard(
                'انتظار المورد',
                countStatus(TicketStatus.pendingVendor),
                Colors.purple,
                Icons.inventory,
              ),
              _statCard(
                'تجاوز SLA',
                overdue,
                Colors.red,
                Icons.warning_amber,
              ),
            ],
          ),

          const SizedBox(height: 24),

          _buildCategoryChart(),

          const SizedBox(height: 24),

          Text(
            'عدد التذاكر في التقرير: ${tickets.length}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/auth_store.dart';
import '../services/ticket_store.dart';

class SlaManagementScreen extends StatefulWidget {
  const SlaManagementScreen({
    super.key,
    required this.store,
    required this.auth,
  });

  final TicketStore store;
  final AuthStore auth;

  @override
  State<SlaManagementScreen> createState() =>
      _SlaManagementScreenState();
}

class _SlaManagementScreenState
    extends State<SlaManagementScreen> {
  final _formKey = GlobalKey<FormState>();

  final responseController = TextEditingController();
  final resolutionController = TextEditingController();

  int startHour = 8;
  int endHour = 17;

  Set<int> selectedDays = {7, 1, 2, 3, 4};

  bool loading = true;
  bool saving = false;

  final Map<int, String> days = {
    7: 'الأحد',
    1: 'الاثنين',
    2: 'الثلاثاء',
    3: 'الأربعاء',
    4: 'الخميس',
    5: 'الجمعة',
    6: 'السبت',
  };

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await widget.store.loadSlaSettings();

      if (!mounted) return;

      setState(() {
        responseController.text =
            settings.responseHours.toString();

        resolutionController.text =
            settings.resolutionHours.toString();

        startHour = settings.workStartHour;
        endHour = settings.workEndHour;

        selectedDays = settings.workDays.toSet();

        loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تحميل إعدادات SLA: $error'),
        ),
      );
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    if (selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يجب تحديد يوم عمل واحد على الأقل'),
        ),
      );
      return;
    }

    if (endHour <= startHour) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'نهاية الدوام يجب أن تكون بعد بدايته',
          ),
        ),
      );
      return;
    }

    setState(() {
      saving = true;
    });

    try {
      final settings = SlaSettings(
        responseHours:
            double.parse(responseController.text.trim()),
        resolutionHours:
            double.parse(resolutionController.text.trim()),
        workStartHour: startHour,
        workEndHour: endHour,
        workDays: selectedDays.toList()..sort(),
        utcOffsetMinutes: 180,
      );

      await widget.store.updateSlaSettings(settings);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ إعدادات SLA بنجاح'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل حفظ الإعدادات: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  String formatHour(int hour) {
    if (hour == 0) return '12:00 AM';
    if (hour == 12) return '12:00 PM';

    if (hour < 12) {
      return '${hour.toString().padLeft(2, '0')}:00 AM';
    }

    return '${(hour - 12).toString().padLeft(2, '0')}:00 PM';
  }

  @override
  void dispose() {
    responseController.dispose();
    resolutionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.auth.currentUser;

    if (user == null ||
        !user.isActive ||
        user.role != UserRole.admin) {
      return const Scaffold(
        body: Center(
          child: Text('هذه الصفحة متاحة للمدير فقط'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('SLA Management'),
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            size: 48,
                            color: Colors.blue,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'إدارة اتفاقية مستوى الخدمة',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'تحديد أوقات الاستجابة والحل '
                            'وساعات العمل الرسمية',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'مدة الاستجابة والحل',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  TextFormField(
                    controller: responseController,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'مدة بدء المعالجة',
                      suffixText: 'ساعة عمل',
                      prefixIcon: Icon(Icons.timer),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final number =
                          double.tryParse(value?.trim() ?? '');

                      if (number == null ||
                          !number.isFinite ||
                          number <= 0 ||
                          number > 10000) {
                        return 'أدخل عدد ساعات صحيحًا أكبر من صفر';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: resolutionController,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'مدة حل التذكرة',
                      suffixText: 'ساعة عمل',
                      prefixIcon: Icon(Icons.task_alt),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final number =
                          double.tryParse(value?.trim() ?? '');

                      if (number == null ||
                          !number.isFinite ||
                          number <= 0 ||
                          number > 10000) {
                        return 'أدخل عدد ساعات صحيحًا أكبر من صفر';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    'ساعات العمل الرسمية',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  DropdownButtonFormField<int>(
                    value: startHour,
                    decoration: const InputDecoration(
                      labelText: 'بداية الدوام',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(
                      24,
                      (index) => DropdownMenuItem(
                        value: index,
                        child: Text(formatHour(index)),
                      ),
                    ),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          startHour = value;
                        });
                      }
                    },
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<int>(
                    value: endHour,
                    decoration: const InputDecoration(
                      labelText: 'نهاية الدوام',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(
                      25,
                      (index) => DropdownMenuItem(
                        value: index,
                        child: Text(
                          index == 24
                              ? '12:00 AM (اليوم التالي)'
                              : formatHour(index),
                        ),
                      ),
                    ),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          endHour = value;
                        });
                      }
                    },
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    'أيام العمل الرسمية',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  ...days.entries.map(
                    (entry) => CheckboxListTile(
                      title: Text(entry.value),
                      value: selectedDays.contains(entry.key),
                      onChanged: (value) {
                        setState(() {
                          if (value == true) {
                            selectedDays.add(entry.key);
                          } else {
                            selectedDays.remove(entry.key);
                          }
                        });
                      },
                    ),
                  ),

                  const SizedBox(height: 16),

                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'المنطقة الزمنية: قطر UTC+3\n\n'
                        'يتم احتساب SLA خلال أيام '
                        'وساعات العمل المحددة فقط.\n\n'
                        'تُطبق الإعدادات الجديدة على '
                        'التذاكر التي يتم إنشاؤها بعد حفظها.',
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: saving ? null : _saveSettings,
                    icon: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.save),
                    label: Text(
                      saving
                          ? 'جارٍ الحفظ...'
                          : 'حفظ إعدادات SLA',
                    ),
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }
}

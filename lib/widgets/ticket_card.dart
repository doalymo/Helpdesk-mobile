import 'dart:async';

import 'package:flutter/material.dart';

import '../models/ticket.dart';

class TicketCard extends StatefulWidget {
  const TicketCard({
    super.key,
    required this.ticket,
    required this.onTap,
  });

  final Ticket ticket;
  final VoidCallback onTap;

  @override
  State<TicketCard> createState() =>
      _TicketCardState();
}

class _TicketCardState extends State<TicketCard> {
  Timer? _slaTimer;

  @override
  void initState() {
    super.initState();

    // Refresh SLA indicators every 30 seconds.
    _slaTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  @override
  void dispose() {
    _slaTimer?.cancel();
    super.dispose();
  }

  // =====================================
  // STATUS COLORS
  // =====================================

  Color _statusColor() {
    switch (widget.ticket.status) {
      case TicketStatus.open:
        return Colors.orange;

      case TicketStatus.inProgress:
        return Colors.blue;

      case TicketStatus.pendingUser:
        return Colors.deepOrange;

      case TicketStatus.pendingVendor:
        return Colors.purple;

      case TicketStatus.resolved:
        return Colors.green;

      case TicketStatus.closed:
        return Colors.grey;
    }
  }

  // =====================================
  // PENDING STATUS LABEL
  // =====================================

  String _pendingLabel(Ticket ticket) {
    switch (ticket.status) {
      case TicketStatus.pendingUser:
        return 'في الانتظار مع المستخدم';

      case TicketStatus.pendingVendor:
        return 'في الانتظار مع المورّد';

      default:
        return '';
    }
  }

  // =====================================
  // MAIN CARD
  // =====================================

  @override
  Widget build(BuildContext context) {
    final ticket = widget.ticket;

    final responseOverdue =
        ticket.isResponseOverdue;

    final resolutionOverdue =
        ticket.isResolutionOverdue;

    final isPaused = ticket.isSlaPaused;

    final statusColor = _statusColor();

    // Resolution SLA breach has priority
    // over the pending status color.
    final cardColor = resolutionOverdue
        ? const Color(0xFFFFCDD2)
        : isPaused
            ? statusColor.withValues(alpha: 0.10)
            : null;

    final textColor = resolutionOverdue
        ? const Color(0xFF7F0000)
        : Theme.of(context).colorScheme.onSurface;

    final secondaryTextColor = resolutionOverdue
        ? const Color(0xFF8B1E1E)
        : Theme.of(context)
            .colorScheme
            .onSurfaceVariant;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),

      color: cardColor,

      elevation: resolutionOverdue ? 4 : 1,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),

        side: resolutionOverdue
            ? const BorderSide(
                color: Colors.red,
                width: 2,
              )
            : isPaused
                ? BorderSide(
                    color: statusColor,
                    width: 1.5,
                  )
                : BorderSide.none,
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(14),

        onTap: widget.onTap,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              // =================================
              // SUBJECT AND STATUS
              // =================================

              Row(
                children: [
                  // SLA response breach flag
                  if (responseOverdue)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Tooltip(
                        message:
                            'تجاوز وقت بدء المعالجة',
                        child: Icon(
                          Icons.flag,
                          color: Colors.red,
                          size: 25,
                        ),
                      ),
                    ),

                  Expanded(
                    child: Text(
                      ticket.subject,

                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  Container(
                    padding:
                        const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),

                    decoration: BoxDecoration(
                      color: resolutionOverdue
                          ? Colors.red.shade700
                          : statusColor.withValues(
                              alpha: 0.12,
                            ),

                      borderRadius:
                          BorderRadius.circular(20),
                    ),

                    child: Text(
                      statusArabic(ticket.status),

                      style: TextStyle(
                        color: resolutionOverdue
                            ? Colors.white
                            : statusColor,

                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // =================================
              // TICKET ID AND CATEGORY
              // =================================

              Text(
                '${ticket.id}  •  ${ticket.category}',

                style: TextStyle(
                  color: secondaryTextColor,
                ),
              ),

              const SizedBox(height: 8),

              // =================================
              // REQUESTER AND PRIORITY
              // =================================

              Row(
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 18,
                    color: textColor,
                  ),

                  const SizedBox(width: 4),

                  Expanded(
                    child: Text(
                      ticket.requesterName,

                      style: TextStyle(
                        color: textColor,
                      ),
                    ),
                  ),

                  Icon(
                    Icons.flag_outlined,
                    size: 18,
                    color: textColor,
                  ),

                  const SizedBox(width: 4),

                  Text(
                    priorityArabic(
                      ticket.priority,
                    ),

                    style: TextStyle(
                      color: textColor,
                    ),
                  ),
                ],
              ),

              // =================================
              // SLA PAUSED INDICATOR
              // =================================

              if (isPaused) ...[
                const SizedBox(height: 12),

                Container(
                  width: double.infinity,

                  padding:
                      const EdgeInsets.all(10),

                  decoration: BoxDecoration(
                    color: statusColor.withValues(
                      alpha: 0.12,
                    ),

                    borderRadius:
                        BorderRadius.circular(8),

                    border: Border.all(
                      color: statusColor,
                    ),
                  ),

                  child: Row(
                    children: [
                      Icon(
                        Icons.pause_circle_outline,
                        color: statusColor,
                        size: 22,
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [
                            Text(
                              _pendingLabel(ticket),

                              style: TextStyle(
                                color: statusColor,
                                fontWeight:
                                    FontWeight.bold,
                              ),
                            ),

                            const SizedBox(height: 3),

                            Text(
                              '⏸️ عدادا SLA متوقفان مؤقتًا',

                              style: TextStyle(
                                color: textColor,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // =================================
              // RESPONSE SLA WARNING
              // =================================

              if (responseOverdue &&
                  !resolutionOverdue) ...[
                const SizedBox(height: 12),

                Container(
                  width: double.infinity,

                  padding:
                      const EdgeInsets.all(10),

                  decoration: BoxDecoration(
                    color: Colors.red.shade50,

                    borderRadius:
                        BorderRadius.circular(8),

                    border: Border.all(
                      color: Colors.red.shade300,
                    ),
                  ),

                  child: const Row(
                    children: [
                      Icon(
                        Icons.flag,
                        color: Colors.red,
                        size: 20,
                      ),

                      SizedBox(width: 8),

                      Expanded(
                        child: Text(
                          'تجاوز وقت بدء المعالجة',

                          style: TextStyle(
                            color: Colors.red,
                            fontWeight:
                                FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // =================================
              // RESOLUTION SLA WARNING
              // =================================

              if (resolutionOverdue) ...[
                const SizedBox(height: 12),

                Container(
                  width: double.infinity,

                  padding:
                      const EdgeInsets.all(12),

                  decoration: BoxDecoration(
                    color: Colors.red.shade700,

                    borderRadius:
                        BorderRadius.circular(8),
                  ),

                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.white,
                        size: 24,
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: Text(
                          ticket.resolvedAt != null
                              ? 'تم حل التذكرة بعد تجاوز SLA'
                              : 'تجاوز الوقت المحدد لحل التذكرة',

                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight:
                                FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

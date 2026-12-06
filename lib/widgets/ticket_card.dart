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
  State<TicketCard> createState() => _TicketCardState();
}

class _TicketCardState extends State<TicketCard> {
  Timer? _slaTimer;

  @override
  void initState() {
    super.initState();

    // Refresh SLA indicators automatically.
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

  Color _statusColor() {
    switch (widget.ticket.status) {
      case TicketStatus.open:
        return Colors.orange;

      case TicketStatus.inProgress:
        return Colors.blue;

      case TicketStatus.resolved:
        return Colors.green;

      case TicketStatus.closed:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = widget.ticket;

    final responseOverdue = ticket.isResponseOverdue;

    final resolutionOverdue = ticket.isResolutionOverdue;

    final statusColor = _statusColor();

    // Entire card becomes red when resolution SLA is breached.
    final cardColor = resolutionOverdue
        ? const Color(0xFFFFCDD2)
        : null;

    final textColor = resolutionOverdue
        ? const Color(0xFF7F0000)
        : Theme.of(context).colorScheme.onSurface;

    final secondaryTextColor = resolutionOverdue
        ? const Color(0xFF8B1E1E)
        : Theme.of(context).colorScheme.onSurfaceVariant;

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
            : BorderSide.none,
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(14),

        onTap: widget.onTap,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              // Ticket subject and status
              Row(
                children: [
                  if (responseOverdue)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Tooltip(
                        message: 'تجاوز وقت بدء المعالجة',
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
                    padding: const EdgeInsets.symmetric(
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

              // Ticket number and category
              Text(
                '${ticket.id}  •  ${ticket.category}',

                style: TextStyle(
                  color: secondaryTextColor,
                ),
              ),

              const SizedBox(height: 8),

              // Requester and priority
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
                    priorityArabic(ticket.priority),

                    style: TextStyle(
                      color: textColor,
                    ),
                  ),
                ],
              ),

              // Response SLA warning
              if (responseOverdue &&
                  !resolutionOverdue) ...[
                const SizedBox(height: 12),

                Container(
                  width: double.infinity,

                  padding: const EdgeInsets.all(10),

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
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Resolution SLA warning
              if (resolutionOverdue) ...[
                const SizedBox(height: 12),

                Container(
                  width: double.infinity,

                  padding: const EdgeInsets.all(12),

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
                            fontWeight: FontWeight.bold,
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

import 'package:flutter/material.dart';
import '../models/ticket.dart';

class TicketCard extends StatelessWidget {
  const TicketCard({super.key, required this.ticket, required this.onTap});
  final Ticket ticket;
  final VoidCallback onTap;

  Color _statusColor(BuildContext context) => switch (ticket.status) {
    TicketStatus.open => Colors.orange,
    TicketStatus.inProgress => Colors.blue,
    TicketStatus.resolved => Colors.green,
    TicketStatus.closed => Colors.grey,
  };

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(ticket.subject, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
                child: Text(statusArabic(ticket.status), style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ]),
            const SizedBox(height: 8),
            Text('${ticket.id}  •  ${ticket.category}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.person_outline, size: 18), const SizedBox(width: 4),
              Expanded(child: Text(ticket.requesterName)),
              const Icon(Icons.flag_outlined, size: 18), const SizedBox(width: 4),
              Text(priorityArabic(ticket.priority)),
            ]),
          ]),
        ),
      ),
    );
  }
}



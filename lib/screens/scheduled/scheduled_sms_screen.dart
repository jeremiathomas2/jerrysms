import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/scheduled_message.dart';
import '../../services/app_data.dart';
import '../../services/helpers.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_sheet.dart';

class ScheduledSmsScreen extends StatefulWidget {
  const ScheduledSmsScreen({super.key});

  @override
  State<ScheduledSmsScreen> createState() => _ScheduledSmsScreenState();
}

class _ScheduledSmsScreenState extends State<ScheduledSmsScreen> {
  final AppData data = AppData.instance;

  String _resolvePhone(String recipient) {
    final n = normalizePhone(recipient);
    final contact = data.contacts.cast<dynamic>().firstWhere(
          (c) =>
              normalizePhone(c.phone as String) == n ||
              c.name.toString().toLowerCase() == recipient.trim().toLowerCase(),
          orElse: () => null,
        );
    if (contact != null) return contact.phone as String;
    // Treat raw numeric-looking input as a phone number.
    if (RegExp(r'^[+\d][\d\s\-()]{6,}$').hasMatch(recipient)) {
      return recipient;
    }
    return '';
  }

  void _createSchedule() {
    final recipCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    DateTime when = DateTime.now().add(const Duration(hours: 1));
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) => Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: GlassSheet(title: 'Schedule SMS', children: [
            TextField(
                controller: recipCtrl,
                decoration: const InputDecoration(
                    labelText: 'Recipient name or number')),
            const SizedBox(height: 10),
            TextField(
                controller: msgCtrl,
                maxLines: 3,
                decoration:
                    const InputDecoration(labelText: 'Message')),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.calendar_today_rounded,
                  color: context.cTxt),
              title:
                  Text('${when.day}/${when.month}/${when.year}  ${formatClock(when)}'),
              trailing: Icon(Icons.edit_rounded, size: 18),
              onTap: () async {
                final date = await showDatePicker(
                    context: sheetCtx,
                    initialDate: when,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now()
                        .add(const Duration(days: 365)));
                if (date == null || !sheetCtx.mounted) return;
                final time = await showTimePicker(
                    context: sheetCtx,
                    initialTime: TimeOfDay.fromDateTime(when));
                if (time == null) return;
                setSheet(() => when = DateTime(
                    date.year, date.month, date.day, time.hour, time.minute));
              },
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: context.cAccent,
                    foregroundColor: Colors.white),
                onPressed: () {
                  if (recipCtrl.text.trim().isEmpty ||
                      msgCtrl.text.trim().isEmpty) {
                    return;
                  }
                  final recipient = recipCtrl.text.trim();
                  data.addScheduled(ScheduledMessage(
                    id: 'sm${DateTime.now().microsecondsSinceEpoch}',
                    recipient: recipient,
                    phone: _resolvePhone(recipient),
                    message: msgCtrl.text.trim(),
                    when: when,
                  ));
                  Navigator.pop(sheetCtx);
                },
                child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Schedule')),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: data,
      builder: (context, _) {
        final items = List.of(data.scheduledMessages)
          ..sort((a, b) => a.when.compareTo(b.when));
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
              title: Text('Scheduled SMS',
                  style: TextStyle(
                      color: context.cTxt, fontWeight: FontWeight.w800))),
          floatingActionButton: GlassFab(
            onPressed: _createSchedule,
            icon: Icons.add_alarm_rounded,
          ),
          body: items.isEmpty
              ? Center(
                  child: Text('No scheduled messages',
                      style:
                          TextStyle(color: context.cSoft)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                  children: items
                      .map((it) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: GlassCard(
                              child: Row(children: [
                                Icon(
                                    it.when.isBefore(DateTime.now())
                                        ? Icons.schedule_rounded
                                        : Icons.schedule_send_rounded,
                                    color: context.cTxt),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(it.recipient,
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: context.cTxt)),
                                        Text(it.message,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 12.5,
                                                color: Colors.black
                                                    .withValues(alpha: 0.54))),
                                        Text(
                                            '${it.when.day}/${it.when.month}/${it.when.year} · ${formatClock(it.when)}',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.black
                                                    .withValues(alpha: 0.38))),
                                      ]),
                                ),
                                IconButton(
                                    icon: Icon(Icons.close_rounded,
                                        color: kFailRed),
                                    onPressed: () =>
                                        data.deleteScheduled(it.id)),
                              ]),
                            ),
                          ))
                      .toList()),
        );
      },
    );
  }
}

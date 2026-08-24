import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';
import 'package:flutter/services.dart';

import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../models/group.dart';
import '../../models/message.dart';
import '../../models/sim_profile.dart';
import '../../services/app_data.dart';
import '../../services/helpers.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_sheet.dart';
import '../contacts/contact_detail_screen.dart';
import 'pick_contact_screen.dart';

class ConversationScreen extends StatefulWidget {
  final String conversationId;
  const ConversationScreen({super.key, required this.conversationId});

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final AppData data = AppData.instance;
  late ConversationModel convo;
  final _ctrl = TextEditingController();
  SimProfile selectedSim = SmsPlatformBridge.availableSims.first;
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    convo =
        data.conversations.firstWhere((c) => c.id == widget.conversationId);
    _ctrl.text = convo.draft;
    selectedSim = data.resolveDefaultSim();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  @override
  void dispose() {
    if (data.autoSaveDrafts) {
      data.setDraft(convo, _ctrl.text);
    }
    _ctrl.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Future<void> _persistAll() async {
    await data.persistConversation(convo);
    await data.persistMessages(convo);
    data.broadcast();
  }

  Future<MessageStatus> _dispatch(String body) async {
    var result = await SmsPlatformBridge.sendSms(
        to: convo.phoneNumber, body: body, simId: selectedSim.id);
    if (result == MessageStatus.failed && data.autoRetry) {
      result = await SmsPlatformBridge.sendSms(
          to: convo.phoneNumber, body: body, simId: selectedSim.id);
    }
    return result;
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    final msg = SmsMessageModel(
      id: 'm${DateTime.now().microsecondsSinceEpoch}',
      body: text,
      direction: MessageDirection.outgoing,
      status: MessageStatus.pending,
      timestamp: DateTime.now(),
      simLabel: selectedSim.label,
    );
    setState(() {
      convo.messages.add(msg);
      convo.draft = '';
      _ctrl.clear();
    });
    _scrollToEnd();

    msg.status = MessageStatus.sending;
    await _persistAll();
    if (!mounted) return;
    setState(() {});

    final result = await _dispatch(text);
    if (!mounted) return;
    setState(() => msg.status = result);
    await _persistAll();

    if (data.deliveryReports && result == MessageStatus.sent) {
      Future.delayed(const Duration(seconds: 2), () async {
        msg.status = MessageStatus.delivered;
        await _persistAll();
        if (mounted &&
            data.notifyDelivered &&
            ModalRoute.of(context)?.isCurrent == true) {
          setState(() {});
        }
      });
    }
  }

  Future<void> _retry(SmsMessageModel msg) async {
    setState(() => msg.status = MessageStatus.sending);
    final result = await SmsPlatformBridge.sendSms(
        to: convo.phoneNumber, body: msg.body, simId: selectedSim.id);
    if (!mounted) return;
    setState(() => msg.status = result);
    await _persistAll();
  }

  int get _charCount => _ctrl.text.length;
  int get _segCount => smsSegmentCount(_ctrl.text);

  @override
  Widget build(BuildContext context) {
    final wa =
        SmsPlatformBridge.whatsAppAvailability(convo.phoneNumber,
            detectionEnabled: data.whatsAppDetectionEnabled);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            GestureDetector(
              onTap: () => _openContactDetail(),
              child: avatarFor(convo.contactName, convo.avatarColor,
                  radius: 18, saved: convo.isSaved),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    convo.isSaved ? convo.contactName : convo.phoneNumber,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: context.cTxt),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(convo.phoneNumber,
                      style:
                          TextStyle(fontSize: 11, color: context.cFaint)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
              icon: Icon(Icons.call_rounded, color: context.cTxt),
              onPressed: () =>
                  showGlassSnack(context, 'Calling ${convo.phoneNumber}…',
                      icon: Icons.call_rounded)),
          if (wa == true)
            IconButton(
                icon: Icon(Icons.chat_rounded, color: kSuccessGreen),
                tooltip: 'Open WhatsApp',
                onPressed: () => showGlassSnack(
                    context, 'Opening WhatsApp chat…',
                    icon: Icons.chat_rounded)),
          IconButton(
              icon: Icon(Icons.more_vert_rounded,
                  color: context.cTxt),
              onPressed: _showInfo),
        ],
      ),
      body: Column(
        children: [
          if (wa != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: context.cFaint.o(0.16),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(
                      wa ? 'WhatsApp available' : 'WhatsApp unavailable',
                      style: TextStyle(
                          fontSize: 11,
                          color: wa ? kSuccessGreen : context.cSoft,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              itemCount: convo.messages.length,
              itemBuilder: (context, i) => MessageBubble(
                msg: convo.messages[i],
                onRetry: () => _retry(convo.messages[i]),
                onForward: () => _forward(convo.messages[i]),
                onDelete: () async {
                  setState(() => convo.messages.remove(convo.messages[i]));
                  await _persistAll();
                },
              ),
            ),
          ),
          _buildComposer(context),
        ],
      ),
    );
  }

  void _openContactDetail() {
    final contact = data.contacts.cast<ContactModel?>().firstWhere(
          (c) => normalizePhone(c!.phone) == normalizePhone(convo.phoneNumber),
          orElse: () => null,
        );
    if (contact != null) {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  ContactDetailScreen(contactId: contact.id)));
    } else {
      showGlassSheet(context, title: convo.phoneNumber, children: [
        GlassSheetAction(
            icon: Icons.person_add_rounded,
            label: 'Save as new contact',
            onTap: () => _saveNumberAsContact()),
      ]);
    }
  }

  void _saveNumberAsContact() {
    final nameCtrl = TextEditingController(text: convo.contactName);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: context.cSurface.o(0.95),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('New Contact',
            style: TextStyle(
                color: context.cTxt, fontWeight: FontWeight.w800)),
        content: TextField(
            controller: nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Full name')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: context.cAccent,
                foregroundColor: Colors.white),
            onPressed: () {
              final name = nameCtrl.text.trim().isEmpty
                  ? convo.phoneNumber
                  : nameCtrl.text.trim();
              data.upsertContact(ContactModel(
                id: 'ct${DateTime.now().microsecondsSinceEpoch}',
                name: name,
                phone: convo.phoneNumber,
                avatarColor: convo.avatarColor,
              ));
              Navigator.pop(dialogCtx);
              showGlassSnack(context, '$name saved');
            },
            child: Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _forward(SmsMessageModel msg) async {
    final contact = await Navigator.push<ContactModel>(
      context,
      MaterialPageRoute(builder: (_) => const PickContactScreen()),
    );
    if (!mounted || contact == null) return;
    final target = data.ensureConversation(contact.name,
        phone: contact.phone, saved: contact.saved);
    final status = await SmsPlatformBridge.sendSms(
        to: target.phoneNumber,
        body: msg.body,
        simId: data.resolveDefaultSim().id);
    await data.appendOutgoingRecord(
        target, msg.body, data.resolveDefaultSim().label, status);
    if (!mounted) return;
    showGlassSnack(context, 'Message forwarded', icon: Icons.forward_rounded);
  }

  Widget _buildComposer(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: GlassCard(
        radius: 22,
        opacity: 0.7,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: _pickSim,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                        color: kAccentDarkBlue.o(0.1),
                        borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.sim_card_rounded,
                          size: 14, color: context.cTxt),
                      const SizedBox(width: 4),
                      Text(selectedSim.label,
                          style: TextStyle(
                              fontSize: 11.5,
                              color: context.cTxt,
                              fontWeight: FontWeight.w700)),
                      Icon(Icons.arrow_drop_down_rounded,
                          size: 16, color: context.cTxt),
                    ]),
                  ),
                ),
                const Spacer(),
                Text('$_charCount chars · SMS: $_segCount',
                    style: TextStyle(
                        fontSize: 10.5, color: context.cFaint)),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                    icon: Icon(Icons.attach_file_rounded,
                        color: context.cTxt),
                    onPressed: () => showGlassSnack(
                        context, 'Attachments not supported over SMS',
                        icon: Icons.info_outline_rounded)),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    minLines: 1,
                    maxLines: 5,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                        hintText: 'Type a message…',
                        border: InputBorder.none,
                        isCollapsed: true),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: _send,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                     decoration: BoxDecoration(
                         color: context.cAccent, shape: BoxShape.circle),
                     child: Icon(Icons.send_rounded,
                         color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _pickSim() {
    showGlassSheet(
      context,
      title: 'Send using',
      children: SmsPlatformBridge.availableSims
          .map((s) => GlassSheetAction(
                icon: Icons.sim_card_rounded,
                label: '${s.label} — ${s.carrierName}',
                onTap: () => setState(() => selectedSim = s),
              ))
          .toList(),
    );
  }

  void _showInfo() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSheet(title: 'Conversation', children: [
        GlassSheetAction(
            icon: Icons.push_pin_rounded,
            label: convo.pinned ? 'Unpin conversation' : 'Pin conversation',
            onTap: () {
              convo.pinned = !convo.pinned;
              _persistAll();
            }),
        GlassSheetAction(
            icon: Icons.notifications_off_rounded,
            label: convo.muted ? 'Unmute' : 'Mute notifications',
            onTap: () {
              convo.muted = !convo.muted;
              _persistAll();
            }),
        GlassSheetAction(icon: Icons.archive_rounded, label: 'Archive conversation',
            onTap: () {
              convo.archived = true;
              _persistAll();
              Navigator.pop(context);
            }),
        GlassSheetAction(icon: Icons.group_add_rounded, label: 'Add number to group',
            onTap: () => _addNumberToGroup()),
        GlassSheetAction(
          icon: Icons.block_rounded,
          label: 'Block number',
          color: kFailRed,
          onTap: () {
            convo.blocked = true;
            data.blockNumber(convo.phoneNumber).then((_) {
              if (mounted) Navigator.pop(context);
            });
          },
        ),
        GlassSheetAction(
          icon: Icons.delete_outline_rounded,
          label: 'Delete conversation',
          color: kFailRed,
          onTap: () {
            final id = convo.id;
            Navigator.pop(context);
            Navigator.pop(context);
            data.deleteConversation(id);
          },
        ),
      ]),
    );
  }

  Future<void> _addNumberToGroup() async {
    Navigator.pop(context);
    showGlassSheet(
      context,
      title: 'Choose a group',
      children: data.groups
          .map((g) => GlassSheetAction(
                icon: Icons.groups_rounded,
                label: g.name,
                onTap: () {
                  g.members.add(GroupMemberModel(
                      id: 'gm${DateTime.now().microsecondsSinceEpoch}',
                      name: convo.contactName,
                      phone: convo.phoneNumber,
                      saved: convo.isSaved));
                  data.upsertGroup(g);
                  showGlassSnack(context, 'Added to ${g.name}');
                },
              ))
          .toList(),
    );
  }
}

class MessageBubble extends StatelessWidget {
  final SmsMessageModel msg;
  final VoidCallback onRetry;
  final VoidCallback onForward;
  final VoidCallback onDelete;

  const MessageBubble({
    super.key,
    required this.msg,
    required this.onRetry,
    required this.onForward,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final out = msg.direction == MessageDirection.outgoing;
    return Align(
      alignment: out ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showMessageActions(context),
        child: Container(
          constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.74),
          margin: const EdgeInsets.symmetric(vertical: 5),
          child: ClipRRect(
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(out ? 18 : 4),
              bottomRight: Radius.circular(out ? 4 : 18),
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: out
                      ? kAccentDarkBlue.o(0.88)
                      : context.isDark
                          ? kSurfaceDark.o(0.85)
                          : Colors.white.o(0.75),
                  border: Border.all(
                      color: context.isDark
                          ? Colors.white.o(0.14)
                          : Colors.white.o(0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(msg.body,
                        style: TextStyle(
                             color: out
                                 ? Colors.white
                                 : (context.isDark ? Colors.white : Colors.black87),
                            fontSize: 14.5,
                            height: 1.3)),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (msg.status == MessageStatus.failed && out)
                          GestureDetector(
                            onTap: onRetry,
                            child: const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Text('Retry',
                                  style: TextStyle(
                                      color: kFailRed,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      decoration:
                                          TextDecoration.underline)),
                            ),
                          ),
                        Text(formatClock(msg.timestamp),
                            style: TextStyle(
                                fontSize: 10.5,
                                color: out
                                    ? Colors.white70
                                    : context.cFaint)),
                        if (out) ...[
                          const SizedBox(width: 4),
                          statusIcon(msg.status, size: 14, onBubble: true),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showMessageActions(BuildContext context) {
    showGlassSheet(context, children: [
      GlassSheetAction(
          icon: Icons.copy_rounded,
          label: 'Copy',
          onTap: () =>
              Clipboard.setData(ClipboardData(text: msg.body))),
      GlassSheetAction(
          icon: Icons.forward_rounded, label: 'Forward', onTap: onForward),
      GlassSheetAction(
          icon: Icons.info_outline_rounded,
          label: 'View details',
          onTap: () => _showDetails(context)),
      GlassSheetAction(
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
          color: kFailRed,
          onTap: onDelete),
    ]);
  }

  void _showDetails(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.cSurface.o(0.92),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Message Details',
            style: TextStyle(
                color: context.cTxt, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow(context, 'Status', statusLabel(msg.status)),
            _detailRow(context, 'Sent', formatClock(msg.timestamp)),
            _detailRow(context, 'SIM', msg.simLabel),
            _detailRow(context, 'Direction',
                msg.direction == MessageDirection.outgoing ? 'Outgoing' : 'Incoming'),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close'))
        ],
      ),
    );
  }

  Widget _detailRow(BuildContext context, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(
              width: 80,
              child: Text(k,
                  style: TextStyle(
                      color: context.cFaint, fontSize: 12))),
          Expanded(
              child:
                  Text(v, style: TextStyle(fontSize: 12.5))),
        ]),
      );
}

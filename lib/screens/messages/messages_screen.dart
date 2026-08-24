import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../models/group.dart';
import '../../models/message.dart';
import '../../services/app_data.dart';
import '../../services/helpers.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_search_field.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/section_label.dart';
import 'archived_screen.dart';
import 'blocked_numbers_screen.dart';
import 'conversation_screen.dart';
import 'pick_contact_screen.dart';
import '../scheduled/scheduled_sms_screen.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final AppData data = AppData.instance;
  String filter = 'All';
  String query = '';
  final _searchCtrl = TextEditingController();

  static const List<String> filters = [
    'All',
    'Unread',
    'Read',
    'Sent',
    'Failed',
    'Pending',
    'Drafts'
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ConversationModel> get filtered {
    var list =
        data.conversations.where((c) => !c.archived && !c.blocked).toList();

    if (query.trim().isNotEmpty) {
      final q = query.toLowerCase();
      list = list
          .where((c) =>
              c.contactName.toLowerCase().contains(q) ||
              c.phoneNumber.contains(q) ||
              (c.lastMessage?.body.toLowerCase().contains(q) ?? false))
          .toList();
    }

    switch (filter) {
      case 'Unread':
        list = list.where((c) => c.unreadCount > 0).toList();
      case 'Read':
        list = list.where((c) => c.unreadCount == 0).toList();
      case 'Sent':
        list = list
            .where((c) => c.lastMessage?.direction == MessageDirection.outgoing)
            .toList();
      case 'Failed':
        list = list
            .where((c) => c.messages.any((m) => m.status == MessageStatus.failed))
            .toList();
      case 'Pending':
        list = list
            .where((c) => c.messages.any(
                (m) => m.status == MessageStatus.pending ||
                    m.status == MessageStatus.sending))
            .toList();
      case 'Drafts':
        list = list.where((c) => c.draft.trim().isNotEmpty).toList();
    }

    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final at = a.lastMessage?.timestamp ?? DateTime(2000);
      final bt = b.lastMessage?.timestamp ?? DateTime(2000);
      return bt.compareTo(at);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: data,
      builder: (context, _) {
        final pinned = filtered.where((c) => c.pinned).toList();
        final others = filtered.where((c) => !c.pinned).toList();

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text('JerrySMS',
                style: TextStyle(
                    fontWeight: FontWeight.w800, color: context.cTxt)),
            actions: [
              IconButton(
                icon: Icon(Icons.archive_outlined,
                    color: context.cTxt),
                tooltip: 'Archived',
                onPressed: () async {
                  await Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ArchivedScreen()));
                  setState(() {});
                },
              ),
              IconButton(
                icon:
                    Icon(Icons.more_vert_rounded, color: context.cTxt),
                onPressed: _openMenu,
              ),
            ],
          ),
          floatingActionButton: GlassFab(
            onPressed: () async {
              final contact = await Navigator.push<ContactModel>(
                context,
                MaterialPageRoute(builder: (_) => const PickContactScreen()),
              );
              if (!mounted || contact == null) return;
              final convo = data.ensureConversation(contact.name,
                  phone: contact.phone, saved: contact.saved);
              await _openConversation(convo);
              setState(() {});
            },
            icon: Icons.mode_comment_rounded,
            label: 'New Conversation',
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            children: [
              GlassSearchField(
                  hint: 'Search contacts, numbers, messages…',
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => query = v)),
              const SizedBox(height: 12),
              FilterChipsRow(
                  options: filters,
                  selected: filter,
                  onSelect: (f) => setState(() => filter = f)),
              if (pinned.isNotEmpty) ...[
                const SectionLabel('Pinned', icon: Icons.push_pin_rounded),
                ...pinned.map((c) => ConvoTile(
                    convo: c,
                    onTap: () => _openConversation(c),
                    onLongPress: () => _showConvoActions(c))),
              ],
              const SectionLabel('Conversations', icon: Icons.forum_rounded),
              if (others.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                      child: Text('No conversations match this filter',
                          style: TextStyle(
                              color: context.cSoft))),
                ),
              ...others.map((c) => ConvoTile(
                  convo: c,
                  onTap: () => _openConversation(c),
                  onLongPress: () => _showConvoActions(c))),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openConversation(ConversationModel c) async {
    final navigator = Navigator.of(context);
    if (data.markReadOnOpen && c.unreadCount > 0) {
      await data.markConversationRead(c);
      if (mounted) setState(() {});
    }
    await navigator.push(MaterialPageRoute(
        builder: (_) => ConversationScreen(conversationId: c.id)));
    if (mounted) setState(() {});
  }

  void _showConvoActions(ConversationModel c) {
    showGlassSheet(context, children: [
      GlassSheetAction(
          icon: Icons.push_pin_rounded,
          label: c.pinned ? 'Unpin' : 'Pin',
          onTap: () {
            c.pinned = !c.pinned;
            data.persistConversation(c).then((_) => data.broadcast());
          }),
      GlassSheetAction(
          icon: Icons.notifications_off_rounded,
          label: c.muted ? 'Unmute' : 'Mute',
          onTap: () {
            c.muted = !c.muted;
            data.persistConversation(c).then((_) => data.broadcast());
          }),
      GlassSheetAction(
          icon: Icons.mark_email_read_rounded,
          label: c.unreadCount > 0 ? 'Mark as read' : 'Mark as unread',
          onTap: () async {
            if (c.unreadCount > 0) {
              await data.markConversationRead(c);
            } else {
              c.unreadCount = 1;
              await data.persistConversation(c);
              data.broadcast();
            }
          }),
      GlassSheetAction(
          icon: Icons.archive_rounded,
          label: 'Archive',
          onTap: () {
            c.archived = true;
            data.persistConversation(c).then((_) => data.broadcast());
          }),
      GlassSheetAction(
          icon: Icons.block_rounded,
          label: 'Block number',
          onTap: () {
            c.blocked = true;
            data.blockNumber(c.phoneNumber);
          }),
      GlassSheetAction(
          icon: Icons.group_add_rounded,
          label: 'Add to group',
          onTap: () => _addToGroupFlow(c)),
      GlassSheetAction(
        icon: Icons.delete_outline_rounded,
        label: 'Delete conversation',
        color: kFailRed,
        onTap: () => data.deleteConversation(c.id),
      ),
    ]);
  }

  void _addToGroupFlow(ConversationModel c) {
    showGlassSheet(
      context,
      title: 'Add to group',
      children: data.groups
          .map((g) => GlassSheetAction(
                icon: Icons.groups_rounded,
                label: g.name,
                onTap: () {
                  g.members.add(GroupMemberModel(
                      id: 'gm${DateTime.now().microsecondsSinceEpoch}',
                      name: c.contactName,
                      phone: c.phoneNumber,
                      saved: c.isSaved));
                  data.upsertGroup(g);
                  if (mounted) {
                    showGlassSnack(context, 'Added to ${g.name}');
                  }
                },
              ))
          .toList(),
    );
  }

  void _openMenu() {
    showGlassSheet(context, children: [
      GlassSheetAction(
          icon: Icons.mark_chat_read_rounded,
          label: 'Mark all as read',
          onTap: () {
            for (final c in data.conversations) {
              if (c.unreadCount > 0) data.markConversationRead(c);
            }
          }),
      GlassSheetAction(
          icon: Icons.schedule_send_rounded,
          label: 'Scheduled SMS',
          onTap: () {
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ScheduledSmsScreen()));
          }),
      GlassSheetAction(
          icon: Icons.block_rounded,
          label: 'Blocked numbers',
          onTap: () {
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const BlockedNumbersScreen()));
          }),
    ]);
  }
}

class ConvoTile extends StatelessWidget {
  final ConversationModel convo;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const ConvoTile({
    super.key,
    required this.convo,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final data = AppData.instance;
    final last = convo.lastMessage;
    final unread = convo.unreadCount > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        onTap: onTap,
        opacity: unread ? 0.72 : 0.5,
        padding: const EdgeInsets.all(12),
        child: InkWell(
          onLongPress: onLongPress,
          onTap: onTap,
          child: Row(
            children: [
              avatarFor(convo.contactName, convo.avatarColor,
                  saved: convo.isSaved),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (convo.pinned)
                          Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.push_pin_rounded, size: 13, color: context.cTxt)),
                        Expanded(
                          child: Text(
                            convo.isSaved ? convo.contactName : convo.phoneNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontWeight:
                                    unread ? FontWeight.w800 : FontWeight.w600,
                                fontSize: 15,
                                color: context.cTxt),
                          ),
                        ),
                        if (convo.muted)
                          Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.notifications_off_rounded, size: 13, color: context.cFaint)),
                        Text(
                          last != null ? formatRelativeDay(last.timestamp) : '',
                          style: TextStyle(
                              fontSize: 11.5,
                              color: unread ? context.cAccent : context.cFaint,
                              fontWeight:
                                  unread ? FontWeight.w700 : FontWeight.w400),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (last != null &&
                            last.direction == MessageDirection.outgoing)
                          Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: statusIcon(last.status, size: 14, dark: context.isDark)),
                        Expanded(
                          child: Text(
                            previewText(data, last),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: convo.draft.isNotEmpty
                                  ? kFailRed
                                  : (unread
                                      ? (context.isDark
                                          ? Colors.white
                                          : Colors.black87)
                                      : context.cSoft),
                              fontWeight:
                                  unread ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                                color: context.cTxt,
                                borderRadius: BorderRadius.circular(20)),
                            child: Text('${convo.unreadCount}',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700)),
                          ),
                      ],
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

  String previewText(AppData data, dynamic last) {
    if (convo.draft.isNotEmpty) return 'Draft: ${convo.draft}';
    if (last == null) return 'No messages yet';
    if (data.hidePreview) return '•••';
    return last.body as String;
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/adaptive.dart';

import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../models/group.dart';
import '../../models/message.dart';
import '../../services/app_data.dart';
import '../../services/helpers.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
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

  List<ConversationModel>? _filteredCache;
  int _cacheRevision = -1;
  String _cacheQuery = '';
  String _cacheFilter = '';
  bool _didInitialStagger = false;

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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _didInitialStagger = true);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ConversationModel> get filtered {
    final revision = data.revision.value;
    if (_filteredCache != null &&
        revision == _cacheRevision &&
        query == _cacheQuery &&
        filter == _cacheFilter) {
      return _filteredCache!;
    }

    var list =
        data.conversations.where((c) => !c.archived && !c.blocked).toList();

    if (query.trim().isNotEmpty) {
      final q = query.toLowerCase();
      list = list
          .where((c) =>
              data.conversationTitle(c).toLowerCase().contains(q) ||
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
            .where((c) => c.messages.any((m) =>
                m.status == MessageStatus.pending ||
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

    _filteredCache = list;
    _cacheRevision = revision;
    _cacheQuery = query;
    _cacheFilter = filter;
    return list;
  }

  List<_ListItem> _buildItems(
    List<ConversationModel> pinned,
    List<ConversationModel> others,
  ) {
    final items = <_ListItem>[];
    for (final c in pinned) {
      items.add(_ListItem.conversation(c, items.length));
    }
    if (pinned.isNotEmpty) {
      items.insert(0, _ListItem.header('Pinned'));
    }
    items.add(_ListItem.header('Conversations'));
    if (others.isEmpty) {
      items.add(const _ListItem.empty());
    } else {
      for (final c in others) {
        items.add(_ListItem.conversation(c, items.length));
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text('JerrySMS',
            style: TextStyle(
                fontWeight: FontWeight.w800, color: context.cTxt)),
        actions: [
          IconButton(
            icon: Icon(Icons.archive_outlined, color: context.cTxt),
            tooltip: 'Archived',
            onPressed: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ArchivedScreen()));
              if (mounted) setState(() {});
            },
          ),
          IconButton(
            icon: Icon(Icons.more_vert_rounded, color: context.cTxt),
            tooltip: 'More options',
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
          if (mounted) setState(() {});
        },
        icon: Icons.mode_comment_rounded,
        label: 'New Conversation',
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: data.revision,
        builder: (context, _, _) {
          final pinned = filtered.where((c) => c.pinned).toList();
          final others = filtered.where((c) => !c.pinned).toList();
          final items = _buildItems(pinned, others);

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            itemCount: items.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return GlassSearchField(
                    hint: 'Search contacts, numbers, messages.',
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => query = v));
              }
              if (index == 1) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12, top: 12),
                  child: FilterChipsRow(
                      options: filters,
                      selected: filter,
                      onSelect: (f) {
                        HapticFeedback.selectionClick();
                        setState(() => filter = f);
                      }),
                );
              }
              final item = items[index - 2];
              switch (item.kind) {
                case _ListItemKind.header:
                  return SectionLabel(item.label!, icon: item.icon!);
                case _ListItemKind.empty:
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                        child: Text('No conversations match this filter',
                            style: TextStyle(color: context.cSoft))),
                  );
                case _ListItemKind.conversation:
                  return _buildConvoTile(item.conversation!, item.order, reduceMotion);
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildConvoTile(ConversationModel c, int order, bool reduceMotion) {
    final shouldStagger = !_didInitialStagger && order < 8 && !reduceMotion;
    final child = _SwipeConvoTile(
      key: ValueKey(c.id),
      convo: c,
      onTap: () => _openConversation(c),
      onLongPress: () => _showConvoActions(c),
      onPinToggle: () => _togglePin(c),
      onArchive: () => _archiveConversation(c),
      onDelete: () => _deleteConversation(c),
      onToggleRead: () => _toggleRead(c),
    );
    if (!shouldStagger) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 200 + (order * 30)),
      curve: Curves.easeOutCubic,
      builder: (context, value, animChild) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 10),
          child: animChild,
        ),
      ),
      child: child,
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

  Future<void> _togglePin(ConversationModel c) async {
    c.pinned = !c.pinned;
    await data.persistConversation(c);
    data.broadcast();
  }

  Future<void> _toggleRead(ConversationModel c) async {
    if (c.unreadCount > 0) {
      await data.markConversationRead(c);
    } else {
      c.unreadCount = 1;
      await data.persistConversation(c);
      data.broadcast();
    }
  }

  Future<void> _archiveConversation(ConversationModel c) async {
    c.archived = true;
    await data.persistConversation(c);
    data.broadcast();
    if (!mounted) return;
    showGlassSnack(context, 'Conversation archived', icon: Icons.archive_rounded,
        actionLabel: 'Undo', onAction: () async {
      c.archived = false;
      await data.persistConversation(c);
      data.broadcast();
    });
  }

  Future<void> _deleteConversation(ConversationModel c) async {
    final id = c.id;
    await data.deleteConversation(id);
    if (!mounted) return;
    showGlassSnack(context, 'Conversation deleted',
        icon: Icons.delete_outline_rounded);
  }

  void _showConvoActions(ConversationModel c) {
    HapticFeedback.mediumImpact();
    showGlassSheet(context, children: [
      GlassSheetAction(
          icon: Icons.push_pin_rounded,
          label: c.pinned ? 'Unpin' : 'Pin',
          onTap: () => _togglePin(c)),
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
          onTap: () => _toggleRead(c)),
      GlassSheetAction(
          icon: Icons.archive_rounded,
          label: 'Archive',
          onTap: () => _archiveConversation(c)),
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
        onTap: () => _deleteConversation(c),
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
                      name: data.conversationTitle(c),
                      phone: c.phoneNumber,
                      saved: data.conversationIsSaved(c)));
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

enum _ListItemKind { header, conversation, empty }

class _ListItem {
  final _ListItemKind kind;
  final String? label;
  final IconData? icon;
  final ConversationModel? conversation;
  final int order;

  const _ListItem._(this.kind, this.label, this.icon, this.conversation, this.order);

  const _ListItem.empty()
      : kind = _ListItemKind.empty,
        label = null,
        icon = null,
        conversation = null,
        order = 0;

  factory _ListItem.header(String label, {IconData icon = Icons.forum_rounded}) =>
      _ListItem._(_ListItemKind.header, label, icon, null, 0);

  factory _ListItem.conversation(ConversationModel convo, int order) =>
      _ListItem._(_ListItemKind.conversation, null, null, convo, order);
}

class _SwipeConvoTile extends StatelessWidget {
  final ConversationModel convo;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onPinToggle;
  final VoidCallback onArchive;
  final VoidCallback onDelete;
  final VoidCallback onToggleRead;

  const _SwipeConvoTile({
    super.key,
    required this.convo,
    required this.onTap,
    required this.onLongPress,
    required this.onPinToggle,
    required this.onArchive,
    required this.onDelete,
    required this.onToggleRead,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey('swipe_${convo.id}'),
        direction: DismissDirection.horizontal,
        dismissThresholds: const {
          DismissDirection.startToEnd: 0.35,
          DismissDirection.endToStart: 0.35,
        },
        confirmDismiss: (direction) async {
          HapticFeedback.selectionClick();
          if (direction == DismissDirection.startToEnd) {
            showGlassSheet(context, title: 'Conversation', children: [
              GlassSheetAction(
                icon: Icons.push_pin_rounded,
                label: convo.pinned ? 'Unpin' : 'Pin',
                onTap: onPinToggle,
              ),
              GlassSheetAction(
                icon: Icons.mark_email_read_rounded,
                label: convo.unreadCount > 0 ? 'Mark as read' : 'Mark as unread',
                onTap: onToggleRead,
              ),
            ]);
            return false;
          }
          showGlassSheet(context, title: 'Conversation', children: [
            GlassSheetAction(
                icon: Icons.archive_rounded, label: 'Archive', onTap: onArchive),
            GlassSheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Delete conversation',
              color: kFailRed,
              onTap: onDelete,
            ),
          ]);
          return false;
        },
        background: _SwipeBg(
          alignment: Alignment.centerLeft,
          color: kAccentDarkBlueSoft.o(0.18),
          icon: Icons.push_pin_rounded,
          label: 'Pin / Read',
        ),
        secondaryBackground: _SwipeBg(
          alignment: Alignment.centerRight,
          color: kFailRed.o(0.12),
          icon: Icons.archive_rounded,
          label: 'Archive / Delete',
          iconColor: kFailRed,
        ),
        child: ConvoTile(
          convo: convo,
          onTap: onTap,
          onLongPress: onLongPress,
        ),
      ),
    );
  }
}

class _SwipeBg extends StatelessWidget {
  final Alignment alignment;
  final Color color;
  final IconData icon;
  final String label;
  final Color? iconColor;
  const _SwipeBg({
    required this.alignment,
    required this.color,
    required this.icon,
    required this.label,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = iconColor ?? context.cTxt;
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: c, size: 20),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12)),
        ],
      ),
    );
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
    // Resolve the display name from the live address book so renames and
    // synced device contacts always show the correct name here.
    final title = data.conversationTitle(convo);
    final saved = data.conversationIsSaved(convo);
    return Semantics(
      button: true,
      label:
          '$title. ${unread ? "$unread unread. " : ""}${last?.body ?? "No messages"}',
      child: GlassCard(
        onTap: onTap,
        onLongPress: onLongPress,
        blur: 0,
        opacity: unread ? 0.72 : 0.52,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Hero(
              tag: 'avatar_${convo.id}',
              child: avatarFor(title, convo.avatarColor, saved: saved),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (convo.pinned)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(Icons.push_pin_rounded,
                              size: 13, color: context.cTxt),
                        ),
                      Expanded(
                        child: Text(
                          title,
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
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Icon(Icons.notifications_off_rounded,
                              size: 13, color: context.cFaint),
                        ),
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
                          child: statusIcon(last.status,
                              size: 14, dark: context.isDark),
                        ),
                      Expanded(
                        child: Text(
                          previewText(data, last),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: convo.draft.isNotEmpty
                                ? kFailRed
                                : (unread ? context.cTxt : context.cSoft),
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
                              color: context.cAccent,
                              borderRadius: BorderRadius.circular(20)),
                          child: Text('${convo.unreadCount}',
                              style: const TextStyle(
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
    );
  }

  String previewText(AppData data, dynamic last) {
    if (convo.draft.isNotEmpty) return 'Draft: ${convo.draft}';
    if (last == null) return 'No messages yet';
    if (data.hidePreview) return 'Message hidden';
    return last.body as String;
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/adaptive.dart';

import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../models/group.dart';
import '../../models/message.dart';
import '../../models/sim_profile.dart';
import '../../services/app_data.dart';
import '../../services/helpers.dart';
import '../../services/sms_platform_bridge.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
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

/// A row in the message list: either a day separator or a message.
class _ChatRow {
  final DateTime? date;
  final SmsMessageModel? msg;

  /// Whether the message opens/closes a run of consecutive same-sender
  /// messages. Drives bubble corner shaping and vertical rhythm.
  final bool firstInGroup;
  final bool lastInGroup;

  const _ChatRow.separator(this.date)
      : msg = null,
        firstInGroup = true,
        lastInGroup = true;

  const _ChatRow.message(this.msg,
      {this.firstInGroup = true, this.lastInGroup = true})
      : date = null;

  bool get isSeparator => msg == null;
}

class _ConversationScreenState extends State<ConversationScreen>
    with SingleTickerProviderStateMixin {
  final AppData data = AppData.instance;
  late ConversationModel convo;
  final _ctrl = TextEditingController();
  final _draftText = ValueNotifier<String>('');
  final _inputFocus = FocusNode();
  SimProfile selectedSim = SmsPlatformBridge.availableSims.first;
  final _scrollCtrl = ScrollController();
  bool _showScrollToLatest = false;
  final Set<String> _animatedMessageIds = <String>{};

  /// Message currently being replied to (null when composing a fresh message).
  SmsMessageModel? _replyTo;

  // In-conversation search state.
  bool _searchOpen = false;
  final _searchCtrl = TextEditingController();
  String _highlightQuery = '';
  List<String> _matchIds = <String>[];
  int _matchIndex = 0;

  // Multi-select state (bulk copy / forward / star / delete).
  final Set<String> _selectedIds = <String>{};
  bool get _selectionMode => _selectedIds.isNotEmpty;

  // Emoji picker panel visibility (inline, above the composer).
  bool _emojiOpen = false;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.micro,
  );

  @override
  void initState() {
    super.initState();
    convo = data.conversations.firstWhere((c) => c.id == widget.conversationId);
    _ctrl.text = convo.draft;
    _draftText.value = convo.draft;
    selectedSim = data.resolveDefaultSim();
    _animatedMessageIds.addAll(convo.messages.map((m) => m.id));
    _scrollCtrl.addListener(_onScroll);
    _inputFocus.addListener(_onFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd(animated: false));
  }

  @override
  void dispose() {
    if (data.autoSaveDrafts) {
      data.setDraft(convo, _ctrl.text);
    }
    _scrollCtrl.removeListener(_onScroll);
    _inputFocus.removeListener(_onFocusChanged);
    _ctrl.dispose();
    _draftText.dispose();
    _searchCtrl.dispose();
    _inputFocus.dispose();
    _pulse.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Typing should dismiss the emoji panel, mirroring a native keyboard.
  void _onFocusChanged() {
    if (_inputFocus.hasFocus && _emojiOpen && mounted) {
      setState(() => _emojiOpen = false);
    }
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final distanceFromBottom = _scrollCtrl.position.maxScrollExtent - _scrollCtrl.offset;
    final shouldShow = distanceFromBottom > 120;
    if (shouldShow != _showScrollToLatest && mounted) {
      setState(() => _showScrollToLatest = shouldShow);
    }
  }

  void _scrollToEnd({bool animated = true}) {
    if (!_scrollCtrl.hasClients) return;
    final target = _scrollCtrl.position.maxScrollExtent;
    if (!animated || AppMotion.reduceMotion(context)) {
      _scrollCtrl.jumpTo(target);
      return;
    }
    _scrollCtrl.animateTo(
      target,
      duration: AppMotion.standard,
      curve: AppMotion.enter,
    );
  }

  /// Approximate-scrolls to a message. Per-row GlobalKeys were removed because
  /// they can be duplicated when a lazy list recycles offscreen rows.
  void _scrollToMessage(String id) {
    final idx = convo.messages.indexWhere((m) => m.id == id);
    if (idx < 0 || !_scrollCtrl.hasClients) return;
    final ratio = idx / math.max(1, convo.messages.length - 1);
    final target = _scrollCtrl.position.maxScrollExtent * ratio;
    _scrollCtrl.animateTo(
      target.clamp(0.0, _scrollCtrl.position.maxScrollExtent),
      duration: AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.standard,
      curve: AppMotion.enter,
    );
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

  String _replyPreviewFor(SmsMessageModel msg) {
    final who = msg.direction == MessageDirection.outgoing ? 'You' : convo.contactName;
    final text = msg.body.replaceAll('\n', ' ');
    final clipped = text.length > 90 ? '${text.substring(0, 90)}…' : text;
    return '$who: $clipped';
  }

  void _startReply(SmsMessageModel msg) {
    HapticFeedback.selectionClick();
    setState(() => _replyTo = msg);
    _inputFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    if (!AppMotion.reduceMotion(context)) _pulse.forward(from: 0);
    final reply = _replyTo;
    final msg = SmsMessageModel(
      id: 'm${DateTime.now().microsecondsSinceEpoch}',
      body: text,
      direction: MessageDirection.outgoing,
      status: MessageStatus.pending,
      timestamp: DateTime.now(),
      simLabel: selectedSim.label,
      replyToId: reply?.id,
      replyPreview: reply == null ? null : _replyPreviewFor(reply),
    );
    setState(() {
      convo.messages.add(msg);
      convo.draft = '';
      _ctrl.clear();
      _draftText.value = '';
      _replyTo = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());

    msg.status = MessageStatus.sending;
    await _persistAll();
    if (!mounted) return;
    setState(() {});

    final result = await _dispatch(text);
    if (!mounted) return;
    setState(() => msg.status = result);
    if (result == MessageStatus.failed) {
      HapticFeedback.mediumImpact();
      if (data.notifyFailed) {
        showGlassSnack(context, 'Message failed to send',
            icon: Icons.error_outline_rounded);
      }
    } else if (result == MessageStatus.delivered) {
      HapticFeedback.selectionClick();
    }
    await _persistAll();

    if (data.deliveryReports && result == MessageStatus.sent) {
      Future.delayed(const Duration(seconds: 2), () async {
        if (!mounted) return;
        msg.status = MessageStatus.delivered;
        await _persistAll();
        if (mounted && data.notifyDelivered && ModalRoute.of(context)?.isCurrent == true) {
          HapticFeedback.selectionClick();
          setState(() {});
        }
      });
    }
  }

  Future<void> _retry(SmsMessageModel msg) async {
    HapticFeedback.lightImpact();
    setState(() => msg.status = MessageStatus.sending);
    final result = await SmsPlatformBridge.sendSms(
        to: convo.phoneNumber, body: msg.body, simId: selectedSim.id);
    if (!mounted) return;
    setState(() => msg.status = result);
    if (result == MessageStatus.failed) HapticFeedback.mediumImpact();
    await _persistAll();
  }

  // --------------------------------------------------------------- search

  void _openSearch() {
    setState(() => _searchOpen = true);
  }

  void _closeSearch() {
    setState(() {
      _searchOpen = false;
      _searchQueryClear();
    });
    _searchCtrl.clear();
    FocusScope.of(context).unfocus();
  }

  void _searchQueryClear() {
    _highlightQuery = '';
    _matchIds = <String>[];
    _matchIndex = 0;
  }

  void _onSearchChanged(String raw) {
    final q = raw.trim();
    setState(() {
      _highlightQuery = q;
      _matchIds = q.isEmpty
          ? <String>[]
          : convo.messages
              .where((m) => m.body.toLowerCase().contains(q.toLowerCase()))
              .map((m) => m.id)
              .toList();
      _matchIndex = 0;
    });
    if (_matchIds.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToMessage(_matchIds.first);
      });
    }
  }

  void _gotoMatch(int delta) {
    if (_matchIds.isEmpty) return;
    setState(() {
      _matchIndex = (_matchIndex + delta) % _matchIds.length;
      if (_matchIndex < 0) _matchIndex += _matchIds.length;
    });
    HapticFeedback.selectionClick();
    _scrollToMessage(_matchIds[_matchIndex]);
  }

  Future<void> _jumpToDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    final dayStart = DateTime(picked.year, picked.month, picked.day);
    final idx = convo.messages.indexWhere((m) => !m.timestamp.isBefore(dayStart));
    if (convo.messages.isEmpty) return;
    final target = idx < 0 ? convo.messages.last : convo.messages[idx];
    _scrollToMessage(target.id);
  }

  // ------------------------------------------------------------- selection

  List<SmsMessageModel> get _selectedMessages =>
      convo.messages.where((m) => _selectedIds.contains(m.id)).toList();

  void _enterSelection(SmsMessageModel msg) {
    HapticFeedback.mediumImpact();
    setState(() {
      if (_searchOpen) {
        _searchOpen = false;
        _searchQueryClear();
        _searchCtrl.clear();
      }
      _selectedIds.add(msg.id);
    });
  }

  void _toggleSelection(SmsMessageModel msg) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_selectedIds.add(msg.id)) _selectedIds.remove(msg.id);
    });
  }

  void _exitSelection() {
    if (_selectedIds.isEmpty) return;
    setState(() => _selectedIds.clear());
  }

  void _selectAll() {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(convo.messages.map((m) => m.id));
    });
  }

  bool get _allSelected =>
      convo.messages.isNotEmpty && _selectedIds.length == convo.messages.length;

  Future<void> _bulkCopy() async {
    final msgs = _selectedMessages;
    if (msgs.isEmpty) return;
    final text = msgs.map((m) => m.body).join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    _exitSelection();
    if (mounted) {
      showGlassSnack(context,
          'Copied ${msgs.length} message${msgs.length == 1 ? '' : 's'}',
          icon: Icons.copy_rounded);
    }
  }

  Future<void> _bulkForward() async {
    final msgs = _selectedMessages;
    if (msgs.isEmpty) return;
    final combined = msgs.map((m) => m.body).join('\n');
    final contact = await Navigator.push<ContactModel>(
      context,
      MaterialPageRoute(builder: (_) => const PickContactScreen()),
    );
    if (!mounted || contact == null) return;
    final target = data.ensureConversation(contact.name,
        phone: contact.phone, saved: contact.saved);
    final sim = data.resolveDefaultSim();
    final status = await SmsPlatformBridge.sendSms(
        to: target.phoneNumber, body: combined, simId: sim.id);
    await data.appendOutgoingRecord(target, combined, sim.label, status);
    _exitSelection();
    if (!mounted) return;
    showGlassSnack(context, 'Forwarded to ${contact.name}',
        icon: Icons.forward_rounded);
  }

  Future<void> _bulkStar() async {
    final msgs = _selectedMessages;
    if (msgs.isEmpty) return;
    final allStarred = msgs.every((m) => m.starred);
    setState(() {
      for (final m in msgs) {
        m.starred = !allStarred;
      }
    });
    HapticFeedback.selectionClick();
    await _persistAll();
    _exitSelection();
    if (!mounted) return;
    showGlassSnack(
        context,
        allStarred
            ? 'Removed star'
            : 'Starred ${msgs.length} message${msgs.length == 1 ? '' : 's'}',
        icon: allStarred ? Icons.star_border_rounded : Icons.star_rounded);
  }

  Future<void> _bulkDelete() async {
    final msgs = _selectedMessages;
    if (msgs.isEmpty) return;
    final confirmed = await _confirmDelete(msgs.length);
    if (confirmed != true || !mounted) return;
    setState(() {
      convo.messages.removeWhere((m) => _selectedIds.contains(m.id));
      _selectedIds.clear();
    });
    HapticFeedback.mediumImpact();
    await _persistAll();
    if (!mounted) return;
    showGlassSnack(context,
        'Deleted ${msgs.length} message${msgs.length == 1 ? '' : 's'}',
        icon: Icons.delete_outline_rounded);
  }

  Future<bool> _confirmDelete(int count) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete messages'),
        content: Text(
            'Delete $count selected message${count == 1 ? '' : 's'}? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kFailRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  // ----------------------------------------------------------------- emoji

  void _toggleEmoji() {
    HapticFeedback.selectionClick();
    setState(() => _emojiOpen = !_emojiOpen);
    if (_emojiOpen) {
      FocusScope.of(context).unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
    }
  }

  void _insertEmoji(String emoji) {
    final value = _ctrl.value;
    final text = value.text;
    final start = value.selection.isValid ? value.selection.start : text.length;
    final end = value.selection.isValid ? value.selection.end : text.length;
    final next = text.replaceRange(start, end, emoji);
    _ctrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    _draftText.value = next;
    HapticFeedback.selectionClick();
  }

  // ------------------------------------------------------------ list rows

  List<_ChatRow> _buildRows() {
    final rows = <_ChatRow>[];
    final msgs = convo.messages;
    DateTime? lastDay;
    for (var i = 0; i < msgs.length; i++) {
      final m = msgs[i];
      final day = DateTime(m.timestamp.year, m.timestamp.month, m.timestamp.day);
      if (lastDay == null || day != lastDay) {
        rows.add(_ChatRow.separator(day));
        lastDay = day;
      }
      final prev = i > 0 ? msgs[i - 1] : null;
      final next = i < msgs.length - 1 ? msgs[i + 1] : null;
      rows.add(_ChatRow.message(
        m,
        firstInGroup: !_sameGroup(prev, m),
        lastInGroup: !_sameGroup(m, next),
      ));
    }
    return rows;
  }

  /// Two messages belong to the same visual run when they are from the same
  /// side, share a day and are close together in time.
  static bool _sameGroup(SmsMessageModel? a, SmsMessageModel? b) {
    if (a == null || b == null) return false;
    if (a.direction != b.direction) return false;
    if (!_sameDay(a.timestamp, b.timestamp)) return false;
    return b.timestamp.difference(a.timestamp).abs() <= const Duration(minutes: 5);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dateHeaderLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(d).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    if (d.year == now.year) return '${months[d.month - 1]} ${d.day}';
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  Widget _dateSeparator(DateTime d) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: _separatorLine()),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: context.cSurface.o(0.55),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: context.isDark ? Colors.white.o(0.08) : Colors.white.o(0.5)),
            ),
            child: Text(
              _dateHeaderLabel(d),
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.cSoft),
            ),
          ),
          Expanded(child: _separatorLine()),
        ],
      ),
    );
  }

  Widget _separatorLine() => Container(
        height: 1,
        color: context.cFaint.o(0.18),
      );

  // ----------------------------------------------------------------- build

  PreferredSizeWidget _buildAppBar() {
    if (_selectionMode) {
      return AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: context.cTxt),
          tooltip: 'Cancel selection',
          onPressed: _exitSelection,
        ),
        title: Text('${_selectedIds.length} selected',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: context.cTxt)),
        actions: [
          IconButton(
            icon: Icon(Icons.copy_rounded, color: context.cTxt),
            tooltip: 'Copy',
            onPressed: _bulkCopy,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: kFailRed),
            tooltip: 'Delete',
            onPressed: _bulkDelete,
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_vert_rounded, color: context.cTxt),
            onSelected: (value) {
              switch (value) {
                case 'forward':
                  _bulkForward();
                  break;
                case 'star':
                  _bulkStar();
                  break;
                case 'select_all':
                  _selectAll();
                  break;
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'forward',
                child: _menuRow(Icons.forward_rounded, 'Forward'),
              ),
              PopupMenuItem(
                value: 'star',
                child: _menuRow(Icons.star_rounded, 'Star / unstar'),
              ),
              PopupMenuItem(
                value: 'select_all',
                enabled: !_allSelected,
                child: _menuRow(Icons.select_all_rounded, 'Select all'),
              ),
            ],
          ),
        ],
      );
    }

    if (_searchOpen) {
      return AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: context.cTxt),
          onPressed: _closeSearch,
        ),
        title: TextField(
          controller: _searchCtrl,
          autofocus: true,
          onChanged: _onSearchChanged,
          style: TextStyle(color: context.cTxt, fontSize: 15),
          decoration: InputDecoration(
            hintText: 'Search in conversation',
            border: InputBorder.none,
            isCollapsed: true,
            hintStyle: TextStyle(color: context.cFaint, fontSize: 15),
          ),
        ),
        actions: [
          if (_matchIds.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text('${_matchIndex + 1}/${_matchIds.length}',
                    style: TextStyle(fontSize: 12, color: context.cSoft)),
              ),
            ),
          IconButton(
            icon: Icon(Icons.keyboard_arrow_up_rounded, color: context.cTxt),
            tooltip: 'Previous match',
            onPressed: _matchIds.isEmpty ? null : () => _gotoMatch(-1),
          ),
          IconButton(
            icon: Icon(Icons.keyboard_arrow_down_rounded, color: context.cTxt),
            tooltip: 'Next match',
            onPressed: _matchIds.isEmpty ? null : () => _gotoMatch(1),
          ),
        ],
      );
    }

    final wa = SmsPlatformBridge.whatsAppAvailability(convo.phoneNumber,
        detectionEnabled: data.whatsAppDetectionEnabled);
    return AppBar(
      titleSpacing: 0,
      title: Row(
        children: [
          GestureDetector(
            onTap: _openContactDetail,
            child: Hero(
              tag: 'avatar_${convo.id}',
              child: avatarFor(convo.contactName, convo.avatarColor,
                  radius: 18, saved: convo.isSaved),
            ),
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
                    style: TextStyle(fontSize: 11, color: context.cFaint)),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
            icon: Icon(Icons.search_rounded, color: context.cTxt),
            tooltip: 'Search in conversation',
            onPressed: _openSearch),
        IconButton(
            icon: Icon(Icons.call_rounded, color: context.cTxt),
            tooltip: 'Call',
            onPressed: () => showGlassSnack(context, 'Calling ${convo.phoneNumber}.',
                icon: Icons.call_rounded)),
        if (wa == true)
          IconButton(
              icon: const Icon(Icons.chat_rounded, color: kSuccessGreen),
              tooltip: 'Open WhatsApp',
              onPressed: () => showGlassSnack(context, 'Opening WhatsApp chat.',
                  icon: Icons.chat_rounded)),
        IconButton(
            icon: Icon(Icons.more_vert_rounded, color: context.cTxt),
            tooltip: 'More options',
            onPressed: _showInfo),
      ],
    );
  }

  /// Compact icon + label row for popup-menu entries.
  Widget _menuRow(IconData icon, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: context.cSoft),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: context.cTxt, fontSize: 14)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final wa = SmsPlatformBridge.whatsAppAvailability(convo.phoneNumber,
        detectionEnabled: data.whatsAppDetectionEnabled);
    final reduceMotion = AppMotion.reduceMotion(context);
    final rows = _buildRows();

    // Size the emoji grid against the space actually left for the body so the
    // panel plus the composer never overflow a short (or keyboard-shrunk) view.
    final media = MediaQuery.of(context);
    final bodyHeight = media.size.height -
        media.padding.top -
        kToolbarHeight -
        media.viewInsets.bottom;
    final emojiGridHeight = (bodyHeight - 206).clamp(96.0, 220.0).toDouble();

    // Mark newly inserted messages for entry animation only.
    final newIds = convo.messages
        .map((m) => m.id)
        .where((id) => !_animatedMessageIds.contains(id))
        .toSet();
    if (newIds.isNotEmpty) {
      // They'll animate on this build; mark as seen after frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _animatedMessageIds.addAll(newIds);
      });
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          if (wa != null && !_searchOpen && !_selectionMode)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: context.cFaint.o(0.16),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(wa ? 'WhatsApp available' : 'WhatsApp unavailable',
                      style: TextStyle(
                          fontSize: 11,
                          color: wa ? kSuccessGreen : context.cSoft,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => FocusScope.of(context).unfocus(),
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final row = rows[i];
                      if (row.isSeparator) {
                        return _dateSeparator(row.date!);
                      }
                      final msg = row.msg!;
                      final isNew = newIds.contains(msg.id);
                      final bubble = MessageBubble(
                        msg: msg,
                        highlight: _highlightQuery,
                        selectionMode: _selectionMode,
                        selected: _selectedIds.contains(msg.id),
                        firstInGroup: row.firstInGroup,
                        lastInGroup: row.lastInGroup,
                        onTapSelect: () => _toggleSelection(msg),
                        onLongPressSelect: () => _enterSelection(msg),
                        onRetry: () => _retry(msg),
                        onReply: () => _startReply(msg),
                        onStarToggle: () async {
                          setState(() => msg.starred = !msg.starred);
                          await _persistAll();
                        },
                        onReact: _persistAll,
                        onForward: () => _forward(msg),
                        onDelete: () async {
                          setState(() => convo.messages.remove(msg));
                          await _persistAll();
                        },
                      );
                      if (!isNew || reduceMotion) return bubble;
                      return _EntranceAnimation(
                        fromRight: msg.direction == MessageDirection.outgoing,
                        child: bubble,
                      );
                    },
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 10,
                  child: AnimatedSlide(
                    duration: reduceMotion ? Duration.zero : AppMotion.standard,
                    curve: Curves.easeOutBack,
                    offset: _showScrollToLatest ? Offset.zero : const Offset(0, 1.5),
                    child: AnimatedOpacity(
                      duration: reduceMotion ? Duration.zero : AppMotion.micro,
                      opacity: _showScrollToLatest ? 1 : 0,
                      child: _ScrollToLatestButton(onTap: () => _scrollToEnd()),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!_selectionMode) ...[
            if (_emojiOpen)
              _EmojiPanel(
                gridHeight: emojiGridHeight,
                onPick: _insertEmoji,
                onClose: () => setState(() => _emojiOpen = false),
              ),
            _buildComposer(context),
          ],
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
          MaterialPageRoute(builder: (_) => ContactDetailScreen(contactId: contact.id)));
    } else {
      showGlassSheet(context, title: convo.phoneNumber, children: [
        GlassSheetAction(
            icon: Icons.person_add_rounded,
            label: 'Save as new contact',
            onTap: _saveNumberAsContact),
      ]);
    }
  }

  void _saveNumberAsContact() {
    final nameCtrl = TextEditingController(text: convo.contactName);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('New Contact'),
        content: TextField(
            controller: nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Full name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim().isEmpty ? convo.phoneNumber : nameCtrl.text.trim();
              data.upsertContact(ContactModel(
                id: 'ct${DateTime.now().microsecondsSinceEpoch}',
                name: name,
                phone: convo.phoneNumber,
                avatarColor: convo.avatarColor,
              ));
              Navigator.pop(dialogCtx);
              showGlassSnack(context, '$name saved');
            },
            child: const Text('Save'),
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
    final target = data.ensureConversation(contact.name, phone: contact.phone, saved: contact.saved);
    final status = await SmsPlatformBridge.sendSms(
        to: target.phoneNumber, body: msg.body, simId: data.resolveDefaultSim().id);
    await data.appendOutgoingRecord(target, msg.body, data.resolveDefaultSim().label, status);
    if (!mounted) return;
    showGlassSnack(context, 'Message forwarded', icon: Icons.forward_rounded);
  }

  Widget _buildComposer(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: GlassCard(
        radius: 22,
        opacity: 0.72,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        // Typing rebuilds only this composer, not the message list/app bar.
        child: ValueListenableBuilder<String>(
          valueListenable: _draftText,
          builder: (context, draft, _) {
            final hasText = draft.trim().isNotEmpty;
            final charCount = draft.length;
            final segCount = smsSegmentCount(draft);
            final segColor = segCount >= 4 ? kPendingAmber : context.cFaint;
            final reply = _replyTo;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (reply != null) _replyPreviewBar(reply),
                Row(
                  children: [
                    GestureDetector(
                      onTap: _pickSim,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: kAccentDarkBlue.o(0.1),
                            borderRadius: BorderRadius.circular(20)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.sim_card_rounded, size: 14, color: context.cTxt),
                          const SizedBox(width: 4),
                          Text(selectedSim.label,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: context.cTxt,
                                  fontWeight: FontWeight.w700)),
                          Icon(Icons.arrow_drop_down_rounded, size: 16, color: context.cTxt),
                        ]),
                      ),
                    ),
                    const Spacer(),
                    AnimatedDefaultTextStyle(
                      duration: reduceMotion ? Duration.zero : AppMotion.micro,
                      style: TextStyle(fontSize: 10.5, color: segColor, fontWeight: FontWeight.w600),
                      child: Text('$charCount chars · SMS: $segCount'),
                    ),
                  ],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                        icon: Icon(Icons.emoji_emotions_outlined,
                            color: _emojiOpen ? context.cAccent : context.cTxt),
                        tooltip: _emojiOpen ? 'Hide emoji' : 'Emoji',
                        onPressed: _toggleEmoji),
                    IconButton(
                        icon: Icon(Icons.attach_file_rounded, color: context.cTxt),
                        tooltip: 'Attach',
                        onPressed: () => showGlassSnack(
                            context, 'Attachments not supported over SMS',
                            icon: Icons.info_outline_rounded)),
                    Expanded(
                      child: AnimatedSize(
                        duration: reduceMotion ? Duration.zero : AppMotion.micro,
                        curve: AppMotion.enter,
                        alignment: Alignment.bottomLeft,
                        child: TextField(
                          controller: _ctrl,
                          focusNode: _inputFocus,
                          minLines: 1,
                          maxLines: 5,
                          onChanged: (v) => _draftText.value = v,
                          textInputAction: TextInputAction.newline,
                          decoration: const InputDecoration(
                              hintText: 'Type a message.',
                              border: InputBorder.none,
                              isCollapsed: true),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AnimatedBuilder(
                      animation: _pulse,
                      builder: (context, child) {
                        final scale = reduceMotion
                            ? 1.0
                            : 1 - 0.16 * math.sin(math.pi * _pulse.value);
                        return Transform.scale(scale: scale, child: child);
                      },
                      child: GestureDetector(
                        onTap: hasText ? _send : null,
                        child: AnimatedScale(
                          scale: hasText ? 1 : 0.96,
                          duration: reduceMotion ? Duration.zero : AppMotion.micro,
                          curve: AppMotion.enter,
                          child: AnimatedContainer(
                            duration: reduceMotion ? Duration.zero : AppMotion.micro,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: hasText ? context.cAccent : context.cFaint.o(0.35),
                              shape: BoxShape.circle,
                            ),
                            child: AnimatedSwitcher(
                              duration: reduceMotion ? Duration.zero : AppMotion.micro,
                              transitionBuilder: (child, anim) =>
                                  ScaleTransition(scale: anim, child: child),
                              child: Icon(
                                Icons.send_rounded,
                                key: ValueKey(hasText),
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _replyPreviewBar(SmsMessageModel reply) {
    final out = reply.direction == MessageDirection.outgoing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        decoration: BoxDecoration(
          color: context.cFaint.o(0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border(left: BorderSide(color: context.cAccent, width: 3)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    out ? 'Replying to yourself' : 'Replying to ${convo.contactName}',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: context.cAccent),
                  ),
                  Text(
                    reply.body.replaceAll('\n', ' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: context.cSoft),
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close_rounded, size: 18, color: context.cSoft),
              tooltip: 'Cancel reply',
              onPressed: () => setState(() => _replyTo = null),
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
                label: '${s.label} - ${s.carrierName}',
                onTap: () => setState(() => selectedSim = s),
              ))
          .toList(),
    );
  }

  void _showInfo() {
    showGlassSheet(context, title: 'Conversation', children: [
      GlassSheetAction(
          icon: Icons.search_rounded,
          label: 'Search in conversation',
          onTap: _openSearch),
      GlassSheetAction(
          icon: Icons.event_rounded,
          label: 'Jump to date',
          onTap: _jumpToDate),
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
      GlassSheetAction(
          icon: Icons.archive_rounded,
          label: 'Archive conversation',
          onTap: () {
            convo.archived = true;
            _persistAll();
            if (mounted) Navigator.pop(context); // leave conversation after archiving
          }),
      GlassSheetAction(
          icon: Icons.group_add_rounded,
          label: 'Add number to group',
          onTap: _addNumberToGroup),
      GlassSheetAction(
        icon: Icons.block_rounded,
        label: 'Block number',
        color: kFailRed,
        onTap: () async {
          convo.blocked = true;
          await data.blockNumber(convo.phoneNumber);
          if (mounted) Navigator.pop(context); // leave conversation after blocking
        },
      ),
      GlassSheetAction(
        icon: Icons.delete_outline_rounded,
        label: 'Delete conversation',
        color: kFailRed,
        onTap: () {
          final id = convo.id;
          Navigator.pop(context); // leave conversation screen
          data.deleteConversation(id);
        },
      ),
    ]);
  }

  Future<void> _addNumberToGroup() async {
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

/// Spring entrance for newly arrived/sent messages.
class _EntranceAnimation extends StatelessWidget {
  final Widget child;
  final bool fromRight;
  const _EntranceAnimation({required this.child, required this.fromRight});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.standard,
      curve: AppMotion.emphasize,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset((1 - value) * (fromRight ? 22 : -22), (1 - value) * 14),
          child: Transform.scale(
            scale: 0.9 + (0.1 * value),
            alignment: fromRight ? Alignment.bottomRight : Alignment.bottomLeft,
            child: child,
          ),
        ),
      ),
      child: child,
    );
  }
}

class _ScrollToLatestButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ScrollToLatestButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cSurface.o(0.92),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(Icons.keyboard_arrow_down_rounded, color: context.cTxt),
        ),
      ),
    );
  }
}

class MessageBubble extends StatefulWidget {
  final SmsMessageModel msg;
  final VoidCallback onRetry;
  final VoidCallback onForward;
  final VoidCallback onDelete;
  final VoidCallback onReply;
  final VoidCallback onReact;
  final VoidCallback onStarToggle;
  final VoidCallback onTapSelect;
  final VoidCallback onLongPressSelect;
  final String highlight;

  /// Multi-select mode: enables tap-to-toggle and shows the selection dot.
  final bool selectionMode;
  final bool selected;

  /// Grouping: only the first/last bubble of a run carries a full corner set,
  /// so consecutive messages read as one cluster.
  final bool firstInGroup;
  final bool lastInGroup;

  const MessageBubble({
    super.key,
    required this.msg,
    required this.onRetry,
    required this.onForward,
    required this.onDelete,
    required this.onReply,
    required this.onReact,
    required this.onStarToggle,
    required this.onTapSelect,
    required this.onLongPressSelect,
    this.highlight = '',
    this.selectionMode = false,
    this.selected = false,
    this.firstInGroup = true,
    this.lastInGroup = true,
  });

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble> with SingleTickerProviderStateMixin {
  static const double _swipeTrigger = 54;
  double _dragX = 0;
  bool _showMeta = false;
  late final AnimationController _shakeController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _triggerRetry() async {
    if (AppMotion.reduceMotion(context)) {
      widget.onRetry();
      return;
    }
    HapticFeedback.mediumImpact();
    await _shakeController.forward(from: 0);
    widget.onRetry();
  }

  void _toggleReaction(String emoji) {
    HapticFeedback.selectionClick();
    setState(() {
      if (widget.msg.reactions.contains(emoji)) {
        widget.msg.reactions.remove(emoji);
      } else {
        widget.msg.reactions.add(emoji);
      }
    });
    widget.onReact();
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.msg;
    final out = msg.direction == MessageDirection.outgoing;
    final reduceMotion = AppMotion.reduceMotion(context);
    final bubbleColor = out
        ? kAccentDarkBlue.o(0.90)
        : (context.isDark ? kSurfaceDark.o(0.88) : Colors.white.o(0.82));
    final borderColor = widget.selected
        ? context.cAccent
        : (context.isDark ? Colors.white.o(0.14) : Colors.white.o(0.55));
    final borderWidth = widget.selected ? 1.8 : 1.0;

    // Only the closing bubble of a run keeps the tight "tail" corner; the rest
    // stay rounded so a stack of same-sender messages reads as one cluster.
    const r = Radius.circular(18);
    const tail = Radius.circular(6);
    final bottomLeft = out ? r : (widget.lastInGroup ? tail : r);
    final bottomRight = out ? (widget.lastInGroup ? tail : r) : r;

    final leftAffordance =
        (_dragX / _swipeTrigger).clamp(0.0, 1.0);
    final rightAffordance =
        (-_dragX / _swipeTrigger).clamp(0.0, 1.0);

    final bubble = GestureDetector(
      onLongPress: widget.selectionMode
          ? widget.onLongPressSelect
          : () {
              HapticFeedback.mediumImpact();
              _showMessageActions(context);
            },
      onHorizontalDragUpdate: widget.selectionMode
          ? null
          : (details) {
              setState(() {
                _dragX += details.delta.dx;
                _dragX = _dragX.clamp(-_swipeTrigger * 1.4, _swipeTrigger * 1.4);
                _showMeta = _dragX.abs() > 10 && _dragX.abs() < _swipeTrigger;
              });
            },
      onHorizontalDragEnd: widget.selectionMode
          ? null
          : (_) {
              final dx = _dragX;
              setState(() {
                _dragX = 0;
                _showMeta = false;
              });
              if (dx >= _swipeTrigger) {
                widget.onReply();
              } else if (dx <= -_swipeTrigger) {
                HapticFeedback.selectionClick();
                _showMessageActions(context);
              }
            },
      onTap: widget.selectionMode
          ? widget.onTapSelect
          : (msg.status == MessageStatus.failed && out ? _triggerRetry : null),
      child: AnimatedBuilder(
        animation: _shakeController,
        builder: (context, child) {
          final shake = _shakeController.isAnimating
              ? (math.sin(_shakeController.value * 6 * 3.14159) *
                  (1 - _shakeController.value) *
                  6)
              : 0.0;
          return Transform.translate(
              offset: Offset(_dragX + shake, 0), child: child);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              out ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: reduceMotion ? Duration.zero : AppMotion.micro,
              curve: AppMotion.enter,
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.74),
              margin: EdgeInsets.only(
                top: widget.firstInGroup ? 6 : 2,
                bottom: widget.lastInGroup ? 6 : 2,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: r,
                  topRight: r,
                  bottomLeft: bottomLeft,
                  bottomRight: bottomRight,
                ),
                border: Border.all(color: borderColor, width: borderWidth),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (msg.replyPreview != null) _quotedReply(msg, out),
                  _bodyText(context, out, widget.highlight),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (msg.status == MessageStatus.failed && out)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text('Tap to retry',
                              style: TextStyle(
                                  color: out
                                      ? const Color(0xFFFFB4B4)
                                      : kFailRed,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700)),
                        ),
                      if (msg.starred)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(Icons.star_rounded,
                              size: 12,
                              color: out
                                  ? const Color(0xFFFFE082)
                                  : kPendingAmber),
                        ),
                      AnimatedOpacity(
                        duration:
                            reduceMotion ? Duration.zero : AppMotion.micro,
                        opacity: _showMeta ? 1 : 0.85,
                        child: Text(
                          _showMeta
                              ? '${formatClock(msg.timestamp)} · ${statusLabel(msg.status)}'
                              : formatClock(msg.timestamp),
                          style: TextStyle(
                              fontSize: 10.5,
                              color: out ? Colors.white70 : context.cFaint),
                        ),
                      ),
                      if (out) ...[
                        const SizedBox(width: 4),
                        AnimatedSwitcher(
                          duration:
                              reduceMotion ? Duration.zero : AppMotion.micro,
                          transitionBuilder: (child, anim) => ScaleTransition(
                            scale: Tween<double>(begin: 0.85, end: 1)
                                .animate(anim),
                            child: FadeTransition(opacity: anim, child: child),
                          ),
                          child: KeyedSubtree(
                            key: ValueKey(msg.status),
                            child: statusIcon(msg.status,
                                size: 14, onBubble: true),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (msg.reactions.isNotEmpty) _reactionChips(msg),
          ],
        ),
      ),
    );

    if (widget.selectionMode) {
      return Row(
        children: [
          GestureDetector(
            onTap: widget.onTapSelect,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _selectionDot(widget.selected),
            ),
          ),
          Expanded(
            child: Align(
              alignment: out ? Alignment.centerRight : Alignment.centerLeft,
              child: bubble,
            ),
          ),
        ],
      );
    }

    return Stack(
      children: [
        Positioned(
          left: 8,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Center(
              child: Opacity(
                opacity: leftAffordance,
                child: Transform.scale(
                  scale: 0.7 + 0.3 * leftAffordance,
                  child: Icon(Icons.reply_rounded,
                      size: 20, color: context.cAccent),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 8,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Center(
              child: Opacity(
                opacity: rightAffordance,
                child: Transform.scale(
                  scale: 0.7 + 0.3 * rightAffordance,
                  child: Icon(Icons.more_horiz_rounded,
                      size: 22, color: context.cSoft),
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: out ? Alignment.centerRight : Alignment.centerLeft,
          child: bubble,
        ),
      ],
    );
  }

  Widget _selectionDot(bool selected) {
    return AnimatedContainer(
      duration:
          AppMotion.reduceMotion(context) ? Duration.zero : AppMotion.micro,
      curve: AppMotion.enter,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: selected ? context.cAccent : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? context.cAccent : context.cFaint.o(0.6),
          width: 2,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
          : null,
    );
  }

  Widget _quotedReply(SmsMessageModel msg, bool out) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: out ? Colors.black.o(0.18) : context.cFaint.o(0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border(
              left: BorderSide(color: out ? Colors.white.o(0.7) : context.cAccent, width: 3)),
        ),
        child: Text(
          msg.replyPreview!,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: 11.5,
              color: out ? Colors.white.o(0.9) : context.cSoft,
              height: 1.25),
        ),
      ),
    );
  }

  Widget _reactionChips(SmsMessageModel msg) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Wrap(
        spacing: 4,
        children: [
          for (final r in msg.reactions)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: context.cSurface.o(0.9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: context.isDark ? Colors.white.o(0.14) : Colors.white.o(0.7)),
              ),
              child: Text(r, style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _bodyText(BuildContext context, bool out, String highlight) {
    final base = TextStyle(
        color: out ? Colors.white : context.cTxt,
        fontSize: 14.5,
        height: 1.3);
    final q = highlight.trim();
    if (q.isEmpty) return Text(widget.msg.body, style: base);
    final lower = widget.msg.body.toLowerCase();
    final needle = q.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final idx = lower.indexOf(needle, start);
      if (idx < 0) {
        spans.add(TextSpan(text: widget.msg.body.substring(start), style: base));
        break;
      }
      if (idx > start) {
        spans.add(TextSpan(text: widget.msg.body.substring(start, idx), style: base));
      }
      spans.add(TextSpan(
          text: widget.msg.body.substring(idx, idx + needle.length),
          style: base.copyWith(
              backgroundColor: kPendingAmber.o(0.55),
              fontWeight: FontWeight.w800,
              color: Colors.black87)));
      start = idx + needle.length;
    }
    return Text.rich(TextSpan(children: spans));
  }

  void _showMessageActions(BuildContext context) {
    showGlassSheet(
      context,
      header: _ReactionBar(onPick: (emoji) {
        Navigator.of(context).maybePop();
        _toggleReaction(emoji);
      }),
      children: [
        GlassSheetAction(
            icon: Icons.reply_rounded, label: 'Reply', onTap: widget.onReply),
        GlassSheetAction(
            icon: Icons.copy_rounded,
            label: 'Copy',
            onTap: () => Clipboard.setData(ClipboardData(text: widget.msg.body))),
        GlassSheetAction(
            icon: Icons.forward_rounded,
            label: 'Forward',
            onTap: widget.onForward),
        GlassSheetAction(
            icon: widget.msg.starred ? Icons.star_border_rounded : Icons.star_rounded,
            label: widget.msg.starred ? 'Remove star' : 'Star message',
            onTap: widget.onStarToggle),
        GlassSheetAction(
            icon: Icons.checklist_rounded,
            label: 'Select',
            onTap: widget.onLongPressSelect),
        GlassSheetAction(icon: Icons.info_outline_rounded, label: 'View details', onTap: () => _showDetails(context)),
        GlassSheetAction(icon: Icons.delete_outline_rounded, label: 'Delete', color: kFailRed, onTap: widget.onDelete),
      ],
    );
  }

  void _showDetails(BuildContext context) {
    final msg = widget.msg;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Message Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow(context, 'Status', statusLabel(msg.status)),
            _detailRow(context, 'Sent', formatClock(msg.timestamp)),
            _detailRow(context, 'SIM', msg.simLabel),
            _detailRow(context, 'Direction',
                msg.direction == MessageDirection.outgoing ? 'Outgoing' : 'Incoming'),
            if (msg.replyPreview != null)
              _detailRow(context, 'Reply to', msg.replyPreview!),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }

  Widget _detailRow(BuildContext context, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 80, child: Text(k, style: TextStyle(color: context.cFaint, fontSize: 12))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 12.5))),
        ]),
      );
}

/// Quick reaction strip shown at the top of the message action sheet.
class _ReactionBar extends StatelessWidget {
  final void Function(String emoji) onPick;
  const _ReactionBar({required this.onPick});

  static const List<String> _emojis = [
    '\u2764\uFE0F', '\uD83D\uDC4D', '\uD83D\uDE02',
    '\uD83D\uDE2E', '\uD83D\uDE22', '\uD83D\uDE4F',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: context.cSurface.o(0.6),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final e in _emojis)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onPick(e),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(e, style: const TextStyle(fontSize: 22)),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmojiCategory {
  final IconData icon;
  final List<String> emojis;
  const _EmojiCategory(this.icon, this.emojis);
}

/// Inline emoji keyboard shown above the composer. Picks append to the draft
/// without stealing focus, so the panel stays open for multiple insertions.
class _EmojiPanel extends StatefulWidget {
  final void Function(String emoji) onPick;
  final VoidCallback onClose;

  /// Height of the scrollable emoji grid. Callers size this against the
  /// available body height so the panel never overflows a short viewport.
  final double gridHeight;

  const _EmojiPanel({
    required this.onPick,
    required this.onClose,
    required this.gridHeight,
  });

  @override
  State<_EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends State<_EmojiPanel> {
  int _category = 0;

  static const List<_EmojiCategory> _categories = [
    _EmojiCategory(Icons.sentiment_satisfied_alt_rounded, [
      '😀', '😃', '😄', '😁', '😆', '😅', '😂', '🤣',
      '😊', '😇', '🙂', '🙃', '😉', '😌', '😍', '🥰',
      '😘', '😗', '😙', '😚', '😋', '😜', '😝', '🤪',
      '🤨', '🧐', '🤓', '😎', '😏', '😒', '😞', '😔',
      '😟', '😕', '🙁', '😣', '😖', '😫', '😩', '😤',
      '😠', '😡', '🤬', '😳', '🥺', '😢', '😭', '😴',
    ]),
    _EmojiCategory(Icons.back_hand_rounded, [
      '👍', '👎', '👌', '✌️', '🤞', '🤟', '🤘', '👏',
      '🙌', '👐', '🤲', '🤝', '🙏', '✊', '👊', '🤛',
      '🤜', '👈', '👉', '👆', '👇', '☝️', '✋', '🤚',
      '🖐️', '🖖', '👋', '🤙', '💪', '🖕', '✍️', '🤌',
    ]),
    _EmojiCategory(Icons.favorite_rounded, [
      '❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '🤍',
      '🤎', '💔', '❣️', '💕', '💞', '💓', '💗', '💖',
      '💘', '💝', '💟', '💯', '✨', '⭐', '🌟', '🔥',
      '🎉', '🎊', '🎈', '💫', '🌈',
    ]),
    _EmojiCategory(Icons.pets_rounded, [
      '🐶', '🐱', '🐭', '🐹', '🐰', '🦊', '🐻', '🐼',
      '🐨', '🐯', '🦁', '🐮', '🐷', '🐸', '🐵', '🙈',
      '🙉', '🙊', '🐔', '🐧', '🐦', '🐤', '🦄', '🐝',
      '🦋', '🐢', '🐟', '🐬',
    ]),
    _EmojiCategory(Icons.restaurant_rounded, [
      '🍎', '🍊', '🍋', '🍌', '🍉', '🍇', '🍓', '🍒',
      '🍑', '🍍', '🥭', '🍅', '🥑', '🥕', '🌽', '🍞',
      '🧀', '🍕', '🍔', '🍟', '🌭', '🍿', '🍩', '🍪',
      '🎂', '🍰', '☕', '🍵', '🍺', '🍻',
    ]),
    _EmojiCategory(Icons.lightbulb_rounded, [
      '✅', '❌', '⚡', '💡', '⏰', '📌', '📎', '🔔',
      '💬', '🗑️', '⬆️', '⬇️', '➡️', '⬅️', '🔁', '▶️',
      '📱', '💻', '📷', '🎧', '🎤', '🎸', '🚀', '🏠',
      '🏆', '🎮', '🎯', '🔑', '💰', '📦', '📚', '✏️',
    ]),
  ];

  @override
  Widget build(BuildContext context) {
    final active = _categories[_category];
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      decoration: BoxDecoration(
        color: context.cSurface.o(0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: context.isDark ? Colors.white.o(0.1) : Colors.white.o(0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 46,
            child: Row(
              children: [
                const SizedBox(width: 6),
                Expanded(
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    itemBuilder: (context, i) {
                      final isActive = i == _category;
                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _category = i);
                        },
                        child: Container(
                          margin:
                              const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isActive
                                ? context.cAccent.o(0.16)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(_categories[i].icon,
                              size: 18,
                              color: isActive ? context.cAccent : context.cSoft),
                        ),
                      );
                    },
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 18, color: context.cSoft),
                  tooltip: 'Hide emoji',
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.cFaint.o(0.15)),
          SizedBox(
            height: widget.gridHeight,
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 8,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemCount: active.emojis.length,
              itemBuilder: (context, i) => InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => widget.onPick(active.emojis[i]),
                child: Center(
                  child: Text(active.emojis[i],
                      style: const TextStyle(fontSize: 22)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

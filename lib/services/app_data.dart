import 'dart:async';

import 'package:flutter/material.dart';

import '../models/campaign.dart';
import '../models/contact.dart';
import '../models/conversation.dart';
import '../models/group.dart';
import '../models/message.dart';
import '../models/scheduled_message.dart';
import '../models/sim_profile.dart';
import '../theme/app_colors.dart';
import 'backup_service.dart';
import 'database_service.dart';
import 'helpers.dart';
import 'permission_service.dart';
import 'sms_platform_bridge.dart';

/// Central in-memory repository mirroring every entity to sqflite.
///
/// Screens mutate through the methods below (never the lists directly) so
/// each change is persisted and broadcast via [notifyListeners]. When the
/// database layer runs in memory-only mode the same code path simply skips
/// the DB writes.
class AppData extends ChangeNotifier {
  AppData._internal();
  static final AppData instance = AppData._internal();

  final DatabaseService _db = DatabaseService.instance;

  /// Narrow notifiers let widgets rebuild only when the thing they display
  /// changes instead of rebuilding the whole app on every model mutation.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);
  final ValueNotifier<String> appearance = ValueNotifier<String>('light');

  final List<ConversationModel> conversations = [];
  final List<ContactModel> contacts = [];
  final List<GroupModel> groups = [];
  final List<CampaignModel> campaigns = [];
  final List<ScheduledMessage> scheduledMessages = [];
  final List<String> blockedNumbers = [];

  bool initialized = false;

  // ---- settings ----
  bool darkMode = false;
  /// 'light' | 'dark' | 'system'. Kept in sync with [darkMode] for compat.
  String themePreference = 'light';
  bool onboardingDone = false;
  bool confirmBeforeBulk = true;
  bool autoSaveDrafts = true;
  bool markReadOnOpen = true;
  bool deliveryReports = true;
  bool autoRetry = false;
  int defaultSimId = 0; // 0 = ask every time
  bool notifyIncoming = true;
  bool notifyDelivered = true;
  bool notifyFailed = true;
  bool notifyBulkComplete = true;
  bool appLock = false;
  bool biometric = false;
  bool hidePreview = false;
  String whatsAppDetection = 'On';

  /// Per-category notification sound selections.
  /// Keys: incoming, sent, delivered, failed, bulk.
  final Map<String, String> notificationSounds = {
    'incoming': 'Default',
    'sent': 'Default',
    'delivered': 'Default',
    'failed': 'Default',
    'bulk': 'Default',
  };

  /// Selectable notification sound options.
  static const List<String> soundOptions = [
    'Default',
    'Chime',
    'Ping',
    'Alert',
    'None',
  ];

  /// Salted hash of the app-lock PIN (empty when no PIN is set).
  String appLockPinHash = '';

  /// True while the app is gated behind the lock screen.
  final ValueNotifier<bool> locked = ValueNotifier<bool>(false);

  DateTime? lastBackupAt;
  String? lastBackupPath;

  bool get hasAppLockPin => appLockPinHash.isNotEmpty;

  bool get whatsAppDetectionEnabled => whatsAppDetection == 'On';

  /// Public notification hook for screens that mutate models through the
  /// mutators above but need to trigger an immediate rebuild themselves.
  void broadcast() => notifyListeners();

  @override
  void notifyListeners() {
    revision.value++;
    unreadCount.value =
        conversations.fold<int>(0, (sum, c) => sum + c.unreadCount);
    super.notifyListeners();
  }

  Timer? _schedulerTimer;

  // ------------------------------------------------------------------ setup

  Future<void> init() async {
    if (initialized) return;
    await _db.open();
    await _loadSettings();
    try {
      if (await _db.isEmptyStore) {
        await _seed();
      }
    } catch (_) {}
    await _loadAll();
    // Non-critical work must not hold the first usable frame hostage.
    // SIM refresh and device-contact import continue in the background.
    SmsPlatformBridge.refreshSims().then((_) {
      if (initialized) notifyListeners();
    });
    SmsPlatformBridge.startIncomingListener();
    initialized = true;
    notifyListeners();
    _startScheduler();
    SmsPlatformBridge.incomingStream.listen(_onIncomingSms);
    // Import the device address book after the app is usable (self-guards on
    // permission + native availability and only runs once per launch).
    unawaited(syncDeviceContacts());
  }

  Future<void> _loadSettings() async {
    try {
      final raw = await _db.getAllSettings();
      bool b(String k, bool dflt) =>
          raw.containsKey(k) ? raw[k] == '1' : dflt;
      darkMode = b('darkMode', darkMode);
      if (raw.containsKey('themePreference')) {
        themePreference = raw['themePreference']!;
      } else {
        themePreference = darkMode ? 'dark' : 'light';
      }
      // Keep legacy bool in sync.
      darkMode = themePreference == 'dark';
      appearance.value = themePreference;
      confirmBeforeBulk = b('confirmBeforeBulk', confirmBeforeBulk);
      autoSaveDrafts = b('autoSaveDrafts', autoSaveDrafts);
      markReadOnOpen = b('markReadOnOpen', markReadOnOpen);
      deliveryReports = b('deliveryReports', deliveryReports);
      autoRetry = b('autoRetry', autoRetry);
      defaultSimId =
          raw.containsKey('defaultSimId') ? int.tryParse(raw['defaultSimId']!) ?? 0 : defaultSimId;
      notifyIncoming = b('notifyIncoming', notifyIncoming);
      notifyDelivered = b('notifyDelivered', notifyDelivered);
      notifyFailed = b('notifyFailed', notifyFailed);
      notifyBulkComplete = b('notifyBulkComplete', notifyBulkComplete);
      appLock = b('appLock', appLock);
      biometric = b('biometric', biometric);
      hidePreview = b('hidePreview', hidePreview);
      onboardingDone = b('onboardingDone', onboardingDone);
      if (raw.containsKey('whatsAppDetection')) {
        whatsAppDetection = raw['whatsAppDetection']!;
      }
      for (final key in notificationSounds.keys) {
        final stored = raw['sound_$key'];
        if (stored != null && stored.isNotEmpty) {
          notificationSounds[key] = stored;
        }
      }
      appLockPinHash = raw['appLockPinHash'] ?? '';
      final backupAt = raw['lastBackupAt'];
      lastBackupAt =
          (backupAt != null && backupAt.isNotEmpty) ? DateTime.tryParse(backupAt) : null;
      lastBackupPath = raw['lastBackupPath'];
    } catch (_) {}
  }

  Future<void> _saveSetting(String key, Object value) async {
    try {
      await _db.setSetting(key, value.toString());
    } catch (_) {}
  }

  Future<void> _loadAll() async {
    try {
      final data = await _db.loadAll();

      conversations
        ..clear()
        ..addAll(data['conversations']!.map(ConversationModel.fromMap));
      final messagesByConvo = <String, List<SmsMessageModel>>{};
      for (final m in data['messages']!) {
        final msg = SmsMessageModel.fromMap(m);
        messagesByConvo
            .putIfAbsent(m['conversation_id'] as String, () => [])
            .add(msg);
      }
      for (final c in conversations) {
        c.messages = messagesByConvo[c.id] ?? [];
      }

      contacts..clear()..addAll(data['contacts']!.map(ContactModel.fromMap));

      groups..clear()..addAll(data['groups']!.map(GroupModel.fromMap));
      final membersByGroup = <String, List<GroupMemberModel>>{};
      for (final m in data['group_members']!) {
        membersByGroup
            .putIfAbsent(m['group_id'] as String, () => [])
            .add(GroupMemberModel.fromMap(m));
      }
      for (final g in groups) {
        g.members = membersByGroup[g.id] ?? [];
      }

      campaigns..clear()..addAll(data['campaigns']!.map(CampaignModel.fromMap));

      scheduledMessages
        ..clear()
        ..addAll(data['scheduled_messages']!.map(ScheduledMessage.fromMap));

      blockedNumbers
        ..clear()
        ..addAll(data['blocked_numbers']!
            .map((r) => r['phone'] as String)
            .toList());
    } catch (_) {}
  }

  // ------------------------------------------------------------------- seed

  Future<void> _seed() async {
    final now = DateTime.now();

    ConversationModel mk(
      String id,
      String name,
      String phone,
      Color color, {
      bool pinned = false,
      bool saved = true,
      List<SmsMessageModel>? msgs,
      int unread = 0,
    }) {
      return ConversationModel(
        id: id,
        contactName: name,
        phoneNumber: phone,
        avatarColor: color,
        pinned: pinned,
        isSaved: saved,
        unreadCount: unread,
        messages: msgs,
      );
    }

    final palette = kAvatarPalette;

    final seededConvos = [
      mk('c1', 'Mama', '+255 712 340 001', palette[0], pinned: true, msgs: [
        _seedMsg('m1', 'Umefika salama?', MessageDirection.incoming,
            MessageStatus.delivered, now.subtract(const Duration(hours: 3))),
        _seedMsg('m2', 'Ndiyo mama, nimefika salama.',
            MessageDirection.outgoing, MessageStatus.delivered,
            now.subtract(const Duration(hours: 2, minutes: 55))),
      ]),
      mk('c2', 'Office', '+255 754 220 044', palette[1], pinned: true, msgs: [
        _seedMsg('m3', 'Report has been received', MessageDirection.incoming,
            MessageStatus.delivered, now.subtract(const Duration(days: 1))),
      ]),
      mk('c3', 'John Michael', '+255 621 004 552', palette[2], msgs: [
        _seedMsg('m4', 'Are you coming tomorrow?', MessageDirection.incoming,
            MessageStatus.delivered, now.subtract(const Duration(minutes: 40))),
        _seedMsg('m5', 'Yes, I will be there by 10am.',
            MessageDirection.outgoing, MessageStatus.delivered,
            now.subtract(const Duration(minutes: 35))),
      ]),
      mk('c4', 'Sarah', '+255 689 771 220', palette[3], unread: 2, msgs: [
        _seedMsg('m6', 'Meeting starts at 9:00 AM', MessageDirection.incoming,
            MessageStatus.delivered, now.subtract(const Duration(minutes: 12)),
            read: false),
        _seedMsg('m7', 'Bring the attendance sheet please',
            MessageDirection.incoming, MessageStatus.delivered,
            now.subtract(const Duration(minutes: 10)),
            read: false),
      ]),
      mk('c5', 'Peter Mnyika', '+255 767 003 981', palette[4], saved: false, msgs: [
        _seedMsg('m8', 'Order confirmed, thank you.', MessageDirection.outgoing,
            MessageStatus.failed, now.subtract(const Duration(hours: 5))),
      ]),
      mk('c6', '+255 622 998 213', '+255 622 998 213', palette[0],
          saved: false,
          unread: 1,
          msgs: [
            _seedMsg('m9', 'Habari, hii number ni ya nani?',
                MessageDirection.incoming, MessageStatus.delivered,
                now.subtract(const Duration(hours: 8)),
                read: false),
          ]),
      mk('c7', 'TRA Alerts', '15020', palette[1], msgs: [
        _seedMsg('m10', 'Kumbuka kuwasilisha makadirio ya kodi kabla ya tarehe 30.',
            MessageDirection.incoming, MessageStatus.delivered,
            now.subtract(const Duration(days: 2))),
      ]),
      mk('c8', 'Grace', '+255 715 442 090', palette[2], msgs: [
        _seedMsg('m11', 'Naomba deadline iongezwe kidogo',
            MessageDirection.incoming, MessageStatus.pending,
            now.subtract(const Duration(minutes: 2))),
      ]),
    ];

    final seededContacts = [
      ContactModel(id: 'ct1', name: 'Mama', phone: '+255 712 340 001', favorite: true, avatarColor: palette[0]),
      ContactModel(id: 'ct2', name: 'Office', phone: '+255 754 220 044', avatarColor: palette[1]),
      ContactModel(id: 'ct3', name: 'John Michael', phone: '+255 621 004 552', avatarColor: palette[2]),
      ContactModel(id: 'ct4', name: 'Sarah', phone: '+255 689 771 220', favorite: true, avatarColor: palette[3]),
      ContactModel(id: 'ct5', name: 'Grace', phone: '+255 715 442 090', avatarColor: palette[4]),
      ContactModel(id: 'ct6', name: 'Emmanuel Kway', phone: '+255 787 552 018', avatarColor: palette[0]),
      ContactModel(id: 'ct7', name: 'Halima Juma', phone: '+255 713 908 774', avatarColor: palette[1]),
      ContactModel(id: 'ct8', name: 'Peter Mnyika', phone: '+255 767 003 981', saved: false, avatarColor: palette[2]),
    ];

    final seededGroups = [
      GroupModel(
        id: 'g1',
        name: 'Staff',
        description: 'Company staff broadcast list',
        createdAt: now.subtract(const Duration(days: 40)),
        updatedAt: now.subtract(const Duration(days: 2)),
        members: [
          GroupMemberModel(id: 'gm1', name: 'John', phone: '+255 712 000 111'),
          GroupMemberModel(id: 'gm2', name: 'Mary', phone: '+255 754 000 222'),
          GroupMemberModel(
              id: 'gm3',
              name: '+255 689 000 333',
              phone: '+255 689 000 333',
              saved: false),
          GroupMemberModel(
              id: 'gm4',
              name: '+255 621 000 444',
              phone: '+255 621 000 444',
              saved: false),
        ],
      ),
      GroupModel(
        id: 'g2',
        name: 'Students',
        description: 'MoCU internal-control research cohort',
        createdAt: now.subtract(const Duration(days: 90)),
        updatedAt: now.subtract(const Duration(days: 10)),
        members: List.generate(
          18,
          (i) => GroupMemberModel(
              id: 'sg$i',
              name: 'Student ${i + 1}',
              phone:
                  '+255 7${(10000000 + i * 37).toString().substring(0, 8)}'),
        ),
      ),
      GroupModel(
        id: 'g3',
        name: 'Church Members',
        description: 'Sunday announcements',
        createdAt: now.subtract(const Duration(days: 200)),
        updatedAt: now.subtract(const Duration(days: 5)),
        members: List.generate(
          12,
          (i) => GroupMemberModel(
              id: 'cg$i',
              name: 'Member ${i + 1}',
              phone: '+255 6${(20000000 + i * 51).toString().substring(0, 8)}',
              saved: i % 3 != 0),
        ),
      ),
      GroupModel(
        id: 'g4',
        name: 'Emergency Contacts',
        description: 'Critical contacts only',
        createdAt: now.subtract(const Duration(days: 12)),
        updatedAt: now.subtract(const Duration(days: 1)),
        members: [
          GroupMemberModel(id: 'ec1', name: 'Mama', phone: '+255 712 340 001'),
          GroupMemberModel(id: 'ec2', name: 'Office', phone: '+255 754 220 044'),
        ],
      ),
    ];

    final seededCampaigns = [
      CampaignModel(
        id: 'cm1',
        name: 'August Announcement',
        message: 'Dear members, our meeting will begin tomorrow at 10:00 AM.',
        date: now.subtract(const Duration(days: 3)),
        recipients: 450,
        sent: 450,
        delivered: 421,
        failed: 14,
        pending: 0,
        status: CampaignStatus.partiallyCompleted,
      ),
      CampaignModel(
        id: 'cm2',
        name: 'Fee Reminder',
        message: 'Reminder: association dues are due end of this week.',
        date: now.subtract(const Duration(days: 15)),
        recipients: 120,
        sent: 120,
        delivered: 120,
        failed: 0,
        pending: 0,
        status: CampaignStatus.completed,
      ),
      CampaignModel(
        id: 'cm3',
        name: 'Emergency Notice',
        message: 'Office closed tomorrow due to public holiday.',
        date: now.subtract(const Duration(hours: 6)),
        recipients: 2,
        sent: 2,
        delivered: 2,
        failed: 0,
        pending: 0,
        status: CampaignStatus.completed,
      ),
    ];

    final seededScheduled = [
      ScheduledMessage(
        id: 'sm1',
        recipient: 'John Michael',
        phone: '+255 621 004 552',
        message: 'Happy Birthday!',
        when: now.add(const Duration(days: 2, hours: 3)),
      ),
    ];

    conversations.addAll(seededConvos);
    contacts.addAll(seededContacts);
    groups.addAll(seededGroups);
    campaigns.addAll(seededCampaigns);
    scheduledMessages.addAll(seededScheduled);
    blockedNumbers.addAll(['+255 700 111 222', '+255 655 998 001']);

    try {
      await _db.upsertBatch(
          'conversations', [for (final c in conversations) c.toMap()]);
      await _db.upsertBatch('messages', [
        for (final c in conversations)
          for (final m in c.messages) m.toMap(c.id)
      ]);
      await _db.upsertBatch('contacts', [for (final c in contacts) c.toMap()]);
      await _db.upsertBatch('groups', [for (final g in groups) g.toMap()]);
      await _db.upsertBatch('group_members', [
        for (final g in groups) for (final m in g.members) m.toMap(g.id)
      ]);
      await _db.upsertBatch(
          'campaigns', [for (final c in campaigns) c.toMap()]);
      await _db.upsertBatch('scheduled_messages',
          [for (final s in scheduledMessages) s.toMap()]);
      for (final n in blockedNumbers) {
        await _db.addBlockedNumber(n);
      }
    } catch (_) {}
  }

  SmsMessageModel _seedMsg(String id, String body, MessageDirection direction,
      MessageStatus status, DateTime timestamp,
      {bool read = true}) {
    return SmsMessageModel(
      id: id,
      body: body,
      direction: direction,
      status: status,
      timestamp: timestamp,
      read: read,
    );
  }

  // -------------------------------------------------------------- scheduler

  void _startScheduler() {
    _schedulerTimer?.cancel();
    if (SmsPlatformBridge.isTestEnvironment) return;
    _schedulerTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      dispatchDueScheduledMessages();
    });
  }

  /// Sends every scheduled message whose time has come. Called by the
  /// periodic timer; also safe to call manually.
  Future<void> dispatchDueScheduledMessages() async {
    if (!initialized) return;
    final now = DateTime.now();
    final due = scheduledMessages
        .where((s) => !s.sent && !s.when.isAfter(now))
        .toList();
    if (due.isEmpty) return;
    for (final item in due) {
      item.sent = true;
      final sim = resolveDefaultSim();
      final status = await SmsPlatformBridge.sendSms(
        to: item.phone.isNotEmpty ? item.phone : normalizePhone(item.recipient),
        body: item.message,
        simId: sim.id,
      );
      final convo = ensureConversation(item.recipient,
          phone: item.phone.isNotEmpty ? item.phone : item.recipient);
      appendOutgoingRecord(convo, item.message, sim.label, status);
      scheduledMessages.remove(item);
      try {
        await _db.delete('scheduled_messages', item.id);
      } catch (_) {}
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- incoming

  Future<void> _onIncomingSms(IncomingSms sms) async {
    if (blockedNumbers.any((n) => normalizePhone(n) == normalizePhone(sms.phoneNumber))) {
      return;
    }
    final existing = findConversationByPhone(sms.phoneNumber);
    final convo = existing ??
        ensureConversation(sms.phoneNumber, phone: sms.phoneNumber, saved: false);
    convo.messages.add(SmsMessageModel(
      id: 'm${DateTime.now().microsecondsSinceEpoch}',
      body: sms.body,
      direction: MessageDirection.incoming,
      status: MessageStatus.delivered,
      timestamp: sms.timestamp,
    ));
    convo.unreadCount += 1;
    persistConversation(convo);
    persistMessages(convo);
    // The message is always stored; the toggle only governs the alert.
    if (notifyIncoming) {
      unawaited(playNotificationSound(notificationSounds['incoming'] ?? 'Default'));
    }
    notifyListeners();
  }

  // ------------------------------------------------------------- lookups

  ConversationModel? findConversationByPhone(String phone) {
    final n = normalizePhone(phone);
    for (final c in conversations) {
      if (normalizePhone(c.phoneNumber) == n) return c;
    }
    return null;
  }

  /// The address-book entry matching [phone], if any (normalized comparison).
  ContactModel? contactByPhone(String phone) {
    final n = normalizePhone(phone);
    if (n.isEmpty) return null;
    for (final c in contacts) {
      if (normalizePhone(c.phone) == n) return c;
    }
    return null;
  }

  /// The most trustworthy name for a conversation. Prefers the live contact
  /// name so a rename (or a device-contact sync) is reflected immediately,
  /// then the stored name, and finally the raw number.
  String conversationTitle(ConversationModel c) {
    final match = contactByPhone(c.phoneNumber);
    final contactName = match?.name.trim() ?? '';
    if (contactName.isNotEmpty) return contactName;
    final stored = c.contactName.trim();
    if (stored.isNotEmpty &&
        normalizePhone(stored) != normalizePhone(c.phoneNumber)) {
      return stored;
    }
    return c.phoneNumber;
  }

  /// Whether a conversation's number is a known (saved) contact. Keeps the
  /// chat list consistent even when the number arrived unsaved.
  bool conversationIsSaved(ConversationModel c) =>
      contactByPhone(c.phoneNumber) != null || c.isSaved;

  ConversationModel ensureConversation(String displayName,
      {required String phone, bool saved = true}) {
    final existing = findConversationByPhone(phone);
    if (existing != null) return existing;
    final convo = ConversationModel(
      id: 'c${DateTime.now().microsecondsSinceEpoch}',
      contactName: displayName,
      phoneNumber: phone,
      avatarColor: ConversationModel.colorForNewConversation(phone),
      isSaved: saved,
    );
    conversations.insert(0, convo);
    persistConversation(convo);
    notifyListeners();
    return convo;
  }

  SimProfile resolveDefaultSim() {
    final sims = SmsPlatformBridge.availableSims;
    if (defaultSimId >= 1 && defaultSimId <= sims.length) {
      return sims.firstWhere((s) => s.id == defaultSimId, orElse: () => sims.first);
    }
    return sims.first;
  }

  // ------------------------------------------------------------ conversations

  Future<void> persistConversation(ConversationModel c) async {
    try {
      await _db.upsert('conversations', c.toMap());
    } catch (_) {}
  }

  Future<void> persistMessages(ConversationModel c) async {
    try {
      await _db.replaceMessages(c.id, [for (final m in c.messages) m.toMap(c.id)]);
    } catch (_) {}
  }

  Future<void> markConversationRead(ConversationModel c) async {
    c.unreadCount = 0;
    var changed = false;
    for (final m in c.messages) {
      if (!m.read) {
        m.read = true;
        changed = true;
      }
    }
    await persistConversation(c);
    if (changed) await persistMessages(c);
    notifyListeners();
  }

  Future<void> setDraft(ConversationModel c, String draft) async {
    c.draft = draft;
    await persistConversation(c);
  }

  Future<void> deleteConversation(String id) async {
    conversations.removeWhere((x) => x.id == id);
    try {
      await _db.deleteMessagesOfConversation(id);
      await _db.delete('conversations', id);
    } catch (_) {}
    notifyListeners();
  }

  /// Records an outgoing message that was already handled by the bridge
  /// (used by scheduled dispatch).
  Future<void> appendOutgoingRecord(ConversationModel convo, String body,
      String simLabel, MessageStatus status) async {
    final msg = SmsMessageModel(
      id: 'm${DateTime.now().microsecondsSinceEpoch}',
      body: body,
      direction: MessageDirection.outgoing,
      status: status,
      timestamp: DateTime.now(),
      simLabel: simLabel,
    );
    convo.messages.add(msg);
    await persistConversation(convo);
    await persistMessages(convo);
    notifyListeners();
  }

  // ---------------------------------------------------------------- contacts

  bool _deviceContactsSynced = false;

  /// Imports the device address book into the app contact list. Idempotent:
  /// numbers already known (normalized comparison) are skipped and stable ids
  /// (`dc_<normalized>`) prevent duplicates across runs.
  Future<void> syncDeviceContacts({bool force = false}) async {
    if (!initialized) return;
    if (_deviceContactsSynced && !force) return;
    _deviceContactsSynced = true;
    if (!SmsPlatformBridge.nativeAvailable) return;
    if (!await PermissionService.hasContacts) return;
    final device = await SmsPlatformBridge.fetchDeviceContacts();
    if (device.isEmpty) return;
    final existingNorms =
        <String>{for (final c in contacts) normalizePhone(c.phone)};
    final fresh = <ContactModel>[];
    for (final entry in device) {
      final name = (entry['name'] ?? '').trim();
      final phone = (entry['phoneNumber'] ?? '').trim();
      final norm = normalizePhone(phone);
      if (name.isEmpty || norm.isEmpty) continue;
      if (existingNorms.contains(norm)) continue;
      if (blockedNumbers.any((n) => normalizePhone(n) == norm)) continue;
      existingNorms.add(norm);
      fresh.add(ContactModel(
        id: 'dc_$norm',
        name: name,
        phone: phone,
        avatarColor:
            kAvatarPalette[name.hashCode.abs() % kAvatarPalette.length],
      ));
    }
    if (fresh.isEmpty) return;
    contacts.addAll(fresh);
    try {
      await _db.upsertBatch('contacts', [for (final c in fresh) c.toMap()]);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> upsertContact(ContactModel c) async {
    if (!contacts.any((x) => x.id == c.id)) contacts.add(c);
    try {
      await _db.upsert('contacts', c.toMap());
    } catch (_) {}
    notifyListeners();
  }

  Future<void> deleteContact(String id) async {
    contacts.removeWhere((x) => x.id == id);
    try {
      await _db.delete('contacts', id);
    } catch (_) {}
    notifyListeners();
  }

  // ------------------------------------------------------------------ groups

  Future<void> upsertGroup(GroupModel g) async {
    if (!groups.any((x) => x.id == g.id)) groups.add(g);
    try {
      await _db.upsert('groups', g.toMap());
      await _db.deleteMembersOfGroup(g.id);
      await _db.upsertBatch(
          'group_members', [for (final m in g.members) m.toMap(g.id)]);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> deleteGroup(String id) async {
    groups.removeWhere((g) => g.id == id);
    try {
      await _db.deleteMembersOfGroup(id);
      await _db.delete('groups', id);
    } catch (_) {}
    notifyListeners();
  }

  // --------------------------------------------------------------- campaigns

  Future<void> insertCampaign(CampaignModel c) async {
    campaigns.insert(0, c);
    await persistCampaign(c);
    notifyListeners();
  }

  Future<void> persistCampaign(CampaignModel c) async {
    try {
      await _db.upsert('campaigns', c.toMap());
    } catch (_) {}
  }

  // --------------------------------------------------------------- scheduled

  Future<void> addScheduled(ScheduledMessage s) async {
    scheduledMessages.add(s);
    try {
      await _db.upsert('scheduled_messages', s.toMap());
    } catch (_) {}
    notifyListeners();
  }

  Future<void> deleteScheduled(String id) async {
    scheduledMessages.removeWhere((s) => s.id == id);
    try {
      await _db.delete('scheduled_messages', id);
    } catch (_) {}
    notifyListeners();
  }

  // ----------------------------------------------------------------- blocked

  Future<void> blockNumber(String number) async {
    final n = normalizePhone(number);
    if (!blockedNumbers.contains(number)) blockedNumbers.add(number);
    try {
      await _db.addBlockedNumber(number);
    } catch (_) {}
    debugPrint('Blocked $n');
    notifyListeners();
  }

  Future<void> unblockNumber(String number) async {
    blockedNumbers.remove(number);
    try {
      await _db.removeBlockedNumber(number);
    } catch (_) {}
    notifyListeners();
  }

  // ---------------------------------------------------------------- settings

  // ------------------------------------------------- notification sounds

  Future<void> setNotificationSound(String category, String value) async {
    notificationSounds[category] = value;
    await _saveSetting('sound_$category', value);
    await playNotificationSound(value);
    notifyListeners();
  }

  // ------------------------------------------------------------------ backup

  Map<String, dynamic> _settingsSnapshot() => {
        'themePreference': themePreference,
        'confirmBeforeBulk': confirmBeforeBulk,
        'autoSaveDrafts': autoSaveDrafts,
        'markReadOnOpen': markReadOnOpen,
        'deliveryReports': deliveryReports,
        'autoRetry': autoRetry,
        'defaultSimId': defaultSimId,
        'notifyIncoming': notifyIncoming,
        'notifyDelivered': notifyDelivered,
        'notifyFailed': notifyFailed,
        'notifyBulkComplete': notifyBulkComplete,
        'hidePreview': hidePreview,
        'whatsAppDetection': whatsAppDetection,
        'notificationSounds': Map<String, String>.from(notificationSounds),
      };

  /// Writes settings + groups to a JSON backup file and returns its path
  /// (null when storage is unavailable). Security settings (app-lock PIN) are
  /// intentionally never included in the backup.
  Future<String?> exportBackup() async {
    try {
      final payload = <String, dynamic>{
        'app': 'JerrySMS',
        'format': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'settings': _settingsSnapshot(),
        'groups': [
          for (final g in groups)
            {
              ...g.toMap(),
              'members': [for (final m in g.members) m.toMap(g.id)],
            }
        ],
      };
      final path = await BackupService.write(payload);
      lastBackupAt = DateTime.now();
      lastBackupPath = path;
      await _saveSetting('lastBackupAt', lastBackupAt!.toIso8601String());
      await _saveSetting('lastBackupPath', path);
      notifyListeners();
      return path;
    } catch (_) {
      return null;
    }
  }

  /// Restores settings + groups from the newest readable backup.
  /// Returns the number of groups restored, or null when no backup exists.
  Future<int?> restoreLatestBackup() async {
    final payload = await BackupService.readLatest();
    if (payload == null) return null;
    final settings = payload['settings'];
    if (settings is Map) {
      await _applyRestoredSettings(
          settings.map((k, v) => MapEntry(k.toString(), v)));
    }
    final rawGroups = payload['groups'];
    var restored = 0;
    if (rawGroups is List) {
      for (final entry in rawGroups) {
        if (entry is! Map) continue;
        final map = entry.map((k, v) => MapEntry(k.toString(), v));
        final group = GroupModel.fromMap(map);
        final members = <GroupMemberModel>[];
        final rawMembers = map['members'];
        if (rawMembers is List) {
          for (final m in rawMembers) {
            if (m is Map) {
              members.add(GroupMemberModel.fromMap(
                  m.map((k, v) => MapEntry(k.toString(), v))));
            }
          }
        }
        group.members = members;
        groups.removeWhere((g) => g.id == group.id);
        await upsertGroup(group);
        restored++;
      }
    }
    notifyListeners();
    return restored;
  }

  Future<void> _applyRestoredSettings(Map<String, dynamic> s) async {
    bool b(String k, bool dflt) => s[k] is bool ? s[k] as bool : dflt;
    final sounds = s['notificationSounds'];
    if (sounds is Map) {
      sounds.forEach((k, v) {
        final key = k.toString();
        if (notificationSounds.containsKey(key) && v != null) {
          notificationSounds[key] = v.toString();
        }
      });
    }
    await update(
      themePreference: s['themePreference']?.toString(),
      confirmBeforeBulk: b('confirmBeforeBulk', confirmBeforeBulk),
      autoSaveDrafts: b('autoSaveDrafts', autoSaveDrafts),
      markReadOnOpen: b('markReadOnOpen', markReadOnOpen),
      deliveryReports: b('deliveryReports', deliveryReports),
      autoRetry: b('autoRetry', autoRetry),
      defaultSimId: s['defaultSimId'] is int
          ? s['defaultSimId'] as int
          : int.tryParse('${s['defaultSimId']}'),
      notifyIncoming: b('notifyIncoming', notifyIncoming),
      notifyDelivered: b('notifyDelivered', notifyDelivered),
      notifyFailed: b('notifyFailed', notifyFailed),
      notifyBulkComplete: b('notifyBulkComplete', notifyBulkComplete),
      hidePreview: b('hidePreview', hidePreview),
      whatsAppDetection: s['whatsAppDetection']?.toString(),
    );
    for (final key in notificationSounds.keys) {
      await _saveSetting('sound_$key', notificationSounds[key] ?? 'Default');
    }
  }

  // ---------------------------------------------------------------- app lock

  Future<void> setAppLockPin(String pin) async {
    appLockPinHash = hashPin(pin);
    await _saveSetting('appLockPinHash', appLockPinHash);
    notifyListeners();
  }

  Future<void> clearAppLockPin() async {
    appLockPinHash = '';
    await _saveSetting('appLockPinHash', '');
    notifyListeners();
  }

  bool verifyPin(String pin) => hasAppLockPin && hashPin(pin) == appLockPinHash;

  /// Locks the app immediately (called on launch and on resume).
  void lockNow() {
    if (appLock) locked.value = true;
  }

  void unlock() => locked.value = false;

  Future<void> update({
    bool? darkMode,
    String? themePreference,
    bool? confirmBeforeBulk,
    bool? autoSaveDrafts,
    bool? markReadOnOpen,
    bool? deliveryReports,
    bool? autoRetry,
    int? defaultSimId,
    bool? notifyIncoming,
    bool? notifyDelivered,
    bool? notifyFailed,
    bool? notifyBulkComplete,
    bool? appLock,
    bool? biometric,
    bool? hidePreview,
    String? whatsAppDetection,
    bool? onboardingDone,
  }) async {
    final previousAppearance = this.themePreference;
    if (themePreference != null) {
      this.themePreference = themePreference;
      this.darkMode = themePreference == 'dark';
    }
    if (darkMode != null) {
      this.darkMode = darkMode;
      this.themePreference = darkMode ? 'dark' : 'light';
    }
    if (this.themePreference != previousAppearance) {
      appearance.value = this.themePreference;
    }
    if (confirmBeforeBulk != null) this.confirmBeforeBulk = confirmBeforeBulk;
    if (autoSaveDrafts != null) this.autoSaveDrafts = autoSaveDrafts;
    if (markReadOnOpen != null) this.markReadOnOpen = markReadOnOpen;
    if (deliveryReports != null) this.deliveryReports = deliveryReports;
    if (autoRetry != null) this.autoRetry = autoRetry;
    if (defaultSimId != null) this.defaultSimId = defaultSimId;
    if (notifyIncoming != null) this.notifyIncoming = notifyIncoming;
    if (notifyDelivered != null) this.notifyDelivered = notifyDelivered;
    if (notifyFailed != null) this.notifyFailed = notifyFailed;
    if (notifyBulkComplete != null) this.notifyBulkComplete = notifyBulkComplete;
    if (appLock != null) {
      this.appLock = appLock;
      if (!appLock) {
        locked.value = false;
      } else if (hasAppLockPin) {
        locked.value = true;
      }
    }
    if (biometric != null) this.biometric = biometric;
    if (hidePreview != null) this.hidePreview = hidePreview;
    if (whatsAppDetection != null) this.whatsAppDetection = whatsAppDetection;
    if (onboardingDone != null) this.onboardingDone = onboardingDone;

    await _saveSetting('darkMode', this.darkMode ? 1 : 0);
    await _saveSetting('themePreference', this.themePreference);
    await _saveSetting('confirmBeforeBulk', this.confirmBeforeBulk ? 1 : 0);
    await _saveSetting('autoSaveDrafts', this.autoSaveDrafts ? 1 : 0);
    await _saveSetting('markReadOnOpen', this.markReadOnOpen ? 1 : 0);
    await _saveSetting('deliveryReports', this.deliveryReports ? 1 : 0);
    await _saveSetting('autoRetry', this.autoRetry ? 1 : 0);
    await _saveSetting('defaultSimId', this.defaultSimId);
    await _saveSetting('notifyIncoming', this.notifyIncoming ? 1 : 0);
    await _saveSetting('notifyDelivered', this.notifyDelivered ? 1 : 0);
    await _saveSetting('notifyFailed', this.notifyFailed ? 1 : 0);
    await _saveSetting('notifyBulkComplete', this.notifyBulkComplete ? 1 : 0);
    await _saveSetting('appLock', this.appLock ? 1 : 0);
    await _saveSetting('biometric', this.biometric ? 1 : 0);
    await _saveSetting('hidePreview', this.hidePreview ? 1 : 0);
    await _saveSetting('whatsAppDetection', this.whatsAppDetection);
    await _saveSetting('onboardingDone', this.onboardingDone ? 1 : 0);
    notifyListeners();
  }
}

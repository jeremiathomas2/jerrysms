// =============================================================================
// JerrySMS — Advanced Android SMS Application (Flutter / single-file UI shell)
// -----------------------------------------------------------------------------
// Style:      Glassmorphism (frosted-glass cards, blurred backdrops)
// Palette:    Primary  -> White        (0xFFFFFFFF)
//             Accent   -> Dark Blue    (0xFF0B1D3A)
// Navigation: Glass bottom navigation bar with 5 sections
//             Messages · Contacts · Groups · Bulk SMS · Settings
//
// IMPORTANT — SCOPE OF THIS FILE
// -----------------------------------------------------------------------------
// This file implements the complete **UI/UX layer** described in the JerrySMS
// requirements spec (messaging, delivery-status ticks, contacts, WhatsApp
// indicator, groups with saved/unsaved numbers, bulk SMS with recipient
// review + progress + campaign history, SIM selection, notifications,
// scheduling, archive/blocked/privacy settings, etc.) using realistic mock
// data and full local interactivity (search, filters, dialogs, simulated
// sending progress, etc.).
//
// Real SMS sending/receiving, default-SMS-app registration, dual-SIM
// subscription APIs, Contacts Provider access, and WhatsApp intent detection
// require native Android platform channels (telephony, Telephony.Sms
// ContentProvider, SubscriptionManager, ContactsContract, PackageManager)
// which cannot run inside a single Dart file / this sandbox. Everywhere the
// spec called for a native capability, this file exposes the matching
// screen/flow wired to a small service abstraction (see `SmsPlatformBridge`
// near the top) so a real implementation can be dropped in without touching
// any UI code.
//
// Drop this file in as lib/main.dart of a Flutter project with:
//   flutter create jerry_sms
// then replace lib/main.dart with this file and `flutter run`.
// =============================================================================

import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const JerrySmsApp());
}

// =============================================================================
// THEME
// =============================================================================

const Color kPrimaryWhite = Color(0xFFFFFFFF);
const Color kAccentDarkBlue = Color(0xFF0B1D3A);
const Color kAccentDarkBlueSoft = Color(0xFF16305C);
const Color kBgTop = Color(0xFFEAF0FB);
const Color kBgBottom = Color(0xFFDCE6F7);
const Color kSuccessGreen = Color(0xFF1F9D66);
const Color kFailRed = Color(0xFFD64545);
const Color kPendingAmber = Color(0xFFC98A1B);

class JerrySmsApp extends StatelessWidget {
  const JerrySmsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JerrySMS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.transparent,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: kAccentDarkBlue,
          primary: kAccentDarkBlue,
          secondary: kAccentDarkBlueSoft,
          surface: kPrimaryWhite,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: kAccentDarkBlue,
          centerTitle: false,
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? kAccentDarkBlue : Colors.white,
          ),
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? kAccentDarkBlue.withOpacity(0.5)
                : Colors.black12,
          ),
        ),
      ),
      home: const AppRoot(),
    );
  }
}

/// Wraps every screen with the shared frosted-glass background so glass
/// cards have something translucent to sit on top of.
class GlassBackground extends StatelessWidget {
  final Widget child;
  const GlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [kBgTop, kBgBottom],
            ),
          ),
        ),
        Positioned(
          top: -80,
          left: -60,
          child: _blurBlob(220, kAccentDarkBlue.withOpacity(0.18)),
        ),
        Positioned(
          top: 220,
          right: -100,
          child: _blurBlob(260, kAccentDarkBlueSoft.withOpacity(0.14)),
        ),
        Positioned(
          bottom: -100,
          left: -60,
          child: _blurBlob(240, kAccentDarkBlue.withOpacity(0.12)),
        ),
        child,
      ],
    );
  }

  Widget _blurBlob(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

/// Core reusable frosted-glass container.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final double opacity;
  final VoidCallback? onTap;
  final Color? tint;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 20,
    this.blur = 18,
    this.opacity = 0.55,
    this.onTap,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final card = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: (tint ?? Colors.white).withOpacity(opacity),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withOpacity(0.6), width: 1.1),
            boxShadow: [
              BoxShadow(
                color: kAccentDarkBlue.withOpacity(0.06),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: card),
    );
  }
}

// =============================================================================
// PLATFORM BRIDGE ABSTRACTION
// (stubbed for this UI shell — wire up MethodChannels to native code here)
// =============================================================================

class SimProfile {
  final int id;
  final String carrierName;
  final String label;
  const SimProfile({required this.id, required this.carrierName, required this.label});
}

class SmsPlatformBridge {
  static final List<SimProfile> availableSims = const [
    SimProfile(id: 1, carrierName: 'Vodacom', label: 'SIM 1'),
    SimProfile(id: 2, carrierName: 'Airtel', label: 'SIM 2'),
  ];

  /// Stub: in production this calls SmsManager.sendTextMessage via a
  /// MethodChannel and listens for SENT/DELIVERED PendingIntents.
  static Future<MessageStatus> sendSms({
    required String to,
    required String body,
    required int simId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 350));
    return MessageStatus.sent;
  }

  /// Stub: real implementation queries PackageManager for the WhatsApp
  /// package and, where supported, uses public availability signals.
  static bool? whatsAppAvailability(String phone) {
    final sum = phone.codeUnits.fold<int>(0, (a, b) => a + b);
    if (sum % 5 == 0) return null; // Unknown
    return sum % 2 == 0;
  }
}

// =============================================================================
// DATA MODELS
// =============================================================================

enum MessageDirection { incoming, outgoing }

enum MessageStatus { draft, pending, sending, sent, delivered, failed }

enum CampaignStatus { draft, queued, sending, completed, partiallyCompleted, failed, cancelled }

class SmsMessageModel {
  String id;
  String body;
  MessageDirection direction;
  MessageStatus status;
  DateTime timestamp;
  String simLabel;
  bool read;

  SmsMessageModel({
    required this.id,
    required this.body,
    required this.direction,
    required this.status,
    required this.timestamp,
    this.simLabel = 'SIM 1',
    this.read = true,
  });
}

class ConversationModel {
  final String id;
  String contactName;
  final String phoneNumber;
  final Color avatarColor;
  final bool isSaved;
  bool pinned;
  bool muted;
  bool archived;
  bool blocked;
  int unreadCount;
  List<SmsMessageModel> messages;
  String draft;

  ConversationModel({
    required this.id,
    required this.contactName,
    required this.phoneNumber,
    required this.avatarColor,
    this.isSaved = true,
    this.pinned = false,
    this.muted = false,
    this.archived = false,
    this.blocked = false,
    this.unreadCount = 0,
    List<SmsMessageModel>? messages,
    this.draft = '',
  }) : messages = messages ?? [];

  SmsMessageModel? get lastMessage => messages.isEmpty ? null : messages.last;

  bool? get hasWhatsApp => SmsPlatformBridge.whatsAppAvailability(phoneNumber);
}

class ContactModel {
  final String id;
  String name;
  String phone;
  bool favorite;
  bool saved;
  final Color avatarColor;

  ContactModel({
    required this.id,
    required this.name,
    required this.phone,
    this.favorite = false,
    this.saved = true,
    required this.avatarColor,
  });

  bool? get hasWhatsApp => SmsPlatformBridge.whatsAppAvailability(phone);
}

class GroupMemberModel {
  final String id;
  String name;
  String phone;
  bool saved;
  GroupMemberModel({required this.id, required this.name, required this.phone, this.saved = true});
}

class GroupModel {
  final String id;
  String name;
  String description;
  final DateTime createdAt;
  DateTime updatedAt;
  List<GroupMemberModel> members;

  GroupModel({
    required this.id,
    required this.name,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    List<GroupMemberModel>? members,
  }) : members = members ?? [];
}

class CampaignModel {
  final String id;
  String name;
  String message;
  final DateTime date;
  int recipients;
  int sent;
  int delivered;
  int failed;
  int pending;
  CampaignStatus status;

  CampaignModel({
    required this.id,
    required this.name,
    required this.message,
    required this.date,
    required this.recipients,
    this.sent = 0,
    this.delivered = 0,
    this.failed = 0,
    this.pending = 0,
    this.status = CampaignStatus.draft,
  });
}

// =============================================================================
// MOCK DATA STORE (in-memory "repository" for this UI shell)
// =============================================================================

class AppData {
  AppData._internal() {
    _seed();
  }
  static final AppData instance = AppData._internal();

  final List<ConversationModel> conversations = [];
  final List<ContactModel> contacts = [];
  final List<GroupModel> groups = [];
  final List<CampaignModel> campaigns = [];
  final List<String> blockedNumbers = [];

  // ---- settings (kept simple, in-memory) ----
  bool darkMode = false;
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

  void _seed() {
    final now = DateTime.now();
    final palette = [
      kAccentDarkBlue,
      kAccentDarkBlueSoft,
      const Color(0xFF2E5C8A),
      const Color(0xFF4A7FB5),
      const Color(0xFF7396B8),
    ];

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

    conversations.addAll([
      mk('c1', 'Mama', '+255 712 340 001', palette[0], pinned: true, msgs: [
        SmsMessageModel(
            id: 'm1',
            body: 'Umefika salama?',
            direction: MessageDirection.incoming,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(hours: 3))),
        SmsMessageModel(
            id: 'm2',
            body: 'Ndiyo mama, nimefika salama.',
            direction: MessageDirection.outgoing,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(hours: 2, minutes: 55))),
      ]),
      mk('c2', 'Office', '+255 754 220 044', palette[1], pinned: true, msgs: [
        SmsMessageModel(
            id: 'm3',
            body: 'Report has been received',
            direction: MessageDirection.incoming,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(days: 1))),
      ]),
      mk('c3', 'John Michael', '+255 621 004 552', palette[2], msgs: [
        SmsMessageModel(
            id: 'm4',
            body: 'Are you coming tomorrow?',
            direction: MessageDirection.incoming,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(minutes: 40))),
        SmsMessageModel(
            id: 'm5',
            body: 'Yes, I will be there by 10am.',
            direction: MessageDirection.outgoing,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(minutes: 35))),
      ]),
      mk('c4', 'Sarah', '+255 689 771 220', palette[3], unread: 2, msgs: [
        SmsMessageModel(
            id: 'm6',
            body: 'Meeting starts at 9:00 AM',
            direction: MessageDirection.incoming,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(minutes: 12)),
            read: false),
        SmsMessageModel(
            id: 'm7',
            body: 'Bring the attendance sheet please',
            direction: MessageDirection.incoming,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(minutes: 10)),
            read: false),
      ]),
      mk('c5', 'Peter Mnyika', '+255 767 003 981', palette[4], saved: false, msgs: [
        SmsMessageModel(
            id: 'm8',
            body: 'Order confirmed, thank you.',
            direction: MessageDirection.outgoing,
            status: MessageStatus.failed,
            timestamp: now.subtract(const Duration(hours: 5))),
      ]),
      mk('c6', '+255 622 998 213', '+255 622 998 213', palette[0], saved: false, msgs: [
        SmsMessageModel(
            id: 'm9',
            body: 'Habari, hii number ni ya nani?',
            direction: MessageDirection.incoming,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(hours: 8)),
            read: false),
      ], unread: 1),
      mk('c7', 'TRA Alerts', '15020', palette[1], msgs: [
        SmsMessageModel(
            id: 'm10',
            body: 'Kumbuka kuwasilisha makadirio ya kodi kabla ya tarehe 30.',
            direction: MessageDirection.incoming,
            status: MessageStatus.delivered,
            timestamp: now.subtract(const Duration(days: 2))),
      ]),
      mk('c8', 'Grace', '+255 715 442 090', palette[2], msgs: [
        SmsMessageModel(
            id: 'm11',
            body: 'Naomba deadline iongezwe kidogo',
            direction: MessageDirection.incoming,
            status: MessageStatus.pending,
            timestamp: now.subtract(const Duration(minutes: 2))),
      ]),
    ]);

    contacts.addAll([
      ContactModel(id: 'ct1', name: 'Mama', phone: '+255 712 340 001', favorite: true, avatarColor: palette[0]),
      ContactModel(id: 'ct2', name: 'Office', phone: '+255 754 220 044', avatarColor: palette[1]),
      ContactModel(id: 'ct3', name: 'John Michael', phone: '+255 621 004 552', avatarColor: palette[2]),
      ContactModel(id: 'ct4', name: 'Sarah', phone: '+255 689 771 220', favorite: true, avatarColor: palette[3]),
      ContactModel(id: 'ct5', name: 'Grace', phone: '+255 715 442 090', avatarColor: palette[4]),
      ContactModel(id: 'ct6', name: 'Emmanuel Kway', phone: '+255 787 552 018', avatarColor: palette[0]),
      ContactModel(id: 'ct7', name: 'Halima Juma', phone: '+255 713 908 774', avatarColor: palette[1]),
      ContactModel(id: 'ct8', name: 'Peter Mnyika', phone: '+255 767 003 981', saved: false, avatarColor: palette[2]),
    ]);

    groups.addAll([
      GroupModel(
        id: 'g1',
        name: 'Staff',
        description: 'Company staff broadcast list',
        createdAt: now.subtract(const Duration(days: 40)),
        updatedAt: now.subtract(const Duration(days: 2)),
        members: [
          GroupMemberModel(id: 'gm1', name: 'John', phone: '+255 712 000 111'),
          GroupMemberModel(id: 'gm2', name: 'Mary', phone: '+255 754 000 222'),
          GroupMemberModel(id: 'gm3', name: '+255 689 000 333', phone: '+255 689 000 333', saved: false),
          GroupMemberModel(id: 'gm4', name: '+255 621 000 444', phone: '+255 621 000 444', saved: false),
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
          (i) => GroupMemberModel(id: 'sg$i', name: 'Student ${i + 1}', phone: '+255 7${(10000000 + i * 37).toString().substring(0, 8)}'),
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
          (i) => GroupMemberModel(id: 'cg$i', name: 'Member ${i + 1}', phone: '+255 6${(20000000 + i * 51).toString().substring(0, 8)}', saved: i % 3 != 0),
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
    ]);

    campaigns.addAll([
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
    ]);

    blockedNumbers.addAll(['+255 700 111 222', '+255 655 998 001']);
  }
}

// =============================================================================
// HELPERS
// =============================================================================

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return '#';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
}

String formatClock(DateTime dt) {
  final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final m = dt.minute.toString().padLeft(2, '0');
  final ampm = dt.hour >= 12 ? 'PM' : 'AM';
  return '$h:$m $ampm';
}

String formatRelativeDay(DateTime dt) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(dt.year, dt.month, dt.day);
  final diff = today.difference(that).inDays;
  if (diff == 0) return formatClock(dt);
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][dt.weekday - 1];
  return '${dt.day}/${dt.month}/${dt.year % 100}';
}

int smsSegmentCount(String text) {
  if (text.isEmpty) return 0;
  final isGsm7 = RegExp(r'^[\x00-\x7F£€¥]*$').hasMatch(text);
  final singleLimit = isGsm7 ? 160 : 70;
  final multiLimit = isGsm7 ? 153 : 67;
  if (text.length <= singleLimit) return 1;
  return (text.length / multiLimit).ceil();
}

String normalizePhone(String raw) => raw.replaceAll(RegExp(r'[\s\-()]'), '');

Widget statusIcon(MessageStatus status, {double size = 15}) {
  switch (status) {
    case MessageStatus.pending:
    case MessageStatus.sending:
      return Icon(Icons.schedule_rounded, size: size, color: kPendingAmber);
    case MessageStatus.sent:
      return Icon(Icons.check_rounded, size: size, color: Colors.black45);
    case MessageStatus.delivered:
      return Icon(Icons.done_all_rounded, size: size, color: kAccentDarkBlue);
    case MessageStatus.failed:
      return Icon(Icons.error_outline_rounded, size: size, color: kFailRed);
    case MessageStatus.draft:
      return Icon(Icons.edit_note_rounded, size: size, color: Colors.black38);
  }
}

String statusLabel(MessageStatus status) {
  switch (status) {
    case MessageStatus.pending:
      return 'Pending';
    case MessageStatus.sending:
      return 'Sending';
    case MessageStatus.sent:
      return 'Sent';
    case MessageStatus.delivered:
      return 'Delivered';
    case MessageStatus.failed:
      return 'Failed';
    case MessageStatus.draft:
      return 'Draft';
  }
}

// =============================================================================
// APP ROOT + BOTTOM NAV SHELL
// =============================================================================

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});
  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  int _index = 0;

  final _screens = const [
    MessagesScreen(),
    ContactsScreen(),
    GroupsScreen(),
    BulkSmsScreen(),
    SettingsScreen(),
  ];

  static const _tabs = [
    _TabSpec(icon: Icons.chat_bubble_rounded, label: 'Messages'),
    _TabSpec(icon: Icons.contacts_rounded, label: 'Contacts'),
    _TabSpec(icon: Icons.groups_rounded, label: 'Groups'),
    _TabSpec(icon: Icons.campaign_rounded, label: 'Bulk SMS'),
    _TabSpec(icon: Icons.settings_rounded, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: _index, children: _screens),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: GlassCard(
              radius: 26,
              opacity: 0.65,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(_tabs.length, (i) {
                  final selected = i == _index;
                  final tab = _tabs[i];
                  return Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(() => _index = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: selected ? kAccentDarkBlue.withOpacity(0.12) : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(tab.icon, size: 22, color: selected ? kAccentDarkBlue : Colors.black45),
                            const SizedBox(height: 3),
                            Text(
                              tab.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                color: selected ? kAccentDarkBlue : Colors.black45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabSpec {
  final IconData icon;
  final String label;
  const _TabSpec({required this.icon, required this.label});
}

// =============================================================================
// SHARED SMALL WIDGETS
// =============================================================================

class GlassSearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  const GlassSearchField({super.key, required this.hint, required this.onChanged, this.controller});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      opacity: 0.55,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const Icon(Icons.search_rounded, color: kAccentDarkBlue, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: hint,
                  hintStyle: const TextStyle(color: Colors.black45, fontSize: 14),
                  isCollapsed: true,
                ),
                style: const TextStyle(fontSize: 14, color: kAccentDarkBlue),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FilterChipsRow extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;
  const FilterChipsRow({super.key, required this.options, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final opt = options[i];
          final isSel = opt == selected;
          return GestureDetector(
            onTap: () => onSelect(opt),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSel ? kAccentDarkBlue : Colors.white.withOpacity(0.55),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isSel ? kAccentDarkBlue : Colors.white.withOpacity(0.8)),
              ),
              alignment: Alignment.center,
              child: Text(
                opt,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isSel ? Colors.white : kAccentDarkBlue,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String text;
  final IconData? icon;
  const SectionLabel(this.text, {super.key, this.icon});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 15, color: kAccentDarkBlue), const SizedBox(width: 6)],
          Text(
            text.toUpperCase(),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: kAccentDarkBlue,
            ),
          ),
        ],
      ),
    );
  }
}

Widget avatarFor(String name, Color color, {double radius = 22, bool saved = true}) {
  return CircleAvatar(
    radius: radius,
    backgroundColor: color.withOpacity(saved ? 1 : 0.55),
    child: Text(
      initialsOf(name),
      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: radius * 0.62),
    ),
  );
}

void showGlassSnack(BuildContext context, String message, {IconData icon = Icons.check_circle_rounded}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: kAccentDarkBlue,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Row(children: [Icon(icon, color: Colors.white, size: 18), const SizedBox(width: 10), Expanded(child: Text(message))]),
      duration: const Duration(seconds: 2),
    ),
  );
}

// =============================================================================
// MESSAGES SCREEN
// =============================================================================

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final data = AppData.instance;
  String filter = 'All';
  String query = '';
  final _searchCtrl = TextEditingController();

  static const filters = ['All', 'Unread', 'Read', 'Sent', 'Failed', 'Pending', 'Drafts'];

  List<ConversationModel> get _filtered {
    var list = data.conversations.where((c) => !c.archived && !c.blocked).toList();

    if (query.trim().isNotEmpty) {
      final q = query.toLowerCase();
      list = list.where((c) =>
          c.contactName.toLowerCase().contains(q) ||
          c.phoneNumber.contains(q) ||
          (c.lastMessage?.body.toLowerCase().contains(q) ?? false)).toList();
    }

    switch (filter) {
      case 'Unread':
        list = list.where((c) => c.unreadCount > 0).toList();
        break;
      case 'Read':
        list = list.where((c) => c.unreadCount == 0).toList();
        break;
      case 'Sent':
        list = list.where((c) => c.lastMessage?.direction == MessageDirection.outgoing).toList();
        break;
      case 'Failed':
        list = list.where((c) => c.messages.any((m) => m.status == MessageStatus.failed)).toList();
        break;
      case 'Pending':
        list = list.where((c) => c.messages.any((m) => m.status == MessageStatus.pending || m.status == MessageStatus.sending)).toList();
        break;
      case 'Drafts':
        list = list.where((c) => c.draft.trim().isNotEmpty).toList();
        break;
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
    final pinned = _filtered.where((c) => c.pinned).toList();
    final others = _filtered.where((c) => !c.pinned).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('JerrySMS', style: TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue)),
        actions: [
          IconButton(
            icon: const Icon(Icons.archive_outlined, color: kAccentDarkBlue),
            tooltip: 'Archived',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ArchivedScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded, color: kAccentDarkBlue),
            onPressed: () => _openMenu(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAccentDarkBlue,
        icon: const Icon(Icons.add_comment_rounded, color: Colors.white),
        label: const Text('New SMS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        onPressed: () async {
          final contact = await Navigator.push<ContactModel>(
            context,
            MaterialPageRoute(builder: (_) => const PickContactScreen()),
          );
          if (contact != null) _openOrCreateConversation(contact);
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        children: [
          GlassSearchField(hint: 'Search contacts, numbers, messages…', controller: _searchCtrl, onChanged: (v) => setState(() => query = v)),
          const SizedBox(height: 12),
          FilterChipsRow(options: filters, selected: filter, onSelect: (f) => setState(() => filter = f)),
          if (pinned.isNotEmpty) ...[
            const SectionLabel('Pinned', icon: Icons.push_pin_rounded),
            ...pinned.map((c) => _ConvoTile(convo: c, onTap: () => _openConversation(c), onLongPress: () => _showConvoActions(c))),
          ],
          const SectionLabel('Conversations', icon: Icons.forum_rounded),
          if (others.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: Text('No conversations match this filter', style: TextStyle(color: Colors.black45))),
            ),
          ...others.map((c) => _ConvoTile(convo: c, onTap: () => _openConversation(c), onLongPress: () => _showConvoActions(c))),
        ],
      ),
    );
  }

  void _openConversation(ConversationModel c) async {
    if (data.markReadOnOpen) {
      setState(() {
        c.unreadCount = 0;
        for (final m in c.messages) {
          m.read = true;
        }
      });
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ConversationScreen(conversationId: c.id)));
    setState(() {});
  }

  void _openOrCreateConversation(ContactModel contact) {
    var convo = data.conversations.firstWhere(
      (c) => normalizePhone(c.phoneNumber) == normalizePhone(contact.phone),
      orElse: () {
        final c = ConversationModel(
          id: 'c${DateTime.now().millisecondsSinceEpoch}',
          contactName: contact.name,
          phoneNumber: contact.phone,
          avatarColor: contact.avatarColor,
          isSaved: contact.saved,
        );
        data.conversations.insert(0, c);
        return c;
      },
    );
    _openConversation(convo);
  }

  void _showConvoActions(ConversationModel c) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(children: [
        _sheetAction(Icons.push_pin_rounded, c.pinned ? 'Unpin' : 'Pin', () => setState(() => c.pinned = !c.pinned)),
        _sheetAction(Icons.notifications_off_rounded, c.muted ? 'Unmute' : 'Mute', () => setState(() => c.muted = !c.muted)),
        _sheetAction(Icons.mark_email_read_rounded, c.unreadCount > 0 ? 'Mark as read' : 'Mark as unread', () {
          setState(() => c.unreadCount = c.unreadCount > 0 ? 0 : 1);
        }),
        _sheetAction(Icons.archive_rounded, 'Archive', () => setState(() => c.archived = true)),
        _sheetAction(Icons.block_rounded, 'Block number', () {
          setState(() {
            c.blocked = true;
            data.blockedNumbers.add(c.phoneNumber);
          });
        }),
        _sheetAction(Icons.group_add_rounded, 'Add to group', () => _addToGroupFlow(c)),
        _sheetAction(Icons.delete_outline_rounded, 'Delete conversation', () {
          setState(() => data.conversations.removeWhere((x) => x.id == c.id));
        }, color: kFailRed),
      ]),
    );
  }

  void _addToGroupFlow(ConversationModel c) {
    Navigator.pop(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(
        title: 'Add to group',
        children: data.groups
            .map((g) => _sheetAction(Icons.groups_rounded, g.name, () {
                  g.members.add(GroupMemberModel(id: 'gm${DateTime.now().millisecondsSinceEpoch}', name: c.contactName, phone: c.phoneNumber, saved: c.isSaved));
                  showGlassSnack(context, 'Added to ${g.name}');
                }))
            .toList(),
      ),
    );
  }

  void _openMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(children: [
        _sheetAction(Icons.mark_chat_read_rounded, 'Mark all as read', () {
          setState(() {
            for (final c in data.conversations) {
              c.unreadCount = 0;
            }
          });
        }),
        _sheetAction(Icons.schedule_send_rounded, 'Scheduled SMS', () {
          Navigator.pop(context);
          Navigator.push(context, MaterialPageRoute(builder: (_) => const ScheduledSmsScreen()));
        }),
        _sheetAction(Icons.block_rounded, 'Blocked numbers', () {
          Navigator.pop(context);
          Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockedNumbersScreen()));
        }),
      ]),
    );
  }
}

class _ConvoTile extends StatelessWidget {
  final ConversationModel convo;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _ConvoTile({required this.convo, required this.onTap, required this.onLongPress});

  @override
  Widget build(BuildContext context) {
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
              avatarFor(convo.contactName, convo.avatarColor, saved: convo.isSaved),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (convo.pinned) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.push_pin_rounded, size: 13, color: kAccentDarkBlue)),
                        Expanded(
                          child: Text(
                            convo.isSaved ? convo.contactName : convo.phoneNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w600, fontSize: 15, color: kAccentDarkBlue),
                          ),
                        ),
                        if (convo.muted) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.notifications_off_rounded, size: 13, color: Colors.black38)),
                        Text(
                          last != null ? formatRelativeDay(last.timestamp) : '',
                          style: TextStyle(fontSize: 11.5, color: unread ? kAccentDarkBlue : Colors.black45, fontWeight: unread ? FontWeight.w700 : FontWeight.w400),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (last != null && last.direction == MessageDirection.outgoing) Padding(padding: const EdgeInsets.only(right: 4), child: statusIcon(last.status, size: 14)),
                        Expanded(
                          child: Text(
                            convo.draft.isNotEmpty ? 'Draft: ${convo.draft}' : (last?.body ?? 'No messages yet'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: convo.draft.isNotEmpty ? kFailRed : (unread ? Colors.black87 : Colors.black54),
                              fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: kAccentDarkBlue, borderRadius: BorderRadius.circular(20)),
                            child: Text('${convo.unreadCount}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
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
}

class _GlassSheet extends StatelessWidget {
  final List<Widget> children;
  final String? title;
  const _GlassSheet({required this.children, this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: GlassCard(
        radius: 24,
        opacity: 0.85,
        blur: 24,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            if (title != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(title!, style: const TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue, fontSize: 15))),
            ...children,
          ],
        ),
      ),
    );
  }
}

Widget _sheetAction(IconData icon, String label, VoidCallback onTap, {Color color = kAccentDarkBlue}) {
  return Builder(builder: (context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      onTap: () {
        onTap();
        Navigator.of(context).maybePop();
      },
    );
  });
}

// =============================================================================
// CONVERSATION SCREEN
// =============================================================================

class ConversationScreen extends StatefulWidget {
  final String conversationId;
  const ConversationScreen({super.key, required this.conversationId});
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final data = AppData.instance;
  late ConversationModel convo;
  final _ctrl = TextEditingController();
  late SimProfile selectedSim;
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    convo = data.conversations.firstWhere((c) => c.id == widget.conversationId);
    _ctrl.text = convo.draft;
    selectedSim = SmsPlatformBridge.availableSims[data.defaultSimId == 2 ? 1 : 0];
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  @override
  void dispose() {
    if (data.autoSaveDrafts) convo.draft = _ctrl.text;
    _ctrl.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    final msg = SmsMessageModel(
      id: 'm${DateTime.now().millisecondsSinceEpoch}',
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

    setState(() => msg.status = MessageStatus.sending);
    final result = await SmsPlatformBridge.sendSms(to: convo.phoneNumber, body: text, simId: selectedSim.id);
    if (!mounted) return;
    setState(() => msg.status = result);

    if (data.deliveryReports && result == MessageStatus.sent) {
      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted) return;
        setState(() => msg.status = MessageStatus.delivered);
      });
    }
  }

  void _retry(SmsMessageModel msg) async {
    setState(() => msg.status = MessageStatus.sending);
    final result = await SmsPlatformBridge.sendSms(to: convo.phoneNumber, body: msg.body, simId: selectedSim.id);
    if (!mounted) return;
    setState(() => msg.status = result);
  }

  int get _charCount => _ctrl.text.length;
  int get _segCount => smsSegmentCount(_ctrl.text);

  @override
  Widget build(BuildContext context) {
    final wa = convo.hasWhatsApp;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            avatarFor(convo.contactName, convo.avatarColor, radius: 18, saved: convo.isSaved),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(convo.isSaved ? convo.contactName : convo.phoneNumber, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: kAccentDarkBlue), overflow: TextOverflow.ellipsis),
                  Text(convo.phoneNumber, style: const TextStyle(fontSize: 11, color: Colors.black45)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.call_rounded, color: kAccentDarkBlue), onPressed: () => showGlassSnack(context, 'Calling ${convo.phoneNumber}…', icon: Icons.call_rounded)),
          if (wa == true) IconButton(icon: const Icon(Icons.chat_rounded, color: kSuccessGreen), tooltip: 'Open WhatsApp', onPressed: () => showGlassSnack(context, 'Opening WhatsApp chat…', icon: Icons.chat_rounded)),
          IconButton(icon: const Icon(Icons.more_vert_rounded, color: kAccentDarkBlue), onPressed: _showInfo),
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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: (wa ? kSuccessGreen : Colors.black26).withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                  child: Text(wa ? 'WhatsApp available' : 'WhatsApp unavailable', style: TextStyle(fontSize: 11, color: wa ? kSuccessGreen : Colors.black54, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              itemCount: convo.messages.length,
              itemBuilder: (context, i) => _Bubble(msg: convo.messages[i], onRetry: () => _retry(convo.messages[i])),
            ),
          ),
          _Composer(),
        ],
      ),
    );
  }

  void _showInfo() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(title: 'Conversation', children: [
        _sheetAction(Icons.push_pin_rounded, convo.pinned ? 'Unpin conversation' : 'Pin conversation', () => setState(() => convo.pinned = !convo.pinned)),
        _sheetAction(Icons.notifications_off_rounded, convo.muted ? 'Unmute' : 'Mute notifications', () => setState(() => convo.muted = !convo.muted)),
        _sheetAction(Icons.archive_rounded, 'Archive conversation', () {
          convo.archived = true;
          Navigator.pop(context);
        }),
        _sheetAction(Icons.group_add_rounded, 'Add number to group', () {
          Navigator.pop(context);
          showModalBottomSheet(
            context: context,
            backgroundColor: Colors.transparent,
            builder: (_) => _GlassSheet(
              title: 'Choose a group',
              children: data.groups
                  .map((g) => _sheetAction(Icons.groups_rounded, g.name, () {
                        g.members.add(GroupMemberModel(id: 'gm${DateTime.now().millisecondsSinceEpoch}', name: convo.contactName, phone: convo.phoneNumber, saved: convo.isSaved));
                        showGlassSnack(context, 'Added to ${g.name}');
                      }))
                  .toList(),
            ),
          );
        }),
        _sheetAction(Icons.block_rounded, 'Block number', () {
          convo.blocked = true;
          data.blockedNumbers.add(convo.phoneNumber);
          Navigator.pop(context);
          Navigator.pop(context);
        }, color: kFailRed),
        _sheetAction(Icons.delete_outline_rounded, 'Delete conversation', () {
          data.conversations.removeWhere((c) => c.id == convo.id);
          Navigator.pop(context);
          Navigator.pop(context);
        }, color: kFailRed),
      ]),
    );
  }

  Widget _Composer() {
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
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: kAccentDarkBlue.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.sim_card_rounded, size: 14, color: kAccentDarkBlue),
                      const SizedBox(width: 4),
                      Text(selectedSim.label, style: const TextStyle(fontSize: 11.5, color: kAccentDarkBlue, fontWeight: FontWeight.w700)),
                      const Icon(Icons.arrow_drop_down_rounded, size: 16, color: kAccentDarkBlue),
                    ]),
                  ),
                ),
                const Spacer(),
                Text('$_charCount chars · SMS: $_segCount', style: const TextStyle(fontSize: 10.5, color: Colors.black45)),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(icon: const Icon(Icons.attach_file_rounded, color: kAccentDarkBlue), onPressed: () => showGlassSnack(context, 'Attachments not supported over SMS', icon: Icons.info_outline_rounded)),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    minLines: 1,
                    maxLines: 5,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(hintText: 'Type a message…', border: InputBorder.none, isCollapsed: true),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: _send,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(color: kAccentDarkBlue, shape: BoxShape.circle),
                    child: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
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
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(
        title: 'Send using',
        children: SmsPlatformBridge.availableSims
            .map((s) => _sheetAction(Icons.sim_card_rounded, '${s.label} — ${s.carrierName}', () => setState(() => selectedSim = s)))
            .toList(),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final SmsMessageModel msg;
  final VoidCallback onRetry;
  const _Bubble({required this.msg, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final out = msg.direction == MessageDirection.outgoing;
    return Align(
      alignment: out ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _showMessageActions(context),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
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
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: out ? kAccentDarkBlue.withOpacity(0.88) : Colors.white.withOpacity(0.75),
                  border: Border.all(color: Colors.white.withOpacity(0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(msg.body, style: TextStyle(color: out ? Colors.white : Colors.black87, fontSize: 14.5, height: 1.3)),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (msg.status == MessageStatus.failed && out)
                          GestureDetector(
                            onTap: onRetry,
                            child: const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Text('Retry', style: TextStyle(color: kFailRed, fontSize: 11, fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
                            ),
                          ),
                        Text(formatClock(msg.timestamp), style: TextStyle(fontSize: 10.5, color: out ? Colors.white70 : Colors.black45)),
                        if (out) ...[const SizedBox(width: 4), statusIcon(msg.status, size: 13)],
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
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(children: [
        _sheetAction(Icons.copy_rounded, 'Copy', () => Clipboard.setData(ClipboardData(text: msg.body))),
        _sheetAction(Icons.forward_rounded, 'Forward', () {}),
        _sheetAction(Icons.info_outline_rounded, 'View details', () => _showDetails(context)),
        _sheetAction(Icons.delete_outline_rounded, 'Delete', () {}, color: kFailRed),
      ]),
    );
  }

  void _showDetails(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white.withOpacity(0.92),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Message Details', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow('Status', statusLabel(msg.status)),
            _detailRow('Sent', '${msg.timestamp}'),
            _detailRow('SIM', msg.simLabel),
            _detailRow('Direction', msg.direction == MessageDirection.outgoing ? 'Outgoing' : 'Incoming'),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }

  Widget _detailRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [SizedBox(width: 80, child: Text(k, style: const TextStyle(color: Colors.black45, fontSize: 12))), Expanded(child: Text(v, style: const TextStyle(fontSize: 12.5)))]),
      );
}

// =============================================================================
// PICK CONTACT (for New SMS)
// =============================================================================

class PickContactScreen extends StatefulWidget {
  const PickContactScreen({super.key});
  @override
  State<PickContactScreen> createState() => _PickContactScreenState();
}

class _PickContactScreenState extends State<PickContactScreen> {
  final data = AppData.instance;
  String query = '';
  final _numCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final list = data.contacts.where((c) => c.name.toLowerCase().contains(query.toLowerCase()) || c.phone.contains(query)).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('New Message', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          GlassSearchField(hint: 'Search contacts', onChanged: (v) => setState(() => query = v)),
          const SizedBox(height: 12),
          GlassCard(
            child: Row(children: [
              const Icon(Icons.dialpad_rounded, color: kAccentDarkBlue),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _numCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: 'Enter phone number', border: InputBorder.none, isCollapsed: true),
                ),
              ),
              TextButton(
                onPressed: () {
                  if (_numCtrl.text.trim().isEmpty) return;
                  Navigator.pop(
                    context,
                    ContactModel(id: 'adhoc', name: _numCtrl.text.trim(), phone: _numCtrl.text.trim(), saved: false, avatarColor: kAccentDarkBlueSoft),
                  );
                },
                child: const Text('Start'),
              ),
            ]),
          ),
          const SectionLabel('Contacts', icon: Icons.contacts_rounded),
          ...list.map((c) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  onTap: () => Navigator.pop(context, c),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(children: [
                    avatarFor(c.name, c.avatarColor, radius: 18, saved: c.saved),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, color: kAccentDarkBlue)),
                        Text(c.phone, style: const TextStyle(fontSize: 12, color: Colors.black45)),
                      ]),
                    ),
                    if (c.hasWhatsApp == true) const Icon(Icons.chat_rounded, size: 16, color: kSuccessGreen),
                  ]),
                ),
              )),
        ],
      ),
    );
  }
}

// =============================================================================
// CONTACTS SCREEN
// =============================================================================

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});
  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final data = AppData.instance;
  String query = '';
  bool onlyFavorites = false;

  @override
  Widget build(BuildContext context) {
    var list = data.contacts.where((c) => c.name.toLowerCase().contains(query.toLowerCase()) || c.phone.contains(query)).toList();
    if (onlyFavorites) list = list.where((c) => c.favorite).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Contacts', style: TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue)),
        actions: [
          IconButton(
            icon: Icon(onlyFavorites ? Icons.star_rounded : Icons.star_outline_rounded, color: kAccentDarkBlue),
            onPressed: () => setState(() => onlyFavorites = !onlyFavorites),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: kAccentDarkBlue,
        onPressed: () => _showAddContact(context),
        child: const Icon(Icons.person_add_rounded, color: Colors.white),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        children: [
          GlassSearchField(hint: 'Search contacts or numbers…', onChanged: (v) => setState(() => query = v)),
          const SectionLabel('All Contacts', icon: Icons.contacts_rounded),
          ...list.map((c) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContactDetailScreen(contactId: c.id))),
                  child: Row(
                    children: [
                      avatarFor(c.name, c.avatarColor, saved: c.saved),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Flexible(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, color: kAccentDarkBlue, fontSize: 15), overflow: TextOverflow.ellipsis)),
                              if (c.favorite) const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.star_rounded, size: 14, color: kPendingAmber)),
                            ]),
                            Text(c.phone, style: const TextStyle(fontSize: 12.5, color: Colors.black45)),
                          ],
                        ),
                      ),
                      if (c.hasWhatsApp != null)
                        Icon(Icons.circle, size: 8, color: c.hasWhatsApp! ? kSuccessGreen : Colors.black26),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.sms_rounded, color: kAccentDarkBlue, size: 20),
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _quickConversationFor(c))),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }

  Widget _quickConversationFor(ContactModel c) {
    var convo = data.conversations.firstWhere(
      (x) => normalizePhone(x.phoneNumber) == normalizePhone(c.phone),
      orElse: () {
        final n = ConversationModel(id: 'c${DateTime.now().millisecondsSinceEpoch}', contactName: c.name, phoneNumber: c.phone, avatarColor: c.avatarColor, isSaved: c.saved);
        data.conversations.insert(0, n);
        return n;
      },
    );
    return ConversationScreen(conversationId: convo.id);
  }

  void _showAddContact(BuildContext context) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: _GlassSheet(title: 'New Contact', children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full name')),
          const SizedBox(height: 10),
          TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kAccentDarkBlue, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) return;
                setState(() {
                  data.contacts.add(ContactModel(id: 'ct${DateTime.now().millisecondsSinceEpoch}', name: nameCtrl.text.trim(), phone: phoneCtrl.text.trim(), avatarColor: kAccentDarkBlueSoft));
                });
                Navigator.pop(context);
              },
              child: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Save Contact')),
            ),
          ),
        ]),
      ),
    );
  }
}

class ContactDetailScreen extends StatefulWidget {
  final String contactId;
  const ContactDetailScreen({super.key, required this.contactId});
  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
  final data = AppData.instance;
  late ContactModel contact;

  @override
  void initState() {
    super.initState();
    contact = data.contacts.firstWhere((c) => c.id == widget.contactId);
  }

  @override
  Widget build(BuildContext context) {
    final wa = contact.hasWhatsApp;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Contact', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: Icon(contact.favorite ? Icons.star_rounded : Icons.star_outline_rounded, color: kPendingAmber),
            onPressed: () => setState(() => contact.favorite = !contact.favorite),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        children: [
          Center(
            child: Column(children: [
              avatarFor(contact.name, contact.avatarColor, radius: 44),
              const SizedBox(height: 10),
              Text(contact.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kAccentDarkBlue)),
              Text(contact.phone, style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 4),
              if (wa != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: (wa ? kSuccessGreen : Colors.black26).withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                  child: Text(wa ? 'WhatsApp available' : 'WhatsApp unavailable', style: TextStyle(fontSize: 11, color: wa ? kSuccessGreen : Colors.black54)),
                )
              else
                const Text('WhatsApp status: Unknown', style: TextStyle(fontSize: 11, color: Colors.black38)),
            ]),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _actionButton(Icons.sms_rounded, 'SMS', () {
                final convo = data.conversations.firstWhere(
                  (x) => normalizePhone(x.phoneNumber) == normalizePhone(contact.phone),
                  orElse: () {
                    final n = ConversationModel(id: 'c${DateTime.now().millisecondsSinceEpoch}', contactName: contact.name, phoneNumber: contact.phone, avatarColor: contact.avatarColor, isSaved: contact.saved);
                    data.conversations.insert(0, n);
                    return n;
                  },
                );
                Navigator.push(context, MaterialPageRoute(builder: (_) => ConversationScreen(conversationId: convo.id)));
              }),
              _actionButton(Icons.call_rounded, 'Call', () => showGlassSnack(context, 'Calling ${contact.phone}…', icon: Icons.call_rounded)),
              if (wa == true) _actionButton(Icons.chat_rounded, 'WhatsApp', () => showGlassSnack(context, 'Opening WhatsApp…', icon: Icons.chat_rounded)),
              _actionButton(Icons.group_add_rounded, 'To Group', () => _pickGroup(context)),
            ],
          ),
          const SectionLabel('Details', icon: Icons.info_outline_rounded),
          GlassCard(
            child: Column(children: [
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.phone_rounded, color: kAccentDarkBlue), title: Text(contact.phone), subtitle: const Text('Mobile')),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.badge_rounded, color: kAccentDarkBlue),
                title: Text(contact.saved ? 'Saved contact' : 'Unsaved number'),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: kFailRed, side: const BorderSide(color: kFailRed)),
            onPressed: () {
              setState(() => data.contacts.removeWhere((c) => c.id == contact.id));
              Navigator.pop(context);
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete Contact'),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        CircleAvatar(radius: 24, backgroundColor: kAccentDarkBlue.withOpacity(0.12), child: Icon(icon, color: kAccentDarkBlue)),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 11.5, color: kAccentDarkBlue, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  void _pickGroup(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(
        title: 'Add to group',
        children: data.groups
            .map((g) => _sheetAction(Icons.groups_rounded, g.name, () {
                  g.members.add(GroupMemberModel(id: 'gm${DateTime.now().millisecondsSinceEpoch}', name: contact.name, phone: contact.phone, saved: contact.saved));
                  showGlassSnack(context, 'Added to ${g.name}');
                }))
            .toList(),
      ),
    );
  }
}

// =============================================================================
// GROUPS SCREEN
// =============================================================================

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});
  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final data = AppData.instance;
  String query = '';

  @override
  Widget build(BuildContext context) {
    final list = data.groups.where((g) => g.name.toLowerCase().contains(query.toLowerCase())).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Groups', style: TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kAccentDarkBlue,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text('New Group', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        onPressed: () => _createGroup(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        children: [
          GlassSearchField(hint: 'Search groups…', onChanged: (v) => setState(() => query = v)),
          const SectionLabel('Your Groups', icon: Icons.groups_rounded),
          ...list.map((g) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => GroupDetailScreen(groupId: g.id)));
                    setState(() {});
                  },
                  child: Row(children: [
                    CircleAvatar(radius: 24, backgroundColor: kAccentDarkBlue.withOpacity(0.14), child: const Icon(Icons.groups_rounded, color: kAccentDarkBlue)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: kAccentDarkBlue)),
                          const SizedBox(height: 2),
                          Text(g.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                          const SizedBox(height: 4),
                          Text('${g.members.length} members', style: const TextStyle(fontSize: 11.5, color: kAccentDarkBlueSoft, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.black38),
                  ]),
                ),
              )),
        ],
      ),
    );
  }

  void _createGroup(BuildContext context) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: _GlassSheet(title: 'Create Group', children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Group name')),
          const SizedBox(height: 10),
          TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description (optional)')),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kAccentDarkBlue, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                final now = DateTime.now();
                setState(() {
                  data.groups.add(GroupModel(id: 'g${now.millisecondsSinceEpoch}', name: nameCtrl.text.trim(), description: descCtrl.text.trim(), createdAt: now, updatedAt: now));
                });
                Navigator.pop(context);
              },
              child: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Create Group')),
            ),
          ),
        ]),
      ),
    );
  }
}

class GroupDetailScreen extends StatefulWidget {
  final String groupId;
  const GroupDetailScreen({super.key, required this.groupId});
  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  final data = AppData.instance;
  late GroupModel group;
  String query = '';

  @override
  void initState() {
    super.initState();
    group = data.groups.firstWhere((g) => g.id == widget.groupId);
  }

  @override
  Widget build(BuildContext context) {
    final members = group.members.where((m) => m.name.toLowerCase().contains(query.toLowerCase()) || m.phone.contains(query)).toList();
    final savedCount = group.members.where((m) => m.saved).length;
    final unsavedCount = group.members.length - savedCount;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(group.name, style: const TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.campaign_rounded, color: kAccentDarkBlue),
            tooltip: 'Send bulk SMS to group',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BulkSmsScreen(preselectedGroupId: group.id))),
          ),
          IconButton(icon: const Icon(Icons.more_vert_rounded, color: kAccentDarkBlue), onPressed: _showGroupMenu),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: kAccentDarkBlue,
        onPressed: _addMember,
        child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        children: [
          GlassCard(
            child: Row(
              children: [
                Expanded(child: _statBlock('${group.members.length}', 'Total')),
                Expanded(child: _statBlock('$savedCount', 'Saved')),
                Expanded(child: _statBlock('$unsavedCount', 'Unsaved')),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassSearchField(hint: 'Search members…', onChanged: (v) => setState(() => query = v)),
          const SectionLabel('Members', icon: Icons.people_alt_rounded),
          ...members.map((m) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(children: [
                    avatarFor(m.name, kAccentDarkBlueSoft, radius: 18, saved: m.saved),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, color: kAccentDarkBlue)),
                        Text(m.phone, style: const TextStyle(fontSize: 12, color: Colors.black45)),
                      ]),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: (m.saved ? kAccentDarkBlue : kPendingAmber).withOpacity(0.12), borderRadius: BorderRadius.circular(14)),
                      child: Text(m.saved ? 'Saved' : 'Unsaved', style: TextStyle(fontSize: 10.5, color: m.saved ? kAccentDarkBlue : kPendingAmber, fontWeight: FontWeight.w700)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline_rounded, color: kFailRed, size: 20),
                      onPressed: () => setState(() => group.members.removeWhere((x) => x.id == m.id)),
                    ),
                  ]),
                ),
              )),
        ],
      ),
    );
  }

  Widget _statBlock(String value, String label) => Column(children: [
        Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kAccentDarkBlue)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
      ]);

  void _addMember() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: _GlassSheet(title: 'Add Member', children: [
          Text('Pick from contacts', style: const TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w700, fontSize: 12.5)),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: data.contacts
                  .map((c) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: CircleAvatar(radius: 10, backgroundColor: c.avatarColor, child: Text(initialsOf(c.name), style: const TextStyle(fontSize: 8, color: Colors.white))),
                          label: Text(c.name, style: const TextStyle(fontSize: 11.5)),
                          onPressed: () {
                            final exists = group.members.any((m) => normalizePhone(m.phone) == normalizePhone(c.phone));
                            if (exists) {
                              showGlassSnack(context, 'Already a member', icon: Icons.info_outline_rounded);
                              return;
                            }
                            setState(() => group.members.add(GroupMemberModel(id: 'gm${DateTime.now().millisecondsSinceEpoch}', name: c.name, phone: c.phone, saved: c.saved)));
                            Navigator.pop(context);
                          },
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 14),
          const Text('Or add an unsaved number', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w700, fontSize: 12.5)),
          const SizedBox(height: 6),
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name (optional)')),
          const SizedBox(height: 8),
          TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kAccentDarkBlue, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                final phone = phoneCtrl.text.trim();
                if (phone.isEmpty) return;
                final exists = group.members.any((m) => normalizePhone(m.phone) == normalizePhone(phone));
                if (exists) {
                  showGlassSnack(context, 'Duplicate number skipped', icon: Icons.warning_amber_rounded);
                  Navigator.pop(context);
                  return;
                }
                setState(() => group.members.add(GroupMemberModel(id: 'gm${DateTime.now().millisecondsSinceEpoch}', name: nameCtrl.text.trim().isEmpty ? phone : nameCtrl.text.trim(), phone: phone, saved: false)));
                Navigator.pop(context);
              },
              child: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Add to Group')),
            ),
          ),
        ]),
      ),
    );
  }

  void _showGroupMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(children: [
        _sheetAction(Icons.drive_file_rename_outline_rounded, 'Rename group', () => _renameGroup()),
        _sheetAction(Icons.file_download_outlined, 'Export members (CSV)', () => showGlassSnack(context, 'Exported ${group.members.length} members to CSV', icon: Icons.file_download_done_rounded)),
        _sheetAction(Icons.delete_outline_rounded, 'Delete group', () {
          data.groups.removeWhere((g) => g.id == group.id);
          Navigator.pop(context);
        }, color: kFailRed),
      ]),
    );
  }

  void _renameGroup() {
    final ctrl = TextEditingController(text: group.name);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white.withOpacity(0.95),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Rename Group', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800)),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              setState(() => group.name = ctrl.text.trim());
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// BULK SMS
// =============================================================================

class BulkSmsScreen extends StatefulWidget {
  final String? preselectedGroupId;
  const BulkSmsScreen({super.key, this.preselectedGroupId});
  @override
  State<BulkSmsScreen> createState() => _BulkSmsScreenState();
}

class _BulkSmsScreenState extends State<BulkSmsScreen> {
  final data = AppData.instance;
  final Set<String> selectedGroupIds = {};
  final List<String> manualNumbers = [];
  final _msgCtrl = TextEditingController();
  final _manualCtrl = TextEditingController();
  SimProfile? sim;

  @override
  void initState() {
    super.initState();
    if (widget.preselectedGroupId != null) selectedGroupIds.add(widget.preselectedGroupId!);
    sim = SmsPlatformBridge.availableSims.first;
  }

  _RecipientSummary get _summary {
    final Map<String, String> byNumber = {}; // normalized -> display name
    for (final gid in selectedGroupIds) {
      final g = data.groups.firstWhere((x) => x.id == gid);
      for (final m in g.members) {
        byNumber[normalizePhone(m.phone)] = m.name;
      }
    }
    int duplicatesFromManual = 0;
    int invalid = 0;
    for (final raw in manualNumbers) {
      final n = normalizePhone(raw);
      if (n.length < 9) {
        invalid++;
        continue;
      }
      if (byNumber.containsKey(n)) {
        duplicatesFromManual++;
      } else {
        byNumber[n] = raw;
      }
    }
    final savedCount = byNumber.keys.where((n) => data.contacts.any((c) => normalizePhone(c.phone) == n)).length;
    return _RecipientSummary(
      total: byNumber.length,
      saved: savedCount,
      unsaved: byNumber.length - savedCount,
      duplicatesRemoved: duplicatesFromManual,
      invalid: invalid,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final segs = smsSegmentCount(_msgCtrl.text);
    final estimatedUnits = summary.total * (segs == 0 ? 1 : segs);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Bulk SMS', style: TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue)),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded, color: kAccentDarkBlue),
            tooltip: 'Campaign history',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CampaignHistoryScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
        children: [
          GlassCard(
            child: Row(
              children: [
                const Icon(Icons.groups_2_rounded, color: kAccentDarkBlue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Recipients: ${summary.total}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: kAccentDarkBlue)),
                ),
              ],
            ),
          ),
          const SectionLabel('Select Groups', icon: Icons.groups_rounded),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: data.groups.map((g) {
              final sel = selectedGroupIds.contains(g.id);
              return FilterChip(
                selected: sel,
                label: Text('${g.name} (${g.members.length})'),
                selectedColor: kAccentDarkBlue,
                labelStyle: TextStyle(color: sel ? Colors.white : kAccentDarkBlue, fontWeight: FontWeight.w600, fontSize: 12.5),
                backgroundColor: Colors.white.withOpacity(0.6),
                checkmarkColor: Colors.white,
                onSelected: (v) => setState(() => v ? selectedGroupIds.add(g.id) : selectedGroupIds.remove(g.id)),
              );
            }).toList(),
          ),
          const SectionLabel('Additional Numbers', icon: Icons.dialpad_rounded),
          GlassCard(
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _manualCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: '+255 7XX XXX XXX', border: InputBorder.none, isCollapsed: true),
                  onSubmitted: _addManual,
                ),
              ),
              IconButton(icon: const Icon(Icons.add_circle_rounded, color: kAccentDarkBlue), onPressed: () => _addManual(_manualCtrl.text)),
            ]),
          ),
          if (manualNumbers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: manualNumbers
                    .map((n) => Chip(
                          label: Text(n, style: const TextStyle(fontSize: 12)),
                          onDeleted: () => setState(() => manualNumbers.remove(n)),
                          backgroundColor: Colors.white.withOpacity(0.7),
                        ))
                    .toList(),
              ),
            ),
          const SectionLabel('Message', icon: Icons.message_rounded),
          GlassCard(
            child: TextField(
              controller: _msgCtrl,
              maxLines: 5,
              minLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Type your bulk message…', border: InputBorder.none),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Characters: ${_msgCtrl.text.length}   SMS: $segs', style: const TextStyle(fontSize: 12, color: Colors.black54)),
              Text('Est. units: $estimatedUnits', style: const TextStyle(fontSize: 12, color: kAccentDarkBlue, fontWeight: FontWeight.w700)),
            ],
          ),
          const SectionLabel('SIM', icon: Icons.sim_card_rounded),
          Row(
            children: SmsPlatformBridge.availableSims.map((s) {
              final sel = sim?.id == s.id;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: sel,
                  label: Text('${s.label} — ${s.carrierName}'),
                  selectedColor: kAccentDarkBlue,
                  labelStyle: TextStyle(color: sel ? Colors.white : kAccentDarkBlue, fontWeight: FontWeight.w600, fontSize: 12),
                  backgroundColor: Colors.white.withOpacity(0.6),
                  onSelected: (_) => setState(() => sim = s),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: kAccentDarkBlue, side: const BorderSide(color: kAccentDarkBlue), padding: const EdgeInsets.symmetric(vertical: 13)),
            onPressed: summary.total == 0 ? null : () => _reviewRecipients(summary),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Review Recipients'),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: kAccentDarkBlue, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: (summary.total == 0 || _msgCtrl.text.trim().isEmpty) ? null : () => _attemptSend(summary),
              icon: const Icon(Icons.send_rounded),
              label: Text('Send Bulk SMS  (${summary.total})', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  void _addManual(String value) {
    final v = value.trim();
    if (v.isEmpty) return;
    setState(() {
      manualNumbers.add(v);
      _manualCtrl.clear();
    });
  }

  void _reviewRecipients(_RecipientSummary summary) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: GlassCard(
            radius: 24,
            opacity: 0.9,
            child: ListView(
              controller: scrollCtrl,
              children: [
                const Text('Recipient Summary', style: TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue, fontSize: 16)),
                const SizedBox(height: 12),
                _summaryRow('Recipients', '${summary.total}'),
                _summaryRow('Saved Contacts', '${summary.saved}'),
                _summaryRow('Unsaved Numbers', '${summary.unsaved}'),
                _summaryRow('Duplicates Removed', '${summary.duplicatesRemoved}'),
                _summaryRow('Invalid Numbers', '${summary.invalid}'),
                const SizedBox(height: 12),
                const Divider(),
                ...selectedGroupIds.map((gid) {
                  final g = data.groups.firstWhere((x) => x.id == gid);
                  return ExpansionTile(
                    title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700, color: kAccentDarkBlue)),
                    children: g.members.map((m) => ListTile(dense: true, title: Text(m.name), subtitle: Text(m.phone))).toList(),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(k, style: const TextStyle(color: Colors.black54)), Text(v, style: const TextStyle(fontWeight: FontWeight.w700, color: kAccentDarkBlue))]),
      );

  void _attemptSend(_RecipientSummary summary) {
    if (data.confirmBeforeBulk) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.95),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Confirm Bulk Send', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800)),
          content: Text(
            'You are about to send this SMS to ${summary.total} recipients.\n\nEstimated SMS segments: ${summary.total * smsSegmentCount(_msgCtrl.text)}',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kAccentDarkBlue, foregroundColor: Colors.white),
              onPressed: () {
                Navigator.pop(context);
                _startCampaign(summary);
              },
              child: const Text('Confirm Send'),
            ),
          ],
        ),
      );
    } else {
      _startCampaign(summary);
    }
  }

  void _startCampaign(_RecipientSummary summary) {
    final campaign = CampaignModel(
      id: 'cm${DateTime.now().millisecondsSinceEpoch}',
      name: _msgCtrl.text.length > 24 ? '${_msgCtrl.text.substring(0, 24)}…' : (_msgCtrl.text.isEmpty ? 'Bulk Campaign' : _msgCtrl.text),
      message: _msgCtrl.text,
      date: DateTime.now(),
      recipients: summary.total,
      status: CampaignStatus.queued,
      pending: summary.total,
    );
    data.campaigns.insert(0, campaign);
    Navigator.push(context, MaterialPageRoute(builder: (_) => BulkProgressScreen(campaignId: campaign.id))).then((_) => setState(() {}));
  }
}

class _RecipientSummary {
  final int total, saved, unsaved, duplicatesRemoved, invalid;
  _RecipientSummary({required this.total, required this.saved, required this.unsaved, required this.duplicatesRemoved, required this.invalid});
}

class BulkProgressScreen extends StatefulWidget {
  final String campaignId;
  const BulkProgressScreen({super.key, required this.campaignId});
  @override
  State<BulkProgressScreen> createState() => _BulkProgressScreenState();
}

class _BulkProgressScreenState extends State<BulkProgressScreen> {
  final data = AppData.instance;
  late CampaignModel campaign;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    campaign = data.campaigns.firstWhere((c) => c.id == widget.campaignId);
    campaign.status = CampaignStatus.sending;
    _timer = Timer.periodic(const Duration(milliseconds: 180), (t) {
      if (!mounted) return;
      setState(() {
        if (campaign.sent < campaign.recipients) {
          campaign.sent++;
          campaign.pending = campaign.recipients - campaign.sent;
          final fail = campaign.sent % 17 == 0;
          if (fail) {
            campaign.failed++;
          } else {
            campaign.delivered++;
          }
        } else {
          t.cancel();
          campaign.status = campaign.failed == 0 ? CampaignStatus.completed : CampaignStatus.partiallyCompleted;
          if (data.notifyBulkComplete) showGlassSnack(context, 'Bulk SMS ${campaign.status == CampaignStatus.completed ? "completed" : "completed with errors"}', icon: Icons.done_all_rounded);
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = campaign.recipients == 0 ? 0.0 : campaign.sent / campaign.recipients;
    final done = campaign.sent >= campaign.recipients;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Sending Bulk SMS', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: GlassCard(
          radius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(campaign.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: kAccentDarkBlue)),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(value: progress, minHeight: 14, backgroundColor: Colors.black12, color: kAccentDarkBlue),
              ),
              const SizedBox(height: 10),
              Text('${campaign.sent} / ${campaign.recipients}   (${(progress * 100).toStringAsFixed(0)}%)', style: const TextStyle(fontWeight: FontWeight.w700, color: kAccentDarkBlue)),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(child: _stat('Sent', campaign.sent, kAccentDarkBlue)),
                  Expanded(child: _stat('Delivered', campaign.delivered, kSuccessGreen)),
                  Expanded(child: _stat('Failed', campaign.failed, kFailRed)),
                  Expanded(child: _stat('Pending', campaign.pending, kPendingAmber)),
                ],
              ),
              const SizedBox(height: 24),
              if (done)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: kAccentDarkBlue, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                )
              else
                const Center(child: Text('Sending in background — do not close the app', style: TextStyle(color: Colors.black45, fontSize: 12))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, int value, Color color) => Column(children: [
        Text('$value', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
      ]);
}

class CampaignHistoryScreen extends StatefulWidget {
  const CampaignHistoryScreen({super.key});
  @override
  State<CampaignHistoryScreen> createState() => _CampaignHistoryScreenState();
}

class _CampaignHistoryScreenState extends State<CampaignHistoryScreen> {
  final data = AppData.instance;

  Color _statusColor(CampaignStatus s) {
    switch (s) {
      case CampaignStatus.completed:
        return kSuccessGreen;
      case CampaignStatus.partiallyCompleted:
        return kPendingAmber;
      case CampaignStatus.failed:
      case CampaignStatus.cancelled:
        return kFailRed;
      default:
        return kAccentDarkBlue;
    }
  }

  String _statusText(CampaignStatus s) => s.toString().split('.').last.replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m[1]}').trim();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Campaign History', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
        children: data.campaigns.map((c) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CampaignDetailScreen(campaignId: c.id))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue, fontSize: 15))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: _statusColor(c.status).withOpacity(0.14), borderRadius: BorderRadius.circular(20)),
                      child: Text(_statusText(c.status), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _statusColor(c.status))),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text(c.message, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
                  const SizedBox(height: 8),
                  Row(children: [
                    _miniStat('Recipients', c.recipients),
                    _miniStat('Sent', c.sent),
                    _miniStat('Delivered', c.delivered),
                    _miniStat('Failed', c.failed),
                  ]),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _miniStat(String label, int value) => Expanded(
        child: Column(children: [
          Text('$value', style: const TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue, fontSize: 13)),
          Text(label, style: const TextStyle(fontSize: 9.5, color: Colors.black45)),
        ]),
      );
}

class CampaignDetailScreen extends StatelessWidget {
  final String campaignId;
  const CampaignDetailScreen({super.key, required this.campaignId});

  @override
  Widget build(BuildContext context) {
    final c = AppData.instance.campaigns.firstWhere((x) => x.id == campaignId);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Campaign Details', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: kAccentDarkBlue)),
              const SizedBox(height: 6),
              Text(c.message, style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 10),
              Text('${c.date}', style: const TextStyle(fontSize: 11.5, color: Colors.black38)),
            ]),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.4,
            children: [
              _card('Recipients', c.recipients, kAccentDarkBlue),
              _card('Sent', c.sent, kAccentDarkBlueSoft),
              _card('Delivered', c.delivered, kSuccessGreen),
              _card('Failed', c.failed, kFailRed),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card(String label, int value, Color color) => GlassCard(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$value', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(fontSize: 11.5, color: Colors.black54)),
        ]),
      );
}

// =============================================================================
// SCHEDULED / ARCHIVED / BLOCKED
// =============================================================================

class ScheduledSmsScreen extends StatefulWidget {
  const ScheduledSmsScreen({super.key});
  @override
  State<ScheduledSmsScreen> createState() => _ScheduledSmsScreenState();
}

class _ScheduledItem {
  String recipient;
  String message;
  DateTime when;
  _ScheduledItem({required this.recipient, required this.message, required this.when});
}

class _ScheduledSmsScreenState extends State<ScheduledSmsScreen> {
  final List<_ScheduledItem> items = [
    _ScheduledItem(recipient: 'John Michael', message: 'Happy Birthday!', when: DateTime.now().add(const Duration(days: 2, hours: 3))),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Scheduled SMS', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800))),
      floatingActionButton: FloatingActionButton(
        backgroundColor: kAccentDarkBlue,
        onPressed: _createSchedule,
        child: const Icon(Icons.add_alarm_rounded, color: Colors.white),
      ),
      body: items.isEmpty
          ? const Center(child: Text('No scheduled messages', style: TextStyle(color: Colors.black45)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
              children: items
                  .map((it) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassCard(
                          child: Row(children: [
                            const Icon(Icons.schedule_send_rounded, color: kAccentDarkBlue),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(it.recipient, style: const TextStyle(fontWeight: FontWeight.w700, color: kAccentDarkBlue)),
                                Text(it.message, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Colors.black54)),
                                Text('${it.when.day}/${it.when.month}/${it.when.year} · ${formatClock(it.when)}', style: const TextStyle(fontSize: 11, color: Colors.black38)),
                              ]),
                            ),
                            IconButton(icon: const Icon(Icons.close_rounded, color: kFailRed), onPressed: () => setState(() => items.remove(it))),
                          ]),
                        ),
                      ))
                  .toList(),
            ),
    );
  }

  void _createSchedule() {
    final recipCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    DateTime when = DateTime.now().add(const Duration(hours: 1));
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: _GlassSheet(title: 'Schedule SMS', children: [
            TextField(controller: recipCtrl, decoration: const InputDecoration(labelText: 'Recipient')),
            const SizedBox(height: 10),
            TextField(controller: msgCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Message')),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_rounded, color: kAccentDarkBlue),
              title: Text('${when.day}/${when.month}/${when.year}  ${formatClock(when)}'),
              trailing: const Icon(Icons.edit_rounded, size: 18),
              onTap: () async {
                final date = await showDatePicker(context: context, initialDate: when, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                if (date == null) return;
                final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(when));
                if (time == null) return;
                setSheet(() => when = DateTime(date.year, date.month, date.day, time.hour, time.minute));
              },
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: kAccentDarkBlue, foregroundColor: Colors.white),
                onPressed: () {
                  if (recipCtrl.text.trim().isEmpty || msgCtrl.text.trim().isEmpty) return;
                  setState(() => items.add(_ScheduledItem(recipient: recipCtrl.text.trim(), message: msgCtrl.text.trim(), when: when)));
                  Navigator.pop(context);
                },
                child: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Schedule')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class ArchivedScreen extends StatefulWidget {
  const ArchivedScreen({super.key});
  @override
  State<ArchivedScreen> createState() => _ArchivedScreenState();
}

class _ArchivedScreenState extends State<ArchivedScreen> {
  final data = AppData.instance;
  @override
  Widget build(BuildContext context) {
    final list = data.conversations.where((c) => c.archived).toList();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Archived', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800))),
      body: list.isEmpty
          ? const Center(child: Text('No archived conversations', style: TextStyle(color: Colors.black45)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
              children: list
                  .map((c) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GlassCard(
                          child: Row(children: [
                            avatarFor(c.contactName, c.avatarColor, saved: c.isSaved),
                            const SizedBox(width: 12),
                            Expanded(child: Text(c.contactName, style: const TextStyle(fontWeight: FontWeight.w700, color: kAccentDarkBlue))),
                            TextButton(onPressed: () => setState(() => c.archived = false), child: const Text('Unarchive')),
                          ]),
                        ),
                      ))
                  .toList(),
            ),
    );
  }
}

class BlockedNumbersScreen extends StatefulWidget {
  const BlockedNumbersScreen({super.key});
  @override
  State<BlockedNumbersScreen> createState() => _BlockedNumbersScreenState();
}

class _BlockedNumbersScreenState extends State<BlockedNumbersScreen> {
  final data = AppData.instance;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Blocked Numbers', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800))),
      floatingActionButton: FloatingActionButton(
        backgroundColor: kAccentDarkBlue,
        onPressed: () {
          final ctrl = TextEditingController();
          showDialog(
            context: context,
            builder: (_) => AlertDialog(
              backgroundColor: Colors.white.withOpacity(0.95),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Block Number', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800)),
              content: TextField(controller: ctrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: '+255 7XX XXX XXX')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                TextButton(
                  onPressed: () {
                    if (ctrl.text.trim().isNotEmpty) setState(() => data.blockedNumbers.add(ctrl.text.trim()));
                    Navigator.pop(context);
                  },
                  child: const Text('Block'),
                ),
              ],
            ),
          );
        },
        child: const Icon(Icons.block_rounded, color: Colors.white),
      ),
      body: data.blockedNumbers.isEmpty
          ? const Center(child: Text('No blocked numbers', style: TextStyle(color: Colors.black45)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
              children: data.blockedNumbers
                  .map((n) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GlassCard(
                          child: Row(children: [
                            const Icon(Icons.block_rounded, color: kFailRed),
                            const SizedBox(width: 12),
                            Expanded(child: Text(n, style: const TextStyle(fontWeight: FontWeight.w600))),
                            TextButton(onPressed: () => setState(() => data.blockedNumbers.remove(n)), child: const Text('Unblock')),
                          ]),
                        ),
                      ))
                  .toList(),
            ),
    );
  }
}

// =============================================================================
// SETTINGS
// =============================================================================

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final data = AppData.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w800, color: kAccentDarkBlue))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        children: [
          _profileHeader(),
          const SectionLabel('General', icon: Icons.tune_rounded),
          GlassCard(
            child: Column(children: [
              _navRow(Icons.sim_card_rounded, 'Default SMS SIM', _simSubtitle(), () => _pickDefaultSim()),
              const Divider(height: 18),
              _switchRow(Icons.verified_rounded, 'Confirm before bulk SMS', data.confirmBeforeBulk, (v) => setState(() => data.confirmBeforeBulk = v)),
              const Divider(height: 18),
              _switchRow(Icons.save_rounded, 'Auto-save drafts', data.autoSaveDrafts, (v) => setState(() => data.autoSaveDrafts = v)),
              const Divider(height: 18),
              _switchRow(Icons.mark_email_read_rounded, 'Mark as read when opened', data.markReadOnOpen, (v) => setState(() => data.markReadOnOpen = v)),
            ]),
          ),
          const SectionLabel('Messages', icon: Icons.sms_rounded),
          GlassCard(
            child: Column(children: [
              _switchRow(Icons.done_all_rounded, 'Delivery reports', data.deliveryReports, (v) => setState(() => data.deliveryReports = v)),
              const Divider(height: 18),
              _switchRow(Icons.replay_rounded, 'Auto-retry failed messages', data.autoRetry, (v) => setState(() => data.autoRetry = v)),
              const Divider(height: 18),
              _navRow(Icons.schedule_send_rounded, 'Scheduled SMS', 'Manage scheduled messages', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ScheduledSmsScreen()))),
              const Divider(height: 18),
              _navRow(Icons.archive_rounded, 'Archived conversations', null, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ArchivedScreen()))),
            ]),
          ),
          const SectionLabel('Notifications', icon: Icons.notifications_active_rounded),
          GlassCard(
            child: Column(children: [
              _switchRow(Icons.mark_chat_unread_rounded, 'Incoming SMS notifications', data.notifyIncoming, (v) => setState(() => data.notifyIncoming = v)),
              const Divider(height: 18),
              _switchRow(Icons.done_all_rounded, 'Delivered notifications', data.notifyDelivered, (v) => setState(() => data.notifyDelivered = v)),
              const Divider(height: 18),
              _switchRow(Icons.error_outline_rounded, 'Failed SMS notifications', data.notifyFailed, (v) => setState(() => data.notifyFailed = v)),
              const Divider(height: 18),
              _switchRow(Icons.campaign_rounded, 'Bulk SMS completion alerts', data.notifyBulkComplete, (v) => setState(() => data.notifyBulkComplete = v)),
              const Divider(height: 18),
              _navRow(Icons.music_note_rounded, 'Notification sounds', 'Incoming · Sent · Delivered · Failed', () => _showSoundPicker()),
            ]),
          ),
          const SectionLabel('Contacts', icon: Icons.contacts_rounded),
          GlassCard(
            child: Column(children: [
              _navRow(Icons.chat_rounded, 'WhatsApp detection', data.whatsAppDetection, () => _cycleWhatsAppSetting()),
              const Divider(height: 18),
              _navRow(Icons.block_rounded, 'Blocked numbers', '${data.blockedNumbers.length} blocked', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockedNumbersScreen()))),
            ]),
          ),
          const SectionLabel('Bulk SMS', icon: Icons.campaign_rounded),
          GlassCard(
            child: Column(children: [
              _navRow(Icons.history_rounded, 'Campaign history', '${data.campaigns.length} campaigns', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CampaignHistoryScreen()))),
            ]),
          ),
          const SectionLabel('Privacy', icon: Icons.lock_rounded),
          GlassCard(
            child: Column(children: [
              _switchRow(Icons.lock_outline_rounded, 'App lock', data.appLock, (v) => setState(() => data.appLock = v)),
              const Divider(height: 18),
              _switchRow(Icons.fingerprint_rounded, 'Biometric authentication', data.biometric, (v) => setState(() => data.biometric = v && data.appLock)),
              const Divider(height: 18),
              _switchRow(Icons.visibility_off_rounded, 'Hide message preview', data.hidePreview, (v) => setState(() => data.hidePreview = v)),
            ]),
          ),
          const SectionLabel('Appearance', icon: Icons.palette_rounded),
          GlassCard(
            child: Column(children: [
              _switchRow(Icons.dark_mode_rounded, 'Dark mode', data.darkMode, (v) {
                setState(() => data.darkMode = v);
                showGlassSnack(context, 'Theme preference saved (visual demo)', icon: Icons.palette_rounded);
              }),
            ]),
          ),
          const SectionLabel('Backup', icon: Icons.backup_rounded),
          GlassCard(
            child: Column(children: [
              _navRow(Icons.cloud_upload_outlined, 'Backup groups & settings', null, () => showGlassSnack(context, 'Backup created locally', icon: Icons.cloud_done_rounded)),
              const Divider(height: 18),
              _navRow(Icons.cloud_download_outlined, 'Restore from backup', null, () => showGlassSnack(context, 'Restore feature — select a backup file', icon: Icons.info_outline_rounded)),
            ]),
          ),
          const SectionLabel('About', icon: Icons.info_outline_rounded),
          GlassCard(
            child: Column(children: [
              _navRow(Icons.apps_rounded, 'JerrySMS version', '1.0.0 (build 1)', null),
              const Divider(height: 18),
              _navRow(Icons.privacy_tip_outlined, 'Privacy policy', null, () {}),
              const Divider(height: 18),
              _navRow(Icons.description_outlined, 'Terms of service', null, () {}),
              const Divider(height: 18),
              _navRow(Icons.perm_device_information_rounded, 'Set as default SMS app', 'Required for full functionality', () => _showDefaultAppFlow()),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _profileHeader() {
    return GlassCard(
      radius: 22,
      opacity: 0.65,
      child: Row(children: [
        Container(
          width: 54,
          height: 54,
          decoration: const BoxDecoration(color: kAccentDarkBlue, shape: BoxShape.circle),
          child: const Icon(Icons.sms_rounded, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('JerrySMS', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: kAccentDarkBlue)),
              Text('Advanced SMS, Contacts & Bulk Messaging', style: TextStyle(fontSize: 11.5, color: Colors.black54)),
            ],
          ),
        ),
      ]),
    );
  }

  String _simSubtitle() {
    switch (data.defaultSimId) {
      case 1:
        return 'SIM 1 — Vodacom';
      case 2:
        return 'SIM 2 — Airtel';
      default:
        return 'Ask every time';
    }
  }

  void _pickDefaultSim() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(title: 'Default SMS SIM', children: [
        _sheetAction(Icons.help_outline_rounded, 'Ask every time', () => setState(() => data.defaultSimId = 0)),
        _sheetAction(Icons.sim_card_rounded, 'SIM 1 — Vodacom', () => setState(() => data.defaultSimId = 1)),
        _sheetAction(Icons.sim_card_rounded, 'SIM 2 — Airtel', () => setState(() => data.defaultSimId = 2)),
      ]),
    );
  }

  void _cycleWhatsAppSetting() {
    setState(() {
      data.whatsAppDetection = data.whatsAppDetection == 'On' ? 'Off' : 'On';
    });
  }

  void _showSoundPicker() {
    final labels = ['Incoming SMS', 'Sent SMS', 'Delivered SMS', 'Failed SMS', 'Bulk completion'];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _GlassSheet(
        title: 'Notification Sounds',
        children: labels.map((l) => _sheetAction(Icons.music_note_rounded, '$l — Default', () => showGlassSnack(context, '$l sound updated'))).toList(),
      ),
    );
  }

  void _showDefaultAppFlow() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Colors.white.withOpacity(0.95),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Set JerrySMS as your default SMS app', style: TextStyle(color: kAccentDarkBlue, fontWeight: FontWeight.w800, fontSize: 15)),
        content: const Text('This allows JerrySMS to manage your SMS messages, send and receive messages, and provide full messaging functionality.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Not Now')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kAccentDarkBlue, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(context);
              showGlassSnack(context, 'Opening Android default-apps settings…', icon: Icons.settings_rounded);
            },
            child: const Text('Set as Default'),
          ),
        ],
      ),
    );
  }

  Widget _switchRow(IconData icon, String label, bool value, ValueChanged<bool> onChanged) {
    return Row(children: [
      Icon(icon, color: kAccentDarkBlue, size: 20),
      const SizedBox(width: 12),
      Expanded(child: Text(label, style: const TextStyle(fontSize: 13.5, color: Colors.black87, fontWeight: FontWeight.w500))),
      Switch(value: value, onChanged: onChanged),
    ]);
  }

  Widget _navRow(IconData icon, String label, String? subtitle, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      child: Row(children: [
        Icon(icon, color: kAccentDarkBlue, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 13.5, color: Colors.black87, fontWeight: FontWeight.w500)),
              if (subtitle != null) Text(subtitle, style: const TextStyle(fontSize: 11.5, color: Colors.black45)),
            ],
          ),
        ),
        if (onTap != null) const Icon(Icons.chevron_right_rounded, color: Colors.black26),
      ]),
    );
  }
}

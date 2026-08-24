import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/group.dart';
import '../../services/app_data.dart';
import '../../services/helpers.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_search_field.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/section_label.dart';
import '../bulk/bulk_sms_screen.dart';

class GroupDetailScreen extends StatefulWidget {
  final String groupId;
  const GroupDetailScreen({super.key, required this.groupId});

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  final AppData data = AppData.instance;
  late GroupModel group;
  String query = '';

  @override
  void initState() {
    super.initState();
    group = data.groups.firstWhere((g) => g.id == widget.groupId);
  }

  Widget _statBlock(String value, String label) => Column(children: [
        Text(value,
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: context.cTxt)),
        Text(label,
            style:
                TextStyle(fontSize: 11, color: context.cSoft)),
      ]);

  void _addMember() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: GlassSheet(title: 'Add Member', children: [
          Text('Pick from contacts',
              style: TextStyle(
                  color: context.cTxt,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5)),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: data.contacts
                  .map((c) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: CircleAvatar(
                              radius: 10,
                              backgroundColor: c.avatarColor,
                              child: Text(initialsOf(c.name),
                                  style: TextStyle(
                                      fontSize: 8, color: Colors.white))),
                          label: Text(c.name,
                              style: TextStyle(fontSize: 11.5)),
                          onPressed: () {
                            final exists = group.members.any((m) =>
                                normalizePhone(m.phone) ==
                                normalizePhone(c.phone));
                            if (exists) {
                              showGlassSnack(context, 'Already a member',
                                  icon: Icons.info_outline_rounded);
                              return;
                            }
                            group.members.add(GroupMemberModel(
                                id:
                                    'gm${DateTime.now().microsecondsSinceEpoch}',
                                name: c.name,
                                phone: c.phone,
                                saved: c.saved));
                            data.upsertGroup(group);
                            Navigator.pop(sheetCtx);
                          },
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 14),
          Text('Or add an unsaved number',
              style: TextStyle(
                  color: context.cTxt,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5)),
          const SizedBox(height: 6),
          TextField(
              controller: nameCtrl,
              decoration:
                  const InputDecoration(labelText: 'Name (optional)')),
          const SizedBox(height: 8),
          TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration:
                  const InputDecoration(labelText: 'Phone number')),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: context.cAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                final phone = phoneCtrl.text.trim();
                if (phone.isEmpty) return;
                final exists = group.members.any((m) =>
                    normalizePhone(m.phone) == normalizePhone(phone));
                if (exists) {
                  showGlassSnack(context, 'Duplicate number skipped',
                      icon: Icons.warning_amber_rounded);
                  Navigator.pop(sheetCtx);
                  return;
                }
                group.members.add(GroupMemberModel(
                    id: 'gm${DateTime.now().microsecondsSinceEpoch}',
                    name: nameCtrl.text.trim().isEmpty
                        ? phone
                        : nameCtrl.text.trim(),
                    phone: phone,
                    saved: false));
                data.upsertGroup(group);
                Navigator.pop(sheetCtx);
              },
              child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Add to Group')),
            ),
          ),
        ]),
      ),
    );
  }

  void _showGroupMenu() {
    showGlassSheet(context, children: [
      GlassSheetAction(
          icon: Icons.drive_file_rename_outline_rounded,
          label: 'Rename group',
          onTap: _renameGroup),
      GlassSheetAction(
          icon: Icons.file_download_outlined,
          label: 'Export members (CSV)',
          onTap: () => showGlassSnack(
              context, 'Exported ${group.members.length} members to CSV',
              icon: Icons.file_download_done_rounded)),
      GlassSheetAction(
        icon: Icons.delete_outline_rounded,
        label: 'Delete group',
        color: kFailRed,
        onTap: () async {
          await data.deleteGroup(group.id);
          if (mounted) Navigator.pop(context);
        },
      ),
    ]);
  }

  void _renameGroup() {
    final ctrl = TextEditingController(text: group.name);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: context.cSurface.o(0.95),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Rename Group',
            style:
                TextStyle(color: context.cTxt, fontWeight: FontWeight.w800)),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text('Cancel')),
          TextButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                group.name = ctrl.text.trim();
                data.upsertGroup(group);
              }
              Navigator.pop(dialogCtx);
            },
            child: Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: data,
      builder: (context, _) {
        final live =
            data.groups.where((g) => g.id == widget.groupId).toList();
        if (live.isEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && Navigator.of(context).canPop()) {
              Navigator.pop(context);
            }
          });
          return const Scaffold(body: SizedBox.shrink());
        }
        group = live.first;
        final members = group.members
            .where((m) =>
                m.name.toLowerCase().contains(query.toLowerCase()) ||
                m.phone.contains(query))
            .toList();
        final savedCount = group.members.where((m) => m.saved).length;
        final unsavedCount = group.members.length - savedCount;

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(group.name,
                style: TextStyle(
                    color: context.cTxt, fontWeight: FontWeight.w800)),
            actions: [
              IconButton(
                icon: Icon(Icons.campaign_rounded,
                    color: context.cTxt),
                tooltip: 'Send bulk SMS to group',
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            BulkSmsScreen(preselectedGroupId: group.id))),
              ),
              IconButton(
                  icon: Icon(Icons.more_vert_rounded,
                      color: context.cTxt),
                  onPressed: _showGroupMenu),
            ],
          ),
          floatingActionButton: GlassFab(
            onPressed: _addMember,
            icon: Icons.person_add_alt_1_rounded,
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
              GlassSearchField(
                  hint: 'Search members…',
                  onChanged: (v) => setState(() => query = v)),
              const SectionLabel('Members', icon: Icons.people_alt_rounded),
              ...members.map((m) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      child: Row(children: [
                        avatarFor(m.name, kAccentDarkBlueSoft,
                            radius: 18, saved: m.saved),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.name,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: context.cTxt)),
                                Text(m.phone,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: context.cFaint)),
                              ]),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: (m.saved ? kAccentDarkBlue : kPendingAmber)
                                  .o(0.12),
                              borderRadius: BorderRadius.circular(14)),
                          child: Text(m.saved ? 'Saved' : 'Unsaved',
                              style: TextStyle(
                                  fontSize: 10.5,
                                  color: m.saved
                                      ? context.cAccent
                                      : kPendingAmber,
                                  fontWeight: FontWeight.w700)),
                        ),
                        IconButton(
                          icon: Icon(Icons.remove_circle_outline_rounded,
                              color: kFailRed, size: 20),
                          onPressed: () {
                            group.members.removeWhere((x) => x.id == m.id);
                            data.upsertGroup(group);
                          },
                        ),
                      ]),
                    ),
                  )),
            ],
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';

import '../../theme/adaptive.dart';

import '../../models/contact.dart';
import '../../models/group.dart';
import '../../services/app_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/contact_picker.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/glass_search_field.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/section_label.dart';
import 'group_detail_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final AppData data = AppData.instance;
  String query = '';

  int _cachedRev = -1;
  String _cachedQuery = '';
  List<GroupModel> _cachedList = const <GroupModel>[];

  @override
  void initState() {
    super.initState();
    // Keep the contact picker (for adding members) in sync with the device.
    data.syncDeviceContacts();
  }

  List<GroupModel> _visibleGroups(int rev) {
    if (rev == _cachedRev && query == _cachedQuery) {
      return _cachedList;
    }
    final list = data.groups
        .where((g) => g.name.toLowerCase().contains(query.toLowerCase()))
        .toList();
    _cachedRev = rev;
    _cachedQuery = query;
    _cachedList = list;
    return list;
  }

  Future<void> _createGroup() async {
    final created = await showCenteredGlassDialog<GroupModel>(
      context,
      builder: (_) => const _CreateGroupDialog(),
    );
    if (created == null || !mounted) return;
    data.upsertGroup(created);
    showGlassSnack(context, 'Group "${created.name}" created');
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => GroupDetailScreen(groupId: created.id)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
          title: Text('Groups',
              style: TextStyle(
                  fontWeight: FontWeight.w800, color: context.cTxt))),
      floatingActionButton: GlassFab(
        onPressed: _createGroup,
        icon: Icons.add_rounded,
        label: 'New Group',
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: data.revision,
        builder: (context, rev, _) {
          final list = _visibleGroups(rev);
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            itemCount: 2 + list.length,
            itemBuilder: (context, index) {
              if (index == 0) {
                return GlassSearchField(
                    hint: 'Search groups…',
                    onChanged: (v) => setState(() => query = v));
              }
              if (index == 1) {
                return const SectionLabel('Your Groups',
                    icon: Icons.groups_rounded);
              }
              final g = list[index - 2];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () async {
                    await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => GroupDetailScreen(groupId: g.id)));
                    if (mounted) setState(() {});
                  },
                  child: Row(children: [
                    CircleAvatar(
                        radius: 24,
                        backgroundColor: kAccentDarkBlue.o(0.14),
                        child: Icon(Icons.groups_rounded, color: context.cTxt)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.name,
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15.5,
                                  color: context.cTxt)),
                          const SizedBox(height: 2),
                          Text(g.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  TextStyle(fontSize: 12, color: context.cSoft)),
                          const SizedBox(height: 4),
                          Text('${g.members.length} members',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: context.cAccent,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: context.cFaint),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Centered "advanced" create-group modal: name, description and an inline
/// searchable member picker in a single focused card.
class _CreateGroupDialog extends StatefulWidget {
  const _CreateGroupDialog();

  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  final AppData data = AppData.instance;
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final Set<String> _selectedIds = <String>{};

  @override
  void initState() {
    super.initState();
    data.syncDeviceContacts();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  List<ContactModel> get _selected =>
      data.contacts.where((c) => _selectedIds.contains(c.id)).toList();

  void _toggle(ContactModel c) {
    setState(() {
      if (!_selectedIds.remove(c.id)) _selectedIds.add(c.id);
    });
  }

  void _create() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showGlassSnack(context, 'Please enter a group name',
          icon: Icons.error_outline_rounded);
      return;
    }
    final now = DateTime.now();
    Navigator.of(context).pop(GroupModel(
      id: 'g${now.microsecondsSinceEpoch}',
      name: name,
      description: _descCtrl.text.trim(),
      createdAt: now,
      updatedAt: now,
      members: _selected
          .map((c) => GroupMemberModel(
                id: 'gm${now.microsecondsSinceEpoch}_${c.id}',
                name: c.name,
                phone: c.phone,
                saved: c.saved,
              ))
          .toList(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DialogHeader(
          icon: Icons.group_add_rounded,
          title: 'Create Group',
          subtitle: selected.isEmpty
              ? 'Name your group and pick members'
              : '${selected.length} member${selected.length == 1 ? '' : 's'} selected',
        ),
        TextField(
          controller: _nameCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Group name',
              prefixIcon: Icon(Icons.badge_outlined)),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _descCtrl,
          minLines: 1,
          maxLines: 2,
          decoration: const InputDecoration(
              labelText: 'Description (optional)',
              prefixIcon: Icon(Icons.notes_rounded)),
        ),
        const SizedBox(height: 12),
        if (selected.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final c in selected) _memberChip(c)],
            ),
          ),
        Row(
          children: [
            Icon(Icons.people_alt_rounded, size: 16, color: context.cSoft),
            const SizedBox(width: 6),
            Text('Members',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: context.cTxt)),
            const SizedBox(width: 6),
            Text('· tap to add',
                style: TextStyle(fontSize: 11, color: context.cFaint)),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ContactSearchPicker(
            contacts: data.contacts,
            selectedIds: _selectedIds,
            hint: 'Search contacts to add…',
            onTapContact: _toggle,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text('Cancel')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: context.cAccent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                onPressed: _create,
                child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text('Create Group')),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _memberChip(ContactModel c) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 4, 4),
      decoration: BoxDecoration(
        color: context.cAccent.o(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.cAccent.o(0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          avatarFor(c.name, c.avatarColor, radius: 10, saved: c.saved),
          const SizedBox(width: 6),
          Text(c.name,
              style: TextStyle(
                  fontSize: 11.5,
                  color: context.cTxt,
                  fontWeight: FontWeight.w600)),
          const SizedBox(width: 2),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _toggle(c),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.close_rounded, size: 14, color: context.cSoft),
            ),
          ),
        ],
      ),
    );
  }
}

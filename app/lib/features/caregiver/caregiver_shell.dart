import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/server_config.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_surfaces.dart';
import '../../core/theme/section_label.dart';
import '../../core/theme/tokens.dart';
import '../auth/password_screen.dart';
import '../auth/session.dart';
import '../care/care_api.dart';
import '../groups/code_dialog.dart';
import '../groups/group_members_view.dart';
import '../groups/groups_api.dart';
import '../groups/groups_screen.dart';
import 'schedule_tab.dart';
import 'today_tab.dart';

const _lastGroupKey = 'last_group_id';

/// Caregivers open straight into their family. With no family yet they create one or enter an invite code.
class CaregiverHome extends ConsumerWidget {
  const CaregiverHome({super.key, required this.me});

  final Me me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (me.groups.isEmpty) return const GroupsScreen();
    final last = ref.read(sharedPreferencesProvider).getInt(_lastGroupKey);
    final id = me.groups.any((g) => g.id == last) ? last! : me.groups.first.id;
    return CaregiverShell(groupId: id);
  }
}

/// Three tabs and nothing else (super-minimal caregiver app): Hôm nay, Thuốc, Gia đình.
class CaregiverShell extends ConsumerStatefulWidget {
  const CaregiverShell({super.key, required this.groupId, this.initialTab = 0});

  final int groupId;
  final int initialTab;

  @override
  ConsumerState<CaregiverShell> createState() => _CaregiverShellState();
}

class _CaregiverShellState extends ConsumerState<CaregiverShell> {
  late int _tab = widget.initialTab.clamp(0, 2);
  int? _elder;

  @override
  void initState() {
    super.initState();
    ref.read(sharedPreferencesProvider).setInt(_lastGroupKey, widget.groupId);
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(groupDetailProvider(widget.groupId));
    final alerts = ref.watch(openAlertsProvider(widget.groupId)).value?.length ?? 0;
    final elders = detail.value?.members.where((m) => m.role == GroupRole.elder).toList() ?? const [];
    final elder = elders.any((e) => e.userId == _elder) ? _elder : (elders.isEmpty ? null : elders.first.userId);

    return Scaffold(
      body: AmbientScaffoldBg(
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: detail.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.cloud_off, size: 40, color: AppColors.muted),
                        const SizedBox(height: AppSpacing.sm),
                        Text(describeNetworkError(e), textAlign: TextAlign.center),
                        const SizedBox(height: AppSpacing.sm),
                        TextButton(onPressed: () => ref.invalidate(groupDetailProvider(widget.groupId)), child: const Text('Thử lại')),
                        TextButton(onPressed: () => context.push('/connection'), child: const Text('Kiểm tra địa chỉ máy chủ')),
                      ],
                    ),
                  ),
                ),
                data: (g) => IndexedStack(
                  index: _tab,
                  children: [
                    TodayTab(
                      group: g,
                      elderUserId: elder,
                      onElderChanged: (id) => setState(() => _elder = id),
                      onOpenProfile: () => setState(() => _tab = 2),
                    ),
                    ScheduleTab(group: g, elderUserId: elder, onElderChanged: (id) => setState(() => _elder = id)),
                    FamilyTab(group: g),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FloatingGlassDock(
                selectedIndex: _tab,
                onSelected: (i) => setState(() => _tab = i),
                items: [
                  DockItem(label: 'Hôm nay', icon: Icons.calendar_today_rounded, badge: alerts),
                  const DockItem(label: 'Thuốc', icon: Icons.medication_outlined),
                  const DockItem(label: 'Gia đình', icon: Icons.people_outline_rounded),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Gia đình": parents and children in one place, then the few settings, then account removal.
/// Reset codes made for this account and resets done with them (last 30 days). Shown even without pushes.
final accountEventsProvider = FutureProvider.autoDispose<List<({String action, String byName, DateTime at})>>((ref) async {
  final r = await ref.read(dioProvider).get<List<dynamic>>('/api/me/account-events');
  return [
    for (final e in (r.data ?? const []).cast<Map<String, dynamic>>())
      (
        action: e['action'] as String,
        byName: e['byName'] as String? ?? '',
        at: DateTime.parse(e['at'] as String).toLocal(),
      ),
  ];
});

class FamilyTab extends ConsumerWidget {
  const FamilyTab({super.key, required this.group});

  final GroupDetail group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    final text = Theme.of(context).textTheme;
    final events = (ref.watch(accountEventsProvider).value ?? const [])
        .where((e) => DateTime.now().difference(e.at) < const Duration(days: 7))
        .toList();

    Future<void> editMyProfile() async {
      if (me == null) return;
      final edited = await _showEditProfileDialog(context, me: me);
      if (edited == null || !context.mounted) return;
      try {
        await ref.read(groupsApiProvider).updateMe(displayName: edited.displayName, phone: edited.phone);
        ref.invalidate(meProvider);
        ref.invalidate(groupDetailProvider(group.id));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã cập nhật tên và số điện thoại')));
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeNetworkError(e))));
        }
      }
    }

    final settingsTiles = <Widget>[
      if (me != null)
        ListTile(
          title: const Text('Sửa tên & SĐT'),
          subtitle: Text(
            (me.phone == null || me.phone!.isEmpty) ? 'Thêm SĐT để bố mẹ gọi nhanh cho bạn' : me.phone!,
            style: text.bodySmall?.copyWith(color: AppColors.muted),
          ),
          trailing: Icon(Icons.chevron_right, color: AppColors.muted),
          onTap: editMyProfile,
        ),
      ListTile(
        title: const Text('Gia đình khác / Thêm gia đình'),
        trailing: Icon(Icons.chevron_right, color: AppColors.muted),
        onTap: () => context.push('/groups'),
      ),
      ListTile(
        title: const Text('Đổi mật khẩu'),
        trailing: Icon(Icons.chevron_right, color: AppColors.muted),
        onTap: () =>
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PasswordScreen(reset: false))),
      ),
      ListTile(
        title: const Text('Địa chỉ máy chủ'),
        trailing: Icon(Icons.chevron_right, color: AppColors.muted),
        onTap: () => context.push('/connection'),
      ),
      ListTile(
        title: const Text('Đăng xuất'),
        onTap: () async {
          if (await confirm(
            context,
            title: 'Đăng xuất?',
            message: 'Bạn sẽ thôi nhận báo cáo trên máy này.',
            action: 'Đăng xuất',
          )) {
            await ref.read(sessionProvider.notifier).logout();
          }
        },
      ),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        104 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Text('Gia đình', style: text.headlineSmall?.copyWith(fontSize: 24)),
        const SizedBox(height: AppSpacing.md),
        if (me != null) ...[
          SoftCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            onTap: editMyProfile,
            child: Row(
              children: [
                InitialAvatar(me.displayName, size: 48, userProfile: true),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        me.displayName,
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [group.name, if (me.phone != null && me.phone!.isNotEmpty) me.phone!].join(' · '),
                        style: text.bodySmall?.copyWith(color: AppColors.muted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Sửa tên & SĐT',
                  icon: Icon(Icons.edit_outlined, color: AppColors.muted),
                  onPressed: editMyProfile,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        for (final e in events)
          SoftCard(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            gradient: AppColors.dangerCardGradient,
            borderColor: AppColors.danger.withValues(alpha: 0.25),
            child: ListTile(
              leading: Icon(Icons.key, color: AppColors.danger),
              title: Text(e.action == 'PASSWORD_RESET'
                  ? 'Mật khẩu của bạn đã được đặt lại'
                  : '${e.byName} đã tạo mã đặt lại mật khẩu cho bạn'),
              subtitle: Text('Lúc ${e.at.hour.toString().padLeft(2, '0')}:${e.at.minute.toString().padLeft(2, '0')} '
                  'ngày ${e.at.day}/${e.at.month}. Nếu bạn không nhờ, hãy đổi mật khẩu ngay.'),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => const PasswordScreen(reset: false))),
            ),
          ),
        GroupMembersView(group: group, embedded: true),
        const SizedBox(height: AppSpacing.lg),
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < settingsTiles.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: AppColors.hairline, indent: AppSpacing.md, endIndent: AppSpacing.md),
                settingsTiles[i],
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          onPressed: () => leaveGroup(context, ref, group),
          child: const Text('Rời gia đình này'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          onPressed: () => _deleteAccount(context, ref),
          child: const Text('Xóa tài khoản'),
        ),
      ],
    );
  }
}

Future<({String displayName, String? phone})?> _showEditProfileDialog(BuildContext context, {required Me me}) =>
    showDialog<({String displayName, String? phone})>(
      context: context,
      builder: (_) => _EditProfileDialog(me: me),
    );

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.me});

  final Me me;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.me.displayName);
    _phoneCtrl = TextEditingController(text: widget.me.phone ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Sửa tên & SĐT'),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Tên hiển thị *', counterText: ''),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Nhập tên hiển thị' : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _phoneCtrl,
                  maxLength: 20,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Số điện thoại',
                    hintText: 'Để bố mẹ bấm "Gọi cho con"',
                    counterText: '',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
          FilledButton(
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              final rawPhone = _phoneCtrl.text.trim();
              Navigator.pop(
                context,
                (displayName: _nameCtrl.text.trim(), phone: rawPhone.isEmpty ? null : rawPhone),
              );
            },
            child: const Text('Lưu'),
          ),
        ],
      );
}

Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
  final ok = await confirm(
    context,
    title: 'Xóa tài khoản?',
    message:
        'Tài khoản của bạn sẽ bị xóa. Nếu bạn là người con duy nhất trong gia đình, '
        'thông tin của bố mẹ và ảnh thuốc cũng bị xóa. Không thể hoàn tác.',
    action: 'Xóa vĩnh viễn',
  );
  if (!ok) return;
  try {
    await ref.read(dioProvider).delete<void>('/api/me', queryParameters: {'confirm': true});
    await ref.read(sessionProvider.notifier).signOutLocally();
  } catch (e) {
    if (!context.mounted) return;
    final msg = errorCode(e) == 'transfer_required'
        ? 'Bạn đang quản lý lịch thuốc và còn anh chị em khác. Hãy giao quyền quản lý cho một người trước.'
        : describeNetworkError(e);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

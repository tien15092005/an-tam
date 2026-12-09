import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/section_label.dart';
import '../../core/theme/tokens.dart';
import '../caregiver/today_api.dart';
import 'code_dialog.dart';
import 'groups_api.dart';

/// Parents and children of one family, with the manager's actions (plan §5): add a parent and get the
/// phone pairing code, invite a sibling, hand over the right to set medicines, remove someone.
class GroupMembersView extends ConsumerWidget {
  const GroupMembersView({super.key, required this.group, this.embedded = false});

  final GroupDetail group;

  /// Inside another list (the family tab): no own scrolling.
  final bool embedded;

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action, {String? done}) async {
    try {
      await action();
      ref.invalidate(groupDetailProvider(group.id));
      ref.invalidate(meProvider);
      ref.invalidate(dayViewProvider);
      if (done != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeNetworkError(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.read(groupsApiProvider);
    final text = Theme.of(context).textTheme;
    final me = ref.watch(meProvider).value;
    final elders = group.members.where((m) => m.role == GroupRole.elder).toList();
    final caregivers = group.members.where((m) => m.role != GroupRole.elder).toList();
    final owner = group.iAmOwner;

    Future<void> showPairingCode(GroupMember e) => _run(context, ref, () async {
      final code = await api.pairingCode(group.id, e.userId);
      if (context.mounted) {
        await showCodeDialog(
          context,
          title: 'Mã ghép máy của ${e.displayName}',
          hint:
              'Trên điện thoại của bố mẹ: mở An Tâm, chọn "Tôi là bố / mẹ", nhập mã này. '
              'Máy cũ (nếu có) sẽ bị đăng xuất.',
          code: code,
        );
      }
    });

    Future<void> elderMenu(GroupMember e) async {
      final v = await showModalBottomSheet<String>(
        context: context,
        builder: (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Sửa thông tin (tên, SĐT, năm sinh)'),
                onTap: () => Navigator.pop(sheet, 'edit'),
              ),
              ListTile(
                leading: const Icon(Icons.phonelink_setup),
                title: const Text('Lấy mã ghép máy'),
                onTap: () => Navigator.pop(sheet, 'code'),
              ),
              ListTile(
                leading: const Icon(Icons.medication_outlined),
                title: const Text('Xem thuốc'),
                onTap: () => Navigator.pop(sheet, 'meds'),
              ),
              ListTile(
                leading: const Icon(Icons.phonelink_erase),
                title: const Text('Đăng xuất máy (khi mất máy)'),
                onTap: () => Navigator.pop(sheet, 'signout'),
              ),
              ListTile(
                leading: Icon(Icons.person_remove_outlined, color: AppColors.danger),
                title: Text('Xóa khỏi gia đình', style: TextStyle(color: AppColors.danger)),
                onTap: () => Navigator.pop(sheet, 'remove'),
              ),
            ],
          ),
        ),
      );
      if (v == null || !context.mounted) return;
      if (v == 'edit') {
        final edited = await _showElderDialog(context, existing: e);
        if (edited == null || !context.mounted) return;
        await _run(
          context,
          ref,
          () => api.updateElder(
            group.id,
            e.userId,
            callName: edited.callName,
            birthYear: edited.birthYear,
            phone: edited.phone,
            healthNote: edited.healthNote,
            timezone: e.timezone,
          ),
          done: 'Đã cập nhật thông tin ${edited.callName}',
        );
        return;
      }
      if (v == 'code') return showPairingCode(e);
      if (v == 'meds') {
        context.push('/groups/${group.id}/elders/${e.userId}/medications');
        return;
      }
      if (v == 'signout') {
        final ok = await confirm(
          context,
          title: 'Đăng xuất máy của ${e.displayName}?',
          message:
              'Dùng khi mất máy. Máy đó không xem được thuốc và thôi nhận thông báo. '
              'Dữ liệu vẫn giữ: ghép máy mới bằng "Lấy mã ghép máy".',
          action: 'Đăng xuất máy',
        );
        if (!ok || !context.mounted) return;
        await _run(context, ref, () => api.signOutElderPhone(group.id, e.userId), done: 'Đã đăng xuất máy của ${e.displayName}');
        return;
      }
      final ok = await confirm(
        context,
        title: 'Xóa ${e.displayName} khỏi gia đình?',
        message:
            'Hồ sơ, thuốc, ảnh thuốc và lịch sử uống thuốc của ${e.displayName} sẽ bị xóa. '
            'Điện thoại của ${e.displayName} sẽ thôi nhắc. Không thể hoàn tác.',
        action: 'Xóa vĩnh viễn',
      );
      if (!ok || !context.mounted) return;
      await _run(context, ref, () => api.removeElder(group.id, e.userId), done: 'Đã xóa ${e.displayName}');
    }

    bool hasMenu(GroupMember c) => c.userId != me?.id && (owner || c.role == GroupRole.owner);

    /// Any child can help a sibling who forgot their password; only the one who sets medicines manages members.
    Future<void> caregiverMenu(GroupMember c) async {
      final manage = owner && c.role == GroupRole.member;
      // Same rule as the server: the one who sets medicines for anyone, anyone for the one who sets medicines.
      final canReset = owner || c.role == GroupRole.owner;
      final v = await showModalBottomSheet<String>(
        context: context,
        builder: (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canReset)
                ListTile(
                  leading: const Icon(Icons.key),
                  title: const Text('Tạo mã đặt lại mật khẩu'),
                  subtitle: const Text('Khi người này quên mật khẩu'),
                  onTap: () => Navigator.pop(sheet, 'reset'),
                ),
              if (manage) ...[
                ListTile(
                  leading: const Icon(Icons.swap_horiz),
                  title: const Text('Giao quyền đặt lịch thuốc'),
                  onTap: () => Navigator.pop(sheet, 'transfer'),
                ),
                ListTile(
                  leading: Icon(Icons.person_remove_outlined, color: AppColors.danger),
                  title: Text('Xóa khỏi gia đình', style: TextStyle(color: AppColors.danger)),
                  onTap: () => Navigator.pop(sheet, 'remove'),
                ),
              ],
            ],
          ),
        ),
      );
      if (v == null || !context.mounted) return;
      if (v == 'reset') {
        await _run(context, ref, () async {
          final code = await api.createPasswordReset(group.id, c.userId);
          if (context.mounted) {
            await showCodeDialog(
              context,
              title: 'Mã đặt lại mật khẩu cho ${c.displayName}',
              hint:
                  'Gửi mã cho ${c.displayName} (gọi điện hoặc Zalo). Trên màn hình đăng nhập, bấm "Quên mật khẩu?", '
                  'nhập email, mã này và mật khẩu mới. Chỉ dùng được một lần.',
              code: code,
            );
          }
        });
        return;
      }
      final transfer = v == 'transfer';
      final ok = await confirm(
        context,
        title: transfer ? 'Giao quyền đặt lịch?' : 'Xóa khỏi gia đình?',
        message: transfer
            ? '${c.displayName} sẽ là người đặt và sửa lịch thuốc. Bạn vẫn xem lịch và nhận báo cáo.'
            : '${c.displayName} sẽ không xem được lịch của bố mẹ nữa.',
        action: transfer ? 'Giao quyền' : 'Xóa',
      );
      if (!ok || !context.mounted) return;
      await _run(
        context,
        ref,
        transfer ? () => api.transferOwnership(group.id, c.userId) : () => api.removeMember(group.id, c.userId),
        done: transfer ? 'Đã giao quyền đặt lịch' : 'Đã xóa ${c.displayName}',
      );
    }

    String elderLine(GroupMember e) {
      final parts = [if (e.birthYear != null) 'Sinh năm ${e.birthYear}', if (e.phone != null) e.phone!];
      if (owner) parts.add('Mã ghép máy');
      return parts.join(' · ');
    }

    final children = <Widget>[
      const SectionLabel('Bố mẹ'),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (elders.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    owner ? 'Chưa có hồ sơ bố mẹ. Thêm để đặt lịch thuốc.' : 'Chưa có hồ sơ bố mẹ.',
                    style: text.bodyMedium,
                  ),
                ),
              for (final e in elders)
                ListTile(
                  leading: InitialAvatar(e.displayName, strong: true),
                  title: Text(e.displayName, style: text.titleSmall),
                  subtitle: elderLine(e).isEmpty ? null : Text(elderLine(e)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: owner ? () => elderMenu(e) : () => context.push('/groups/${group.id}/elders/${e.userId}/medications'),
                ),
              if (owner)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.sm),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44), foregroundColor: AppColors.primary),
                    icon: const Icon(Icons.add, size: 20),
                    label: const Text('Thêm bố hoặc mẹ'),
                    onPressed: () async {
                      final added = await _showElderDialog(context);
                      if (added != null && context.mounted) {
                        await _run(
                          context,
                          ref,
                          () => api.addElder(
                            group.id,
                            callName: added.callName,
                            birthYear: added.birthYear,
                            phone: added.phone,
                            healthNote: added.healthNote,
                          ),
                          done: 'Đã thêm ${added.callName}',
                        );
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      const SectionLabel('Các con'),
      Card(
        child: Column(
          children: [
            for (final c in caregivers)
              ListTile(
                leading: InitialAvatar(c.displayName),
                title: Text(c.userId == me?.id ? '${c.displayName} (bạn)' : c.displayName),
                subtitle: c.role == GroupRole.owner ? const Text('Đặt và sửa lịch thuốc') : null,
                trailing: hasMenu(c) ? const Icon(Icons.more_horiz) : null,
                onTap: hasMenu(c) ? () => caregiverMenu(c) : null,
              ),
          ],
        ),
      ),
      if (owner) ...[
        const SizedBox(height: AppSpacing.xs),
        FilledButton.icon(
          icon: const Icon(Icons.person_add_alt_1, size: 20),
          label: const Text('Mời anh chị em'),
          onPressed: () => _run(context, ref, () async {
            final code = await api.createInvite(group.id);
            if (context.mounted) {
              await showCodeDialog(
                context,
                title: 'Mã mời vào gia đình',
                hint:
                    'Gửi mã này cho anh chị em qua Zalo. Họ đăng ký tài khoản người con rồi chọn "Nhập mã mời". '
                    'Mỗi mã dùng được một lần.',
                code: code,
              );
            }
          }),
        ),
      ],
    ];

    return embedded
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)
        : ListView(padding: const EdgeInsets.all(AppSpacing.md), children: children);
  }
}

typedef _ElderFormData = ({String callName, String? phone, int? birthYear, String? healthNote});

Future<_ElderFormData?> _showElderDialog(BuildContext context, {GroupMember? existing}) =>
    showDialog<_ElderFormData>(
      context: context,
      builder: (_) => _ElderDialog(existing: existing),
    );

class _ElderDialog extends StatefulWidget {
  const _ElderDialog({this.existing});

  final GroupMember? existing;

  @override
  State<_ElderDialog> createState() => _ElderDialogState();
}

class _ElderDialogState extends State<_ElderDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.displayName ?? '');
    _phoneCtrl = TextEditingController(text: widget.existing?.phone ?? '');
    _yearCtrl = TextEditingController(text: widget.existing?.birthYear?.toString() ?? '');
    _noteCtrl = TextEditingController(text: widget.existing?.healthNote ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _yearCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return AlertDialog(
      title: Text(editing ? 'Sửa thông tin bố / mẹ' : 'Thêm bố / mẹ'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                autofocus: !editing,
                maxLength: 60,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Tên gọi *', hintText: 'Ví dụ: Bà Lan', counterText: ''),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Nhập tên gọi' : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _phoneCtrl,
                maxLength: 20,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Số điện thoại (không bắt buộc)',
                  hintText: 'Để gọi nhanh từ mục Hôm nay',
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _yearCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Năm sinh (không bắt buộc)',
                  hintText: 'Ví dụ: 1952',
                ),
                validator: (v) {
                  final raw = v?.trim() ?? '';
                  if (raw.isEmpty) return null;
                  final y = int.tryParse(raw);
                  if (y == null || y < 1900 || y > 2100) return 'Năm sinh không hợp lệ (1900–2100)';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _noteCtrl,
                maxLength: 500,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú sức khỏe (không bắt buộc)',
                  hintText: 'Ví dụ: Cao huyết áp, dị ứng thuốc...',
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
            final rawYear = _yearCtrl.text.trim();
            final rawPhone = _phoneCtrl.text.trim();
            final rawNote = _noteCtrl.text.trim();
            Navigator.pop<_ElderFormData>(context, (
              callName: _nameCtrl.text.trim(),
              phone: rawPhone.isEmpty ? null : rawPhone,
              birthYear: rawYear.isEmpty ? null : int.parse(rawYear),
              healthNote: rawNote.isEmpty ? null : rawNote,
            ));
          },
          child: Text(editing ? 'Lưu' : 'Thêm'),
        ),
      ],
    );
  }
}

/// Leaving needs care: the one who sets medicines must hand over first, and the last child deletes the family.
Future<void> leaveGroup(BuildContext context, WidgetRef ref, GroupDetail group) async {
  final api = ref.read(groupsApiProvider);
  if (!await confirm(
    context,
    title: 'Rời gia đình?',
    message: 'Bạn sẽ không còn theo dõi lịch thuốc của gia đình này.',
    action: 'Rời',
  )) {
    return;
  }
  try {
    await api.leave(group.id);
  } catch (e) {
    if (errorCode(e) != 'confirm_delete_required' || !context.mounted) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeNetworkError(e))));
      return;
    }
    final sure = await confirm(
      context,
      title: 'Xóa thông tin gia đình?',
      message: 'Bạn là người con duy nhất. Rời đi sẽ xóa lịch thuốc của gia đình và đăng xuất điện thoại của bố mẹ.',
      action: 'Xóa',
    );
    if (!sure) return;
    try {
      await api.leave(group.id, confirmDelete: true);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeNetworkError(e))));
      return;
    }
  }
  ref.invalidate(meProvider);
  if (context.mounted) context.go('/');
}

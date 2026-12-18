import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/app_scope.dart';
import '../core/constants.dart';
import '../models/report.dart';
import 'common.dart';

Future<bool> confirmBlockUser(
  BuildContext context, {
  required String blockedUid,
  required String name,
}) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Block $name?',
    message: 'They won\'t be able to message you or send meetup requests, and any pending request between you will be cancelled. They won\'t be told that you blocked them.',
    confirmLabel: 'Block',
    destructive: true,
    icon: Icons.block_rounded,
  );
  if (!confirmed || !context.mounted) return false;
  try {
    final repo = AppScope.of(context).repository;
    final uid = repo.currentUid;
    if (uid == null) return false;
    await repo.blockUser(uid: uid, blockedUid: blockedUid, blockedName: name);
    if (context.mounted) {
      showSathSnack(context, '$name has been blocked.');
    }
    return true;
  } catch (error) {
    if (context.mounted) {
      showSathSnack(context, error.toString(), error: true);
    }
    return false;
  }
}

Future<void> showReportSheet(
  BuildContext context, {
  required String targetUserId,
  required ReportTargetType targetType,
  String targetId = '',
  String? contextLabel,
}) async {
  final reported = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ReportSheet(
      targetUserId: targetUserId,
      targetType: targetType,
      targetId: targetId,
      contextLabel: contextLabel,
    ),
  );
  if (reported == true && context.mounted) {
    showSathSnack(context, 'Report sent. Our moderation team will review it.');
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({
    required this.targetUserId,
    required this.targetType,
    required this.targetId,
    required this.contextLabel,
  });

  final String targetUserId;
  final ReportTargetType targetType;
  final String targetId;
  final String? contextLabel;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final TextEditingController _detailsController = TextEditingController();
  String? _selectedReason;
  bool _sending = false;
  String? _errorText;

  @override
  void dispose() {
    // Disposed here, once the sheet's exit animation has finished. Disposing
    // right after Navigator.pop would crash the still-animating TextField.
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    if (_selectedReason == null) {
      setState(() => _errorText = 'Choose a reason first.');
      return;
    }
    setState(() {
      _sending = true;
      _errorText = null;
    });
    try {
      final repo = AppScope.of(context).repository;
      final uid = repo.currentUid;
      if (uid == null) throw const SathException('Please sign in again.');
      await repo.report(
        report: UserReport(
          id: '',
          reporterId: uid,
          targetType: widget.targetType,
          targetUserId: widget.targetUserId,
          targetId: widget.targetId,
          reason: _selectedReason!,
          details: [
            ?widget.contextLabel,
            _detailsController.text.trim(),
          ].where((part) => part.isNotEmpty).join('\n'),
          status: 'open',
          createdAt: DateTime.now(),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _errorText = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 22,
        right: 22,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 22,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: context.borderColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.coral.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.flag_rounded, color: AppColors.coral),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Report',
                        style: TextStyle(
                          color: context.inkColor,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Reports are confidential and reviewed by moderators.',
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'What happened?',
              style: TextStyle(
                color: context.inkColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: kReportReasons.map((reason) {
                final selected = _selectedReason == reason;
                return ChoiceChip(
                  label: Text(reason),
                  selected: selected,
                  onSelected: _sending
                      ? null
                      : (_) => setState(() {
                          _selectedReason = reason;
                          _errorText = null;
                        }),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : context.inkColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  selectedColor: AppColors.primary,
                  backgroundColor: context.cardHighColor,
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _detailsController,
              enabled: !_sending,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText:
                    'Add any details that would help us review this (optional)',
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 4),
              Text(
                _errorText!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _sending ? null : _submit,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(_sending ? 'Sending…' : 'Send report'),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'For immediate danger, contact local emergency services. Alongside is not an emergency service.',
              style: TextStyle(
                color: context.mutedColor,
                fontSize: 10.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

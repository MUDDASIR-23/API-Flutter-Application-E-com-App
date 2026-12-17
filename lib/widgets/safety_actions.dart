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
  String? selectedReason;
  final detailsController = TextEditingController();
  var sending = false;
  String? errorText;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setSheetState) {
        Future<void> submit() async {
          if (selectedReason == null) {
            setSheetState(() => errorText = 'Choose a reason first.');
            return;
          }
          setSheetState(() {
            sending = true;
            errorText = null;
          });
          try {
            final repo = AppScope.of(context).repository;
            final uid = repo.currentUid;
            if (uid == null) throw const SathException('Please sign in again.');
            await repo.report(
              report: UserReport(
                id: '',
                reporterId: uid,
                targetType: targetType,
                targetUserId: targetUserId,
                targetId: targetId,
                reason: selectedReason!,
                details: [
                  ?contextLabel,
                  detailsController.text.trim(),
                ].where((part) => part.isNotEmpty).join('\n'),
                status: 'open',
                createdAt: DateTime.now(),
              ),
            );
            if (!sheetContext.mounted) return;
            Navigator.of(sheetContext).pop();
            if (context.mounted) {
              showSathSnack(
                context,
                'Report sent. Our moderation team will review it.',
              );
            }
          } catch (error) {
            setSheetState(() {
              sending = false;
              errorText = error.toString();
            });
          }
        }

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
                      child: const Icon(
                        Icons.flag_rounded,
                        color: AppColors.coral,
                      ),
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
                    final selected = selectedReason == reason;
                    return ChoiceChip(
                      label: Text(reason),
                      selected: selected,
                      onSelected: sending
                          ? null
                          : (_) => setSheetState(() {
                              selectedReason = reason;
                              errorText = null;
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
                  controller: detailsController,
                  enabled: !sending,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: 'Add any details that would help us review this (optional)',
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    errorText!,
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
                    onPressed: sending ? null : submit,
                    icon: sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text(sending ? 'Sending…' : 'Send report'),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'For immediate danger, contact local emergency services. SATH is not an emergency service.',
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
      },
    ),
  );
  detailsController.dispose();
}

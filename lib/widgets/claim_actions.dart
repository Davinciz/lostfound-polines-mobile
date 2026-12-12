import 'dart:io';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/claim.dart';
import '../utils/api_error.dart';
import '../utils/app_colors.dart';
import '../utils/photo_picker_helper.dart';
import '../utils/widgets.dart';

/// Shared role rules and confirmations for detail and chat.
class ClaimActions extends StatefulWidget {
  final Claim claim;
  final String? userId;
  final ApiClient api;
  final ValueChanged<Claim> onReloaded;
  final VoidCallback? onReloadStarted;
  final ValueChanged<Claim>? onReloadedFromGet;
  const ClaimActions({
    super.key,
    required this.claim,
    required this.userId,
    required this.api,
    required this.onReloaded,
    this.onReloadStarted,
    this.onReloadedFromGet,
  });
  @override
  State<ClaimActions> createState() => _ClaimActionsState();
}

class _ClaimActionsState extends State<ClaimActions> {
  bool _busy = false;
  bool _submitting = false;
  Future<void> _run(Future<Claim> Function() action, String success) async {
    setState(() => _submitting = true);
    widget.onReloadStarted?.call();
    try {
      final updated = await action();
      if (!mounted) return;
      widget.onReloaded(updated);
      AppSnackBar.success(context, success);
      try {
        widget.onReloadStarted?.call();
        final fresh = await widget.api.getClaim(widget.claim.id);
        if (mounted) {
          widget.onReloaded(fresh);
          widget.onReloadedFromGet?.call(fresh);
        }
      } catch (e) {
        if (mounted) {
          AppSnackBar.error(
            context,
            'Aksi berhasil, tetapi detail belum diperbarui. ${apiErrorMessage(e)}',
          );
        }
      }
    } catch (e) {
      if (mounted) AppSnackBar.error(context, apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirm(String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final reason = TextEditingController();
    final requiresReason = action != 'accept';
    final title = action == 'accept'
        ? (widget.claim.targetsFound ? 'Cocok' : 'Ya, ini barang saya')
        : action == 'reject'
        ? (widget.claim.targetsFound ? 'Tidak cocok' : 'Bukan barang saya')
        : 'Batalkan Claim';
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action == 'accept'
                        ? 'Pastikan ini benar pemilik/barang asli. Laporan akan dikunci dan claim lain dibekukan.'
                        : action == 'reject'
                        ? 'Wajib isi alasan. Chat akan ditutup.'
                        : 'Wajib isi alasan pembatalan. Chat akan ditutup.',
                  ),
                  if (requiresReason)
                    TextField(
                      controller: reason,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Alasan (wajib)',
                      ),
                      onChanged: (_) => update(() {}),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Kembali'),
              ),
              FilledButton(
                onPressed: requiresReason && reason.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(dialogContext, true),
                child: const Text('Konfirmasi'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
      final text = reason.text.trim();
      await _run(
        () => action == 'accept'
            ? widget.api.acceptClaim(widget.claim.id)
            : action == 'reject'
            ? widget.api.rejectClaim(widget.claim.id, text)
            : widget.api.withdrawClaim(widget.claim.id, text),
        action == 'accept'
            ? 'Claim disetujui.'
            : action == 'reject'
            ? 'Claim ditolak.'
            : 'Claim dibatalkan.',
      );
    } finally {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      reason.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _transfer() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final photo = await showDialog<File>(
        context: context,
        builder: (_) => const ClaimTransferDialog(),
      );
      if (photo == null || !mounted) return;
      await _run(
        () => widget.api.markTransferred(widget.claim.id, photo),
        'Serah terima berhasil dicatat.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final claim = widget.claim;
    final claimant = claim.isClaimant(widget.userId);
    final receiver = claim.isReceiver(widget.userId);
    if (!claimant && !receiver) return const SizedBox.shrink();
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final pending = claim.status == ClaimStatus.pending;
    final accepted = claim.status == ClaimStatus.accepted;
    final String hint;
    switch (claim.status) {
      case ClaimStatus.pending:
        hint = claimant
            ? (claim.targetsFound
                  ? 'Kamu mengajukan claim. Tunggu penemu memverifikasi lewat chat.'
                  : 'Kamu mengajukan claim. Tunggu pemilik barang memverifikasi lewat chat.')
            : (claim.targetsFound
                  ? 'Seseorang mengklaim barang ini. Tanyakan ciri yang tidak terlihat di foto, lalu putuskan apakah ini pemilik asli.'
                  : 'Seseorang menemukan barangmu. Tanyakan detail barang yang ditemukan untuk memastikan ini milikmu.');
      case ClaimStatus.accepted:
        hint = claimant
            ? 'Claim disetujui. Koordinasikan waktu dan tempat serah terima lewat chat, lalu tekan tombol di bawah setelah bertemu.'
            : 'Kamu menyetujui claim ini. Koordinasikan waktu dan tempat serah terima lewat chat, lalu tekan tombol di bawah setelah bertemu.';
      case ClaimStatus.rejected:
        hint =
            'Claim ditolak. Alasan: ${claim.closedReason ?? (claim.rejectedByAdmin ? claim.adminNote : null) ?? 'Tidak tersedia'}';
      case ClaimStatus.withdrawn:
        hint =
            'Claim dibatalkan. Alasan: ${claim.closedReason ?? 'Tidak tersedia'}';
      case ClaimStatus.returned:
        hint = 'Barang sudah diserahkan. Terima kasih!';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          alignment: Alignment.topLeft,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.of(context).neutralSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: AnimatedSwitcher(
              duration: duration,
              layoutBuilder: (currentChild, _) => currentChild!,
              child: Text(hint, key: ValueKey(hint)),
            ),
          ),
        ),
        if (pending && receiver) ...[
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.of(context).success,
              foregroundColor: Theme.of(context).colorScheme.onTertiary,
            ),
            onPressed: _busy ? null : () => _confirm('accept'),
            child: Text(claim.targetsFound ? 'Cocok' : 'Ya, ini barang saya'),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.of(context).danger,
            ),
            onPressed: _busy ? null : () => _confirm('reject'),
            child: Text(
              claim.targetsFound ? 'Tidak cocok' : 'Bukan barang saya',
            ),
          ),
        ],
        if (accepted) ...[
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _transfer,
            child: const Text('Barang sudah diserahkan'),
          ),
        ],
        if (claimant && (pending || accepted))
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.of(context).danger,
            ),
            onPressed: _busy ? null : () => _confirm('withdraw'),
            child: const Text('Batalkan Claim'),
          ),
        if (_submitting) const LinearProgressIndicator(),
      ],
    );
  }
}

class ClaimTransferDialog extends StatefulWidget {
  const ClaimTransferDialog({super.key});
  @override
  State<ClaimTransferDialog> createState() => _ClaimTransferDialogState();
}

class _ClaimTransferDialogState extends State<ClaimTransferDialog> {
  File? _photo;
  bool _picking = false;
  Future<void> _pick() async {
    setState(() => _picking = true);
    try {
      final photos = await PhotoPickerHelper.showPickerBottomSheet(
        context: context,
        remainingSlots: 1,
      );
      if (mounted && photos.isNotEmpty) setState(() => _photo = photos.first);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Barang sudah diserahkan'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Upload foto bukti serah terima. Wajib 1 foto.'),
          if (_photo != null) ...[
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              key: ValueKey(_photo!.path),
              tween: Tween(begin: 0.92, end: 1.0),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Image.file(_photo!, height: 160, fit: BoxFit.contain),
            ),
          ],
          OutlinedButton.icon(
            onPressed: _picking ? null : _pick,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(
              _photo == null ? 'Pilih foto bukti' : 'Ganti foto bukti',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _picking ? null : () => Navigator.pop(context),
        child: const Text('Kembali'),
      ),
      FilledButton(
        onPressed: _photo == null || _picking
            ? null
            : () => Navigator.pop(context, _photo),
        child: const Text('Kirim'),
      ),
    ],
  );
}

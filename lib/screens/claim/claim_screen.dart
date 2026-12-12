import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/claim.dart';
import '../../models/conversation.dart';
import '../../models/lost_report.dart';
import '../../models/found_report.dart';
import '../../utils/api_error.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../../widgets/app_surface.dart';
import '../../widgets/figcraft_components.dart';
import '../auth/auth_provider.dart';
import '../chat/chat_screen.dart';
import 'claim_detail_screen.dart';

class ClaimScreen extends StatefulWidget {
  final FoundReport? foundReport;
  final LostReport? lostReport;

  const ClaimScreen.forFoundReport(this.foundReport, {super.key})
    : lostReport = null,
      assert(foundReport != null);

  const ClaimScreen.forLostReport(this.lostReport, {super.key})
    : foundReport = null,
      assert(lostReport != null);

  @override
  State<ClaimScreen> createState() => _ClaimScreenState();
}

class _ClaimScreenState extends State<ClaimScreen> {
  late final ApiClient _apiClient;

  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  bool _isSubmitting = false;
  bool _linkOwnReport = false;
  bool _isLoadingOwn = false;
  String? _loadError;
  List<dynamic> _myReports = [];
  dynamic _selectedReport;
  String? _error;

  @override
  void initState() {
    super.initState();
    _apiClient = context.read<ApiClient>();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadMyReports() async {
    setState(() {
      _isLoadingOwn = true;
      _loadError = null;
    });

    try {
      final all = <dynamic>[];
      var page = 1;
      if (widget.foundReport != null) {
        // Target = temuan, laporan sendiri = hilang
        while (true) {
          final response = await _apiClient.getLostReports(
            mine: true,
            status: 'pending',
            page: page,
            perPage: 50,
          );
          all.addAll(response.data);
          if (page >= response.lastPage) break;
          page++;
        }
      } else {
        // Target = hilang, laporan sendiri = temuan
        while (true) {
          final response = await _apiClient.getFoundReports(
            mine: true,
            status: 'pending',
            page: page,
            perPage: 50,
          );
          all.addAll(response.data);
          if (page >= response.lastPage) break;
          page++;
        }
      }

      if (mounted) {
        setState(() {
          _myReports = all;
          _isLoadingOwn = false;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          _loadError = apiErrorMessage(e);
          _isLoadingOwn = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = 'Gagal memuat laporan. Silakan coba lagi.';
          _isLoadingOwn = false;
        });
      }
    }
  }

  Future<void> _submitClaim() async {
    if (!_formKey.currentState!.validate()) return;
    if (_linkOwnReport && _selectedReport == null) {
      setState(
        () => _error = 'Pilih laporan atau matikan tautan laporan sendiri',
      );
      return;
    }

    final formRoute = ModalRoute.of(context);
    final currentUserId = context.read<AuthProvider?>()?.user?.id;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final Claim createdClaim;
    try {
      final claim = Claim(
        lostReportId: widget.foundReport != null
            ? (_linkOwnReport && _selectedReport is LostReport
                  ? _selectedReport.id
                  : null)
            : widget.lostReport!.id,
        foundReportId: widget.foundReport != null
            ? widget.foundReport!.id
            : (_linkOwnReport && _selectedReport is FoundReport
                  ? _selectedReport.id
                  : null),
        reason: _reasonController.text.trim(),
        status: ClaimStatus.pending,
      );

      createdClaim = await _apiClient.createClaim(claim);
    } on DioException catch (e) {
      final msg = apiErrorMessage(e);
      if (!mounted || formRoute?.isActive == false) return;
      setState(() {
        _error = msg;
        _isSubmitting = false;
      });
      AppSnackBar.error(context, msg);
      return;
    } catch (e) {
      const msg = 'Gagal mengajukan claim. Silakan coba lagi.';
      if (!mounted || formRoute?.isActive == false) return;
      setState(() {
        _error = msg;
        _isSubmitting = false;
      });
      AppSnackBar.error(context, msg);
      return;
    }

    if (!mounted || formRoute?.isActive == false) return;

    // Claim sudah tersimpan. Kegagalan membuka chat tidak boleh membuat
    // pengajuan terlihat gagal; pengguna tetap diarahkan ke detail claim.
    Conversation? conversation;
    try {
      conversation = await _apiClient.createConversation(
        claimId: createdClaim.id,
        currentUserId: currentUserId,
      );
    } catch (e) {
      conversation = null;
    }

    // State form tetap mounted selama animasi Back.
    if (!mounted || formRoute?.isActive == false) return;

    final navigator = Navigator.of(context);
    final detailClaim = _withTargetFallback(createdClaim);

    AppSnackBar.success(context, 'Claim berhasil diajukan!');
    navigator.pushReplacement(
      MaterialPageRoute(builder: (_) => ClaimDetailScreen(claim: detailClaim)),
      result: true,
    );

    if (conversation != null) {
      final chatConversation = conversation;
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: chatConversation.id,
            otherUser: chatConversation.otherUser,
            claimId: chatConversation.claimId ?? createdClaim.id,
            reportContext: chatConversation.reportContext,
            canSend: chatConversation.canSend,
            readonlyReason: chatConversation.readonlyReason,
          ),
        ),
      );
    }
  }

  /// Lengkapi relasi laporan target dari data layar bila respons API minim.
  Claim _withTargetFallback(Claim claim) {
    final foundReport = claim.foundReport ?? widget.foundReport;
    final lostReport = claim.lostReport ?? widget.lostReport;
    if (identical(foundReport, claim.foundReport) &&
        identical(lostReport, claim.lostReport)) {
      return claim;
    }
    return Claim(
      id: claim.id,
      lostReportId: claim.lostReportId,
      foundReportId: claim.foundReportId,
      claimantId: claim.claimantId,
      status: claim.status,
      reason: claim.reason,
      acceptedAt: claim.acceptedAt,
      closedReason: claim.closedReason,
      counterpartWhatsapp: claim.counterpartWhatsapp,
      closedBy: claim.closedBy,
      adminNote: claim.adminNote,
      proofOfTransferPhotoUrl: claim.proofOfTransferPhotoUrl,
      transferredAt: claim.transferredAt,
      transferredBy: claim.transferredBy,
      lostReport: lostReport,
      foundReport: foundReport,
      claimant: claim.claimant,
      createdAt: claim.createdAt,
      updatedAt: claim.updatedAt,
    );
  }

  @override
  Widget build(BuildContext context) {
    final targetReport = widget.foundReport ?? widget.lostReport;
    final isTargetFound = widget.foundReport != null;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan Claim')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Reveal(
                child: _buildTargetCard(context, targetReport!, isTargetFound),
              ),
              const SizedBox(height: 24),
              Reveal(
                delay: const Duration(milliseconds: 50),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tautkan laporan ${isTargetFound ? 'hilang' : 'temuan'} milikku (opsional)',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    Switch(
                      value: _linkOwnReport,
                      onChanged: (v) {
                        setState(() {
                          _linkOwnReport = v;
                          if (v && _myReports.isEmpty && !_isLoadingOwn) {
                            _loadMyReports();
                          }
                          if (!v) {
                            _selectedReport = null;
                            _loadError = null;
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
              AnimatedSize(
                alignment: Alignment.topLeft,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: AnimatedSwitcher(
                  duration: duration,
                  // The outgoing form fields must leave the Form immediately.
                  layoutBuilder: (currentChild, _) =>
                      currentChild ?? const SizedBox.shrink(),
                  child: _linkOwnReport
                      ? Padding(
                          key: const ValueKey('own-report-selector'),
                          padding: const EdgeInsets.only(top: 8),
                          child: _buildOwnReportSelector(context),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 24),
              Reveal(
                delay: const Duration(milliseconds: 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jelaskan ciri khusus/alasan klaim',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _reasonController,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Ada goresan di sudut kanan dan stiker di belakang...',
                      ),
                      maxLines: 5,
                      maxLength: 1000,
                      validator: (value) {
                        final v = value?.trim() ?? '';
                        if (v.isEmpty) {
                          return 'Alasan wajib diisi';
                        }
                        if (v.length < 10) {
                          return 'Alasan minimal 10 karakter';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: AppColors.of(context).danger),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            border: Border(
              top: BorderSide(color: AppColors.of(context).border),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LoadingButton(
                text: 'Kirim Pengajuan Claim',
                onPressed: _isSubmitting ? () {} : _submitClaim,
                isLoading: _isSubmitting,
                disabled: _isSubmitting,
              ),
              const SizedBox(height: 8),
              Text(
                'Setelah diajukan, ruang chat dengan '
                '${isTargetFound ? 'penemu' : 'pemilik'} terbuka otomatis di tab Chat.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTargetCard(BuildContext context, dynamic report, bool isFound) {
    final title = isFound
        ? (report as FoundReport).title
        : (report as LostReport).title;
    final code = isFound ? report.code : (report as LostReport).code;
    final photoUrls = isFound
        ? report.photoUrls
        : (report as LostReport).photoUrls;

    return AppSurface(
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 64,
                height: 64,
                child: photoUrls.isNotEmpty
                    ? Image.network(
                        photoUrls.first,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const _PhotoFallback(),
                      )
                    : const _PhotoFallback(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isFound ? 'Barang ditemukan' : 'Barang hilang',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.of(context).reportKind(!isFound),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (code != null && code.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      code,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.of(context).textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOwnReportSelector(BuildContext context) {
    if (_isLoadingOwn) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: CircularProgressIndicator(
            color: AppColors.of(context).primary,
          ),
        ),
      );
    }

    if (_loadError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _loadError!,
            style: TextStyle(color: AppColors.of(context).danger),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadMyReports,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ],
      );
    }

    if (_myReports.isEmpty) {
      return Text(
        'Kamu belum punya laporan ${widget.foundReport != null ? 'hilang' : 'temuan'} berstatus pending.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<dynamic>(
          initialValue: _selectedReport,
          isExpanded: true,
          decoration: InputDecoration(
            hintText:
                'Pilih laporan ${widget.foundReport != null ? 'hilang' : 'temuan'}',
          ),
          items: _myReports.map((r) {
            final title = r is LostReport ? r.title : (r as FoundReport).title;
            final date = r is LostReport
                ? r.lostDate
                : (r as FoundReport).foundDate;
            final dateStr = DateFormat('dd MMM yyyy').format(date);
            return DropdownMenuItem<dynamic>(
              value: r,
              child: Text(
                '$title • $dateStr',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: (v) {
            setState(() => _selectedReport = v);
          },
          validator: (value) {
            if (_linkOwnReport && value == null) {
              return 'Wajib pilih laporan atau matikan tautan';
            }
            return null;
          },
        ),
        if (_selectedReport != null) ...[
          const SizedBox(height: 12),
          Reveal(
            key: ValueKey(_selectedReport.id),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.94, end: 1.0),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: _buildSelectedCard(context),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSelectedCard(BuildContext context) {
    final title = _selectedReport is LostReport
        ? (_selectedReport as LostReport).title
        : (_selectedReport as FoundReport).title;
    final date = _selectedReport is LostReport
        ? (_selectedReport as LostReport).lostDate
        : (_selectedReport as FoundReport).foundDate;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.check_circle, color: AppColors.of(context).success),
      title: Text(title),
      subtitle: Text(
        DateFormat('dd MMM yyyy').format(date),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.of(context).surface,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.of(context).textSecondary,
        ),
      ),
    );
  }
}

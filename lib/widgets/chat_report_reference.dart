import 'package:flutter/material.dart';

import '../models/conversation.dart';
import '../utils/app_colors.dart';
import 'app_surface.dart';
import 'figcraft_components.dart';

class ChatReportReferenceCard extends StatefulWidget {
  final ConversationReport reference;
  final VoidCallback? onTap;
  const ChatReportReferenceCard({
    super.key,
    required this.reference,
    this.onTap,
  });

  @override
  State<ChatReportReferenceCard> createState() =>
      _ChatReportReferenceCardState();
}

class _ChatReportReferenceCardState extends State<ChatReportReferenceCard> {
  bool _pressed = false;

  Widget _placeholder() => ColoredBox(
    color: AppColors.of(context).photoPlaceholder,
    child: Center(
      child: Icon(
        Icons.image_outlined,
        color: AppColors.of(context).textSecondary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final onTap = widget.onTap;
    final reference = widget.reference;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final pressed = onTap != null && _pressed && !disableAnimations;
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 120);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Reveal(
        child: AnimatedScale(
          scale: pressed ? 0.985 : 1,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: AppSurface(
            borderRadius: BorderRadius.circular(32),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              onHighlightChanged: onTap == null
                  ? null
                  : (value) => setState(() {
                      _pressed = value;
                    }),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: reference.photoUrl?.isNotEmpty == true
                            ? Image.network(
                                reference.photoUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => _placeholder(),
                              )
                            : _placeholder(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.reportKindBackground(
                                    reference.isLost,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  reference.isLost ? 'Hilang' : 'Ditemukan',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.reportKind(reference.isLost),
                                  ),
                                ),
                              ),
                              if (reference.code?.isNotEmpty == true)
                                Text(
                                  reference.code!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.of(context).textSecondary,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            reference.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            reference.location?.trim().isNotEmpty == true
                                ? reference.location!
                                : 'Lokasi tidak diketahui',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.of(context).textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onTap != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: AnimatedSlide(
                          offset: Offset(pressed ? 0.15 : 0, 0),
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: AppColors.of(context).primary,
                          ),
                        ),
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
}

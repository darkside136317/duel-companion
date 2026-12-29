import 'package:flutter/material.dart';

import '../models/card.dart';
import '../models/game_format.dart';
import 'card_image.dart';
import 'common.dart';

class CardTile extends StatelessWidget {
  const CardTile({
    super.key,
    required this.card,
    required this.format,
    required this.onTap,
    this.trailing,
    this.showDate = false,
    this.code,
  });

  final YgoCard card;
  final GameFormat format;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool showDate;

  /// The set code or passcode that was searched for, or the number in a set.
  final String? code;

  @override
  Widget build(BuildContext context) {
    final date = showDate ? card.newestDate(format) : null;
    final undated = showDate && date == null && card.early;
    // Another region's date stands in when this format has none.
    final region = card.regionFor(format);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            SizedBox(height: 68, child: CardImage(card, showName: false)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.name,
                    maxLines: date == null && !undated && code == null ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    cardSummary(card),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                  if (code != null)
                    Text(
                      code!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(
                        color: context.colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else if (date != null || undated)
                    Text(
                      '${region.label} · ${releaseText(context, date)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(
                        color: isUpcoming(date)
                            ? context.colors.primary
                            : context.colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            BanBadge(card.ban(format)),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/core/utils/surah_names.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../quran/presentation/providers/bookmark_provider.dart';

class ContinueReadingCard extends StatelessWidget {
  const ContinueReadingCard({super.key});
  @override
  Widget build(BuildContext context) {
    final bookmark = context.watch<BookmarkProvider>();
    if (!bookmark.hasBookmark) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: ListTile(
        leading: const Icon(Icons.bookmark),
        title: Text(l10nOf(context).continueReadingCardMessage1),
        subtitle: Text(
          // By number: a bookmark of an earlier version was saved with the
          // name as it was shown then ("ال عمران").
          switch (surahNameAr(bookmark.surahNumber ?? 0)) {
            final String name => l10nOf(context).surahAudioModelMessage1(name),
            null => l10nOf(context).continueReadingCardMessage2,
          },
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/quran/surah/${bookmark.surahNumber}'),
      ),
    );
  }
}

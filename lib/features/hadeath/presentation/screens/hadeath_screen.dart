import 'package:sakina_app/core/widgets/sakina_hero_app_bar.dart';
import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/core/accessibility/digit_style.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

import '../../../../core/widgets/pulse_loader.dart';
import '../providers/hadeath_provider.dart';
import '../widgets/hadeath_card.dart';

class HadeathScreen extends StatefulWidget {
  const HadeathScreen({super.key});

  @override
  State<HadeathScreen> createState() => _HadeathScreenState();
}

class _HadeathScreenState extends State<HadeathScreen> {
  /// Kept here: the field itself is dropped when it scrolls out of view.
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Load Ahadeth when screen initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The provider outlives the screen; an old search must not hide
      // hadith behind an empty field.
      context.read<HadeathProvider>()
        ..search('')
        ..loadAhadeth();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SakinaHeroScaffold(
      title: l10nOf(context).hadeathScreenMessage1,
      actions: [
        IconButton(
          tooltip: l10nOf(context).hadithLibraryTitle,
          icon: const Icon(Icons.local_library_outlined),
          onPressed: () => context.push('/hadeath/library'),
        ),
      ],
      slivers: [
        Consumer<HadeathProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading) {
              return const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: PulseLoader(lines: 6)),
              );
            }

            if (provider.errorMessage != null) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    provider.errorMessage!,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (provider.ahadethList.isEmpty) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    l10nOf(context).hadeathScreenMessage2,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            }

            final visible = provider.visible;
            return SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.md),
              sliver: SliverList.builder(
                itemCount: visible.isEmpty ? 2 : visible.length + 1,
                itemBuilder: (context, row) {
                  if (row == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: TextField(
                        key: const Key('hadith-search'),
                        controller: _search,
                        decoration: InputDecoration(
                          labelText: l10nOf(context).hadithSearch,
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: provider.query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: l10nOf(context).siraClearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _search.clear();
                                    provider.search('');
                                  },
                                ),
                        ),
                        onChanged: provider.search,
                      ),
                    );
                  }
                  if (visible.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        l10nOf(context).hadithNoResults,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    );
                  }
                  final index = visible[row - 1].number - 1;
                  final hadeath = visible[row - 1].hadeath;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.ms),
                    child: HadeathCard(
                      title: hadeath.title.isEmpty
                          ? l10nOf(
                              context,
                            ).hadeathScreenMessage3(context.digits(index + 1))
                          : hadeath.title,
                      onTap: () {
                        context.push('/hadeath/details/$index', extra: hadeath);
                      },
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

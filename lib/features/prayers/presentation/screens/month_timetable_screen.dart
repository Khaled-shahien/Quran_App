import 'package:sakina_app/features/settings/presentation/providers/digit_style_controller.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';
import 'package:sakina_app/core/accessibility/digit_style.dart';
import 'package:sakina_app/core/theme/app_radius.dart';
import 'package:sakina_app/core/theme/app_spacing.dart';
import 'package:sakina_app/core/utils/hijri_calendar_data.dart';
import 'package:sakina_app/l10n/app_localizations.dart';
import 'package:sakina_app/l10n/localization.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/prayer_times_entity.dart';
import '../providers/prayer_times_provider.dart';

/// One day's row of the timetable.
typedef TimetableDay = ({DateTime date, PrayerTimesEntity times});

/// Column headers and the six times of a day, in order.
List<String> timetableTimes(PrayerTimesEntity t) => [
  t.fajr ?? '',
  t.sunrise ?? '',
  t.dhuhr ?? '',
  t.asr ?? '',
  t.maghrib ?? '',
  t.isha ?? '',
];

List<String> timetableHeaders(AppLocalizations l10n) => [
  l10n.monthTableDay,
  l10n.prayerTimesWidgetMessage8,
  l10n.prayerTimesPerformanceProviderMessage1,
  l10n.prayerTimesWidgetMessage9,
  l10n.prayerTimesWidgetMessage10,
  l10n.prayerTimesWidgetMessage11,
  l10n.prayerTimesWidgetMessage12,
];

/// Shares a file through the system sheet; replaced in tests.
typedef TimetableSharer = Future<void> Function(String path, String mime);

Future<void> _shareFile(String path, String mime) async {
  await SharePlus.instance.share(
    ShareParams(files: [XFile(path, mimeType: mime)]),
  );
}

/// The month's prayer times for the current place, computed on the phone,
/// with the Hijri date of each day; shared as an image or a PDF.
class MonthTimetableScreen extends StatefulWidget {
  const MonthTimetableScreen({
    super.key,
    this.share = _shareFile,
    this.folder = getTemporaryDirectory,
    this.clock = DateTime.now,
  });

  final TimetableSharer share;
  final Future<Directory> Function() folder;
  final DateTime Function() clock;

  @override
  State<MonthTimetableScreen> createState() => _MonthTimetableScreenState();
}

class _MonthTimetableScreenState extends State<MonthTimetableScreen> {
  late DateTime _month;
  List<TimetableDay>? _days;
  bool _busy = false;
  final GlobalKey _table = GlobalKey();
  final ScrollController _scroll = ScrollController();
  final ScrollController _sideways = ScrollController();

  final GlobalKey _rows = GlobalKey();

  /// Where the row with the names of the times starts in the scrolled sheet.
  double get _headingTop {
    final rows = _rows.currentContext?.findRenderObject();
    final sheet = _table.currentContext?.findRenderObject();
    return rows is RenderBox && rows.hasSize && sheet is RenderBox
        ? rows.localToGlobal(Offset.zero, ancestor: sheet).dy
        : double.infinity;
  }

  @override
  void initState() {
    super.initState();
    final now = widget.clock();
    _month = DateTime(now.year, now.month);
    unawaited(_load());
  }

  Future<void> _load() async {
    final provider = context.read<PrayerTimesProvider>();
    setState(() => _days = null);
    final days = await provider.monthTimes(_month.year, _month.month);
    if (!mounted) return;
    setState(() => _days = days);
    final now = widget.clock();
    if (_month.year != now.year || _month.month != now.month) return;
    // Opens at today, with the days just before it still in view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(
        (_headingTop + (now.day - 4) * _rowHeight(context)).clamp(
          0,
          _scroll.position.maxScrollExtent,
        ),
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _sideways.dispose();
    super.dispose();
  }

  void _shift(int months) {
    _month = DateTime(_month.year, _month.month + months);
    unawaited(_load());
  }

  int _hijriOffset() {
    try {
      return context.read<SharedPreferences>().getInt('hijri_offset_days') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  String _monthTitle(BuildContext context) => context.dateDigits(
    MaterialLocalizations.of(context).formatMonthYear(_month),
  );

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = l10nOf(context).monthTableShareFailed;
    try {
      await work();
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _file(String extension) async {
    final dir = await widget.folder();
    return '${dir.path}/sakina_timetable_${_month.year}_${_month.month}.$extension';
  }

  Future<void> _shareImage() => _run(() async {
    final boundary =
        _table.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw StateError('No image');
    final path = await _file('png');
    await File(path).writeAsBytes(data.buffer.asUint8List(), flush: true);
    await widget.share(path, 'image/png');
  });

  Future<void> _sharePdf() => _run(() async {
    final days = _days;
    if (days == null) return;
    final l10n = l10nOf(context);
    final digits = context.read<DigitStyleController?>()?.style;
    String d(String s) => digits == null ? s : applyDigitStyle(s, digits);
    final hijri = HijriConverter(offsetDays: _hijriOffset());
    final title = _monthTitle(context);
    final place = context.read<PrayerTimesProvider>().locationLabel;
    final font = pw.Font.ttf(await rootBundle.load('fonts/Amiri-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('fonts/Amiri-Bold.ttf'));
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: font, bold: bold),
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '${l10n.monthTableTitle} - $title',
              style: const pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(place, style: const pw.TextStyle(fontSize: 11)),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headers: timetableHeaders(l10n),
              data: [
                for (final day in days)
                  [
                    d(_dayLabel(day.date, hijri)),
                    for (final t in timetableTimes(day.times)) d(t),
                  ],
              ],
              cellAlignment: pw.Alignment.center,
              headerStyle: const pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(
                vertical: 2,
                horizontal: 4,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              l10n.monthTableFootnote,
              style: const pw.TextStyle(fontSize: 8),
            ),
          ],
        ),
      ),
    );
    final path = await _file('pdf');
    await File(path).writeAsBytes(await doc.save(), flush: true);
    await widget.share(path, 'application/pdf');
  });

  /// "18 / 7" - the civil day and the Hijri day of the month.
  static String _dayLabel(DateTime date, HijriConverter hijri) {
    final h = hijri.of(date);
    return h == null ? '${date.day}' : '${date.day} / ${h.day}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = l10nOf(context);
    final theme = Theme.of(context);
    final days = _days;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.monthTableTitle),
        actions: [
          IconButton(
            key: const Key('month-share-image'),
            tooltip: l10n.monthTableShareImage,
            icon: const Icon(Icons.image_outlined),
            onPressed: days == null || _busy ? null : _shareImage,
          ),
          IconButton(
            key: const Key('month-share-pdf'),
            tooltip: l10n.monthTableSharePdf,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: days == null || _busy ? null : _sharePdf,
          ),
        ],
      ),
      body: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.monthTablePrevious,
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => _shift(-1),
              ),
              Expanded(
                child: Text(
                  _monthTitle(context),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: l10n.monthTableNext,
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () => _shift(1),
              ),
            ],
          ),
          Expanded(
            child: days == null
                ? const Center(child: CircularProgressIndicator())
                : days.isEmpty
                ? Center(child: Text(l10n.monthTableNoPlace))
                : _monthView(context, days),
          ),
        ],
      ),
    );
  }

  Widget _monthView(BuildContext context, List<TimetableDay> days) {
    final l10n = l10nOf(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final double room = math.min(box.maxWidth, 640);
        // Large text gets the width it needs, and the table scrolls sideways.
        final double width = math.max(room, 330 * _textScale(context));
        final view = Stack(
          children: [
            SingleChildScrollView(
              key: const Key('month-scroll'),
              controller: _scroll,
              child: RepaintBoundary(key: _table, child: _sheet(context, days)),
            ),
            // The names of the times stay in view over the rows.
            ListenableBuilder(
              listenable: _scroll,
              builder: (context, heading) => _scroll.offsetOrZero > _headingTop
                  ? heading!
                  : const SizedBox.shrink(),
              child: ExcludeSemantics(
                child: Container(
                  key: const Key('month-pinned-heading'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  color: theme.colorScheme.surface,
                  child: _MonthTable(rows: [_heading(l10n, theme)]),
                ),
              ),
            ),
          ],
        );
        return Center(
          child: Scrollbar(
            controller: _sideways,
            // Shown at rest too: nothing else says there is more to the side.
            thumbVisibility: width > room,
            child: SingleChildScrollView(
              controller: _sideways,
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: width, height: box.maxHeight, child: view),
            ),
          ),
        );
      },
    );
  }

  /// Everything that is shared as a picture.
  Widget _sheet(BuildContext context, List<TimetableDay> days) {
    final l10n = l10nOf(context);
    final theme = Theme.of(context);
    final hijri = HijriConverter(offsetDays: _hijriOffset());
    final place = context.watch<PrayerTimesProvider>().locationLabel;
    final headers = timetableHeaders(l10n);
    final now = widget.clock();
    final today = DateTime(now.year, now.month, now.day);
    return Container(
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$place · ${_monthTitle(context)}',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          _MonthTable(
            key: _rows,
            rows: [
              _heading(l10n, theme),
              for (final day in days)
                _row(
                  [
                    context.digits(_dayLabel(day.date, hijri)),
                    for (final t in timetableTimes(day.times))
                      context.digits(t),
                  ],
                  names: headers,
                  today: DateUtils.isSameDay(day.date, today),
                  theme: theme,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(l10n.monthTableFootnote, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  static TableRow _heading(AppLocalizations l10n, ThemeData theme) => TableRow(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: theme.colorScheme.outline)),
    ),
    children: [
      for (final h in timetableHeaders(l10n))
        _MonthCell(h, style: theme.textTheme.labelLarge),
    ],
  );

  static TableRow _row(
    List<String> cells, {
    required List<String> names,
    required bool today,
    required ThemeData theme,
  }) {
    final scheme = theme.colorScheme;
    final style = theme.textTheme.bodyMedium?.copyWith(
      color: today ? scheme.onPrimary : scheme.onSurface,
      fontWeight: today ? FontWeight.w700 : null,
    );
    return TableRow(
      decoration: BoxDecoration(
        color: today ? scheme.primary : null,
        borderRadius: today ? AppRadius.controls : null,
        border: today
            ? null
            : Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      children: [
        for (final (i, cell) in cells.indexed)
          _MonthCell(
            cell,
            key: today && i == 0 ? const Key('month-today') : null,
            style: style,
            semanticLabel: '${names[i]} $cell',
          ),
      ],
    );
  }
}

double _textScale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14;

double _rowHeight(BuildContext context) =>
    math.max(40, 28 * _textScale(context));

/// A month's rows across the width they are given.
class _MonthTable extends StatelessWidget {
  const _MonthTable({super.key, required this.rows});

  final List<TableRow> rows;

  @override
  Widget build(BuildContext context) => Table(
    columnWidths: const {0: FlexColumnWidth(1.3)},
    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
    children: rows,
  );
}

class _MonthCell extends StatelessWidget {
  const _MonthCell(
    this.text, {
    super.key,
    required this.style,
    this.semanticLabel,
  });

  final String text;
  final TextStyle? style;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _rowHeight(context),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      // Large system text shrinks to the column instead of being cut.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, style: style, semanticsLabel: semanticLabel),
      ),
    ),
  );
}

extension on ScrollController {
  double get offsetOrZero => hasClients ? offset : 0;
}

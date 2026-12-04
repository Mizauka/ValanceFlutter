import '../../../i18n/domains/feelings_messages.dart';
import 'feeling_correlator.dart';

/// Builds a privacy-sanitized, structured 7-day Markdown prompt summarizing
/// subjective feelings + live pharmacological snapshots so users can paste it
/// into any external LLM (DeepSeek / ChatGPT / Gemini) with zero API key setup
/// or backend cost.
String buildWeeklyFeelingAnalysisPrompt({
  required FeelingAnalyticsSummary analytics,
  required FeelingsMessages msg,
  required double nowH,
  int windowDays = 7,
}) {
  final cutoffH = nowH - windowDays * 24.0;
  final recent = analytics.contexts
      .where((c) => c.entry.timeH >= cutoffH)
      .toList();

  final buf = StringBuffer()
    ..writeln(msg.promptHeader(windowDays))
    ..writeln();

  if (recent.isEmpty) {
    buf.writeln(msg.promptNoRecentData);
    return buf.toString();
  }

  // 1. High-level numeric summary
  var sumV = 0.0;
  var sumA = 0.0;
  var sumS = 0.0;
  final tagCounts = <String, int>{};
  for (final ctx in recent) {
    sumV += ctx.entry.valence;
    sumA += ctx.entry.arousal;
    sumS += ctx.entry.spread;
    for (final t in ctx.entry.tags) {
      tagCounts[t] = (tagCounts[t] ?? 0) + 1;
    }
  }
  final n = recent.length.toDouble();
  final topTags = tagCounts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  buf
    ..writeln(msg.promptSummaryHeading)
    ..writeln(
      '- ${msg.promptEntryCount(recent.length)} | '
      '${msg.valenceLabel}: ${_signed(sumV / n)} | '
      '${msg.arousalLabel}: ${_signed(sumA / n)} | '
      '${msg.spreadLabel}: ${((sumS / n) * 100).round()}%',
    );
  if (topTags.isNotEmpty) {
    final tagLine = topTags
        .take(6)
        .map((e) => '${msg.tagLabel(e.key)} (${e.value})')
        .join(', ');
    buf.writeln('- ${msg.promptTopTagsPrefix}$tagLine');
  }
  buf.writeln();

  // 2. Anonymized chronological timeline table (relative Day index + HH:mm)
  buf
    ..writeln(msg.promptTimelineHeading)
    ..writeln(msg.promptTableHeader)
    ..writeln('| --- | --- | --- | --- | --- | --- |');

  final anchorDay = DateTime.fromMillisecondsSinceEpoch(
    (recent.first.entry.timeH * 3600000.0).round(),
  );
  final anchorMidnight = DateTime(anchorDay.year, anchorDay.month, anchorDay.day);

  for (final ctx in recent) {
    final e = ctx.entry;
    final dt = e.timestamp;
    final dayIdx = dt.difference(anchorMidnight).inDays + 1;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final timeStr = 'D$dayIdx $hh:$mm';
    final tagsStr = e.tags.isEmpty
        ? '-'
        : e.tags.map(msg.tagLabel).join(', ');
    final subs = ctx.effectiveSubstances.where((s) => s.isActive).toList();
    final pkStr = subs.isEmpty
        ? msg.promptNoActiveDrugs
        : subs
              .map((s) {
                final concStr = s.concentration > 0 && s.unit.isNotEmpty
                    ? '${s.concentration.toStringAsFixed(1)} ${s.unit}'
                    : '';
                final phaseStr = s.phase != null ? s.phase!.name : 'active';
                final tolStr = s.toleranceFraction >= 0.1
                    ? ' tol:${(s.toleranceFraction * 100).round()}%'
                    : '';
                return '${s.drugName}($phaseStr${concStr.isNotEmpty ? ' $concStr' : ''}$tolStr)';
              })
              .join('; ');

    buf.writeln(
      '| $timeStr | ${_signed(e.valence)} | ${_signed(e.arousal)} | '
      '${(e.spread * 100).round()}% | $tagsStr | $pkStr |',
    );
  }
  buf.writeln();

  // 3. Phase-bucketed shifts (only buckets with >= 2 samples)
  final significantBuckets = analytics.phaseBuckets
      .where((b) => b.sampleCount >= 2)
      .take(8)
      .toList();
  if (significantBuckets.isNotEmpty) {
    buf.writeln(msg.promptPhaseShiftsHeading);
    for (final b in significantBuckets) {
      buf.writeln(
        '- ${b.drugName} [${msg.phaseLabel(b.phase)}] (n=${b.sampleCount}): '
        'ΔV ${_signed(b.deltaValence)}, ΔA ${_signed(b.deltaArousal)}, '
        '${msg.spreadLabel} ${(b.meanSpread * 100).round()}%',
      );
    }
    buf.writeln();
  }

  // 4. Guidance instructions for external LLM
  buf
    ..writeln(msg.promptQuestionHeading)
    ..writeln(msg.promptInstructions);

  return buf.toString();
}

String _signed(double v) =>
    v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);

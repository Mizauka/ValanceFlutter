import '../../../engine/index.dart';
import '../../../i18n/domains/feelings_messages.dart';
import 'feeling_correlator.dart';
import 'feeling_models.dart';

/// Builds a privacy-sanitized, structured 7-day Markdown prompt summarizing
/// subjective feelings + live pharmacological snapshots so users can paste it
/// into any external LLM (DeepSeek / ChatGPT / Gemini) with zero API key setup
/// or backend cost.
String buildWeeklyFeelingAnalysisPrompt({
  required FeelingAnalyticsSummary analytics,
  required FeelingsMessages msg,
  required double nowH,
  int windowDays = 7,
  List<ActiveDdiWarning> additionalDdiWarnings = const [],
  bool moodOnly = false,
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

  // 1. High-level numeric summary + metric legend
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
    )
    ..writeln('- ${msg.promptMetricLegend}');
  if (topTags.isNotEmpty) {
    final tagLine = topTags
        .take(6)
        .map((e) => '${msg.tagLabel(e.key)} (${e.value})')
        .join(', ');
    buf.writeln('- ${msg.promptTopTagsPrefix}$tagLine');
  }
  buf.writeln();

  final significantBuckets = moodOnly
      ? const <FeelingPhaseBucket>[]
      : analytics.phaseBuckets.where((b) => b.sampleCount >= 2).take(8).toList();
  final hasDrugContext =
      !moodOnly &&
      (recent.any((c) => c.effectiveSubstances.any((s) => s.isActive)) ||
          recent.any((c) => c.hasHighRiskDdi) ||
          additionalDdiWarnings.any((w) => _isCautionOrHigher(w.severity)) ||
          significantBuckets.isNotEmpty);

  // 2. Anonymized chronological timeline table (relative Day index + HH:mm)
  buf.writeln(msg.promptTimelineHeading);
  if (hasDrugContext) {
    buf
      ..writeln(msg.promptTableHeader)
      ..writeln('| --- | --- | --- | --- | --- | --- |');
  } else {
    buf
      ..writeln(msg.promptMoodTableHeader)
      ..writeln('| --- | --- | --- | --- | --- |');
  }

  final anchorDay = DateTime.fromMillisecondsSinceEpoch(
    (recent.first.entry.timeH * 3600000.0).round(),
  );
  final anchorMidnight = DateTime(anchorDay.year, anchorDay.month, anchorDay.day);

  final ddiById = <String, ActiveDdiWarning>{};
  var hasFrozenHighRiskDdi = false;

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
    if (hasDrugContext) {
      final subs = ctx.effectiveSubstances.where((s) => s.isActive).toList();
      final pkStr = subs.isEmpty
          ? msg.promptNoActiveDrugs
          : subs.map((s) => _formatSubstanceState(s, ctx, msg)).join('; ');

      buf.writeln(
        '| $timeStr | ${_signed(e.valence)} | ${_signed(e.arousal)} | '
        '${(e.spread * 100).round()}% | $tagsStr | $pkStr |',
      );
    } else {
      final cleanNote = e.note
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAll('|', '/')
          .trim();
      final noteClip = cleanNote.length > 48
          ? '${cleanNote.substring(0, 48)}…'
          : cleanNote;
      final detail = (tagsStr != '-' && noteClip.isNotEmpty)
          ? '$tagsStr · $noteClip'
          : (noteClip.isNotEmpty ? noteClip : tagsStr);
      buf.writeln(
        '| $timeStr | ${_signed(e.valence)} | ${_signed(e.arousal)} | '
        '${(e.spread * 100).round()}% | $detail |',
      );
    }

    if (hasDrugContext) {
      for (final w in ctx.liveSnapshot.activeDdiWarnings) {
        if (_isCautionOrHigher(w.severity)) {
          final existing = ddiById[w.id];
          if (existing == null || w.severity.index < existing.severity.index) {
            ddiById[w.id] = w;
          }
        }
      }
      if (ctx.hasHighRiskDdi) {
        hasFrozenHighRiskDdi = true;
      }
    }
  }
  buf.writeln();

  if (hasDrugContext) {
    for (final w in additionalDdiWarnings) {
      if (_isCautionOrHigher(w.severity)) {
        final existing = ddiById[w.id];
        if (existing == null || w.severity.index < existing.severity.index) {
          ddiById[w.id] = w;
        }
      }
    }
  }

  // Triggered DDI warnings (caution and above)
  final ddiWarnings = ddiById.values.toList()
    ..sort((a, b) {
      final sevCmp = a.severity.index.compareTo(b.severity.index);
      if (sevCmp != 0) return sevCmp;
      return a.drugAName.compareTo(b.drugAName);
    });
  if (hasDrugContext && (ddiWarnings.isNotEmpty || hasFrozenHighRiskDdi)) {
    buf.writeln(msg.promptDdiHeading);
    if (ddiWarnings.isNotEmpty) {
      for (final w in ddiWarnings) {
        final sev = msg.ddiSeverityLabel(w.severity);
        final summary = w.summaryForCode(msg.localeCode).trim();
        final drugList = w.participants.isNotEmpty
            ? w.participants.map((p) => p.drugName).join(' + ')
            : '${w.drugAName} + ${w.drugBName}';
        buf.writeln(
          '- [$sev] $drugList'
          '${summary.isNotEmpty ? ' — $summary' : ''}',
        );
      }
    } else {
      buf.writeln('- ${msg.promptDdiFallbackSummary}');
    }
    buf.writeln();
  }

  // 3. Phase-bucketed shifts (only buckets with >= 2 samples)
  final totalSampleCount = analytics.contexts.length;
  if (hasDrugContext && significantBuckets.isNotEmpty) {
    buf.writeln(msg.promptPhaseShiftsHeading);
    for (final b in significantBuckets) {
      final isResident =
          !b.hasBaselineDelta &&
          (b.sampleCount >= totalSampleCount || b.sampleCount >= recent.length);
      if (isResident) {
        buf.writeln(
          '- ${b.drugName} [${msg.phaseLabel(b.phase)}] (n=${b.sampleCount}): '
          'V ${_signed(b.meanValence)}, A ${_signed(b.meanArousal)}, '
          '${msg.spreadLabel} ${(b.meanSpread * 100).round()}% '
          '(${msg.promptResidentNoBaselineNote})',
        );
      } else {
        buf.writeln(
          '- ${b.drugName} [${msg.phaseLabel(b.phase)}] (n=${b.sampleCount}): '
          'ΔV ${_signed(b.deltaValence)}, ΔA ${_signed(b.deltaArousal)}, '
          '${msg.spreadLabel} ${(b.meanSpread * 100).round()}%',
        );
      }
    }
    buf.writeln();
  }

  // 4. Guidance instructions for external LLM
  buf
    ..writeln(msg.promptQuestionHeading)
    ..writeln(
      hasDrugContext ? msg.promptInstructions : msg.promptMoodInstructions,
    );

  return buf.toString();
}

String _formatSubstanceState(
  FrozenSubstanceState s,
  ResolvedFeelingContext ctx,
  FeelingsMessages msg,
) {
  final parts = <String>[];

  if (s.pdMode == PdMode.occupancy && s.intensity > 0.01) {
    parts.add(
      '${_targetOccupancyPrefix(s.targetGroup)}:${(s.intensity * 100).round()}%',
    );
  } else {
    parts.add(s.phase != null ? s.phase!.name : 'active');
    if (s.intensity > 0.01) {
      parts.add('eff:${(s.intensity * 100).round()}%');
    }
  }

  if (s.concentration > 1e-6 && s.unit.isNotEmpty) {
    parts.add(formatConcentration(s.concentration, s.unit));
  }

  if (ctx.usedLiveEngine) {
    final load = ctx.liveSnapshot.doseLoadFor(s.drugId);
    if (load != null) {
      parts.add(
        '24h:${formatDoseAmount(load.totalInTierUnit)}${load.tierUnit}/'
        '${msg.doseTierLabel(load.evaluation.tier)}',
      );
    }
  } else if (ctx.entry.frozenSnapshot?.dangerDoseDrugIds.contains(s.drugId) ==
      true) {
    parts.add(msg.doseTierLabel(DoseSeverityTier.danger));
  }

  if (s.toleranceFraction >= 0.1) {
    parts.add('tol:${(s.toleranceFraction * 100).round()}%');
  }

  return '${s.drugName}(${parts.join(' ')})';
}

String _targetOccupancyPrefix(PdTargetGroup? group) => switch (group) {
  PdTargetGroup.sert => 'SERT',
  PdTargetGroup.d2 => 'D2',
  PdTargetGroup.gabaBzd => 'GABA',
  PdTargetGroup.nmda => 'NMDA',
  PdTargetGroup.ht2a => '5-HT2A',
  PdTargetGroup.opioid => 'MOR',
  PdTargetGroup.stimulant => 'DAT/NET',
  PdTargetGroup.moodStabilizer || PdTargetGroup.individual || null => 'occ',
};

bool _isCautionOrHigher(DdiSeverity severity) =>
    severity == DdiSeverity.danger ||
    severity == DdiSeverity.unsafe ||
    severity == DdiSeverity.caution;

String _signed(double v) =>
    v >= 0 ? '+${v.toStringAsFixed(2)}' : v.toStringAsFixed(2);

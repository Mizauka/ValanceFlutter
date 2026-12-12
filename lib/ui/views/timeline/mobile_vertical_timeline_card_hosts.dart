part of 'mobile_vertical_timeline_home.dart';

/// Per-card isolated reactive container driving GPU-composited motion via an
/// exact analytical critically damped 2nd-order spring (`zeta = 1.0`).
///
/// Key performance & kinematics guarantees:
/// - **Zero `RenderStack.performLayout()` on scroll or spring ticks**: the
///   outer `Positioned` stays fixed at `baseCanvasTopY`; all vertical motion
///   flows through `_translateYNotifier` -> `Transform.translate` wrapping a
///   `RepaintBoundary` around `TimelineSessionCard`.
/// - **Zero `setState()` during 120Hz spring glide**: card textures slide
///   purely on the GPU; `TimelineSessionCard` only rebuilds when `isDocked`
///   flips or while docked when `viewingEpochH` advances by `>= 0.015h`.
/// - **Zero repaint cascade**: `VerticalTimelinePainter` and sibling cards
///   NEVER repaint while this card glides.
/// - **Independent asynchronous tempo**: each dock slot uses a slightly
///   staggered natural frequency (`omega`) and preserves spring velocity across
///   mid-air scroll direction reversals.
class _ReactiveSessionCard extends StatefulWidget {
  const _ReactiveSessionCard({
    required this.session,
    required this.baseCanvasTopY,
    required this.canvasTopEpochH,
    required this.isOffCanvasPlaceholder,
    required this.frameListenable,
    required this.initialSnapshot,
    required this.ctrl,
    required this.pkPdCache,
    required this.mode,
    required this.tl,
    required this.loc,
    required this.sessionColors,
    required this.animateEntry,
    required this.isMotionEnabled,
    required this.onLiveLinkChanged,
    this.onExitComplete,
  });

  final TimelineSessionGroup session;
  final double baseCanvasTopY;
  final double canvasTopEpochH;
  final bool isOffCanvasPlaceholder;
  final ValueListenable<_TimelineFrameSnapshot> frameListenable;
  final _TimelineFrameSnapshot initialSnapshot;
  final ValenceAppController ctrl;
  final TimelinePkPdCache pkPdCache;
  final TimelineTrackMode mode;
  final TimelineHomeMessages tl;
  final VlLocale loc;
  final List<Color> sessionColors;
  final bool animateEntry;
  final bool Function() isMotionEnabled;
  final void Function(
    String sessionId,
    TimelineLiveLinkState? state, {
    bool fromDispose,
  })
  onLiveLinkChanged;
  final ValueChanged<String>? onExitComplete;

  @override
  State<_ReactiveSessionCard> createState() => _ReactiveSessionCardState();
}

class _ReactiveSessionCardState extends State<_ReactiveSessionCard>
    with SingleTickerProviderStateMixin {
  /// Gentle exit spring frequency + opacity fade when an old docked card
  /// expires or is superseded while scrolling forward (~500ms unhurried exit).
  static const double _exitOmega = 6.2;
  static const double _exitOpacityDecayRate = 4.2;

  final ValueNotifier<({double dy, double opacity})> _motionNotifier =
      ValueNotifier<({double dy, double opacity})>((dy: 0.0, opacity: 1.0));

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  double _errY = 0.0;
  double _velY = 0.0;
  double _opacity = 1.0;

  bool _isExiting = false;
  double _exitVisualVpY = 0.0;
  double _exitTargetVpY = 0.0;
  double _exitVelY = 0.0;

  bool _isDocked = false;
  bool _isLiveActive = false;
  int _dockIndex = 0;
  double _estimatedHeight = 64.5;
  TimelineDoseCardDensity _density = TimelineDoseCardDensity.full;
  double _readoutEpochH = 0.0;
  String? _dockedStatusLabel;

  double _lastScrollOffset = 0.0;
  double _lastTopEpochH = 0.0;
  double _lastPxPerHour = 0.0;
  double _lastTargetVpY = 0.0;
  double _lastTargetCanvasY = 0.0;
  bool _reportingLiveLink = false;

  double get _attachOffset =>
      math.min(_doseAttachOffsetY, _estimatedHeight * 0.48);

  /// Slightly distinct calm frequency per dock slot (~320ms silky glide).
  double get _omega => (10.5 - _dockIndex * 0.7).clamp(8.0, 11.0);

  String _formatDockedLabel(_TimelineFrameSnapshot snap) => snap.alignedWithNow
      ? widget.tl.dockedNowTag
      : widget.tl.dockedLiveTag(
          formatCompactDateTimeFromHours(snap.viewingEpochH),
        );

  ({
    bool isDocked,
    bool isLiveActive,
    int dockIndex,
    double estH,
    TimelineDoseCardDensity density,
    double targetVpY,
    double targetCanvasY,
  })
  _resolveTarget(_TimelineFrameSnapshot snap) {
    final d = snap.dockedById[widget.session.id];
    final isLive = snap.liveActiveSessionIds.contains(widget.session.id);
    final estH =
        d?.estimatedHeight ??
        TimelineSessionCard.estimateHeight(widget.session.doses.length);
    if (d != null) {
      return (
        isDocked: true,
        isLiveActive: true,
        dockIndex: snap.dockedIndexById[widget.session.id] ?? 0,
        estH: estH,
        density: d.density,
        targetVpY: d.topY,
        targetCanvasY: snap.scrollOffset + d.topY,
      );
    }
    if (widget.isOffCanvasPlaceholder) {
      final offVpY = snap.topAvoidY - estH - 12.0;
      return (
        isDocked: false,
        isLiveActive: isLive,
        dockIndex: 0,
        estH: estH,
        density: TimelineDoseCardDensity.full,
        targetVpY: offVpY,
        targetCanvasY: snap.scrollOffset + offVpY,
      );
    }
    // Account for 1-frame auto-extend topEpochH shift before parent rebuilds
    // `baseCanvasTopY` so homed cards stay pixel-locked with 0 flash.
    final axisShiftPx =
        (widget.canvasTopEpochH - snap.topEpochH) * snap.pxPerHour;
    final effectiveCanvasY = widget.baseCanvasTopY + axisShiftPx;
    return (
      isDocked: false,
      isLiveActive: isLive,
      dockIndex: 0,
      estH: estH,
      density: TimelineDoseCardDensity.full,
      targetVpY: effectiveCanvasY - snap.scrollOffset,
      targetCanvasY: effectiveCanvasY,
    );
  }

  @override
  void initState() {
    super.initState();
    final snap = widget.initialSnapshot;
    final target = _resolveTarget(snap);
    _isDocked = target.isDocked;
    _isLiveActive = target.isLiveActive;
    _dockIndex = target.dockIndex;
    _estimatedHeight = target.estH;
    _density = target.density;
    _readoutEpochH = snap.viewingEpochH;
    _dockedStatusLabel = target.isDocked ? _formatDockedLabel(snap) : null;
    _lastScrollOffset = snap.scrollOffset;
    _lastTopEpochH = snap.topEpochH;
    _lastPxPerHour = snap.pxPerHour;
    _lastTargetVpY = target.targetVpY;
    _lastTargetCanvasY = target.targetCanvasY;

    if (widget.animateEntry && target.isDocked) {
      _errY = -(target.estH + 14.0);
      _velY = 0.0;
      _opacity = 0.0;
      _motionNotifier.value = (
        dy: (target.targetCanvasY + _errY) - widget.baseCanvasTopY,
        opacity: _opacity,
      );
      _ensureTickerRunning();
      _emitLiveLink(target.targetVpY + _errY);
    } else {
      _motionNotifier.value = (
        dy: target.targetCanvasY - widget.baseCanvasTopY,
        opacity: 1.0,
      );
    }

    widget.frameListenable.addListener(_onFrameChanged);
  }

  void _ensureTickerRunning() {
    if (_ticker != null) {
      if (!_ticker!.isActive) {
        _lastTick = Duration.zero;
        _ticker!.start();
      }
      return;
    }
    _lastTick = Duration.zero;
    _ticker = createTicker(_onTick)..start();
  }

  void _stopTicker() {
    _ticker?.stop();
    _lastTick = Duration.zero;
  }

  void _emitLiveLink(double visualVpY) {
    _reportingLiveLink = true;
    widget.onLiveLinkChanged(widget.session.id, (
      attachVpY: visualVpY + _attachOffset,
      anchorEpochH: widget.session.anchorEpochH,
      colors: widget.sessionColors,
    ));
  }

  void _clearLiveLink({bool fromDispose = false}) {
    if (!_reportingLiveLink && !fromDispose) return;
    _reportingLiveLink = false;
    widget.onLiveLinkChanged(
      widget.session.id,
      null,
      fromDispose: fromDispose,
    );
  }

  void _onFrameChanged() {
    if (!mounted) return;
    final snap = widget.frameListenable.value;
    if (snap.pxPerHour <= 0) return;

    final target = _resolveTarget(snap);
    final axisRemapped =
        (snap.topEpochH - _lastTopEpochH).abs() > 1e-4 ||
        (snap.pxPerHour - _lastPxPerHour).abs() > 0.05;
    final stateFlipped = target.isDocked != _isDocked;
    final liveFlipped = target.isLiveActive != _isLiveActive;
    final densityChanged = target.density != _density;

    if (axisRemapped || !widget.isMotionEnabled()) {
      final wasExitingOffCanvas = _isExiting && widget.isOffCanvasPlaceholder;
      _isExiting = false;
      _exitVelY = 0.0;
      _opacity = 1.0;
      _lastScrollOffset = snap.scrollOffset;
      _lastTopEpochH = snap.topEpochH;
      _lastPxPerHour = snap.pxPerHour;
      _lastTargetVpY = target.targetVpY;
      _lastTargetCanvasY = target.targetCanvasY;
      _estimatedHeight = target.estH;
      _dockIndex = target.dockIndex;
      if (!widget.isMotionEnabled()) {
        _errY = 0.0;
        _velY = 0.0;
        _stopTicker();
        _clearLiveLink();
      }
      _motionNotifier.value = (
        dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
        opacity: _opacity,
      );
      if (wasExitingOffCanvas && !target.isDocked) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onExitComplete?.call(widget.session.id);
        });
      }
    } else {
      final exitTopVpY = snap.topAvoidY - target.estH - 12.0;
      final isFarAboveViewport =
          widget.isOffCanvasPlaceholder ||
          target.targetVpY < snap.topAvoidY - target.estH * 0.5;
      final startUpwardExit = _isDocked && !target.isDocked && isFarAboveViewport;

      _lastScrollOffset = snap.scrollOffset;
      _lastTopEpochH = snap.topEpochH;
      _lastPxPerHour = snap.pxPerHour;

      if (startUpwardExit) {
        // Gentle unhurried upward exit when scrolling down expires or
        // supersedes an old docked card (zero frame-1 teleport!).
        final oldVisualVpY = _isExiting
            ? _exitVisualVpY
            : (_lastTargetVpY + _errY);
        _isExiting = true;
        _exitVisualVpY = oldVisualVpY;
        _exitTargetVpY = exitTopVpY;
        _exitVelY = _velY.clamp(-200.0, 200.0);
        _errY = 0.0;
        _velY = 0.0;
        _lastTargetVpY = target.targetVpY;
        _lastTargetCanvasY = target.targetCanvasY;
        _estimatedHeight = target.estH;
        _dockIndex = target.dockIndex;
        _clearLiveLink();
        _motionNotifier.value = (
          dy: (snap.scrollOffset + _exitVisualVpY) - widget.baseCanvasTopY,
          opacity: _opacity.clamp(0.0, 1.0),
        );
        _ensureTickerRunning();
      } else if (_isExiting && !target.isDocked) {
        _lastTargetVpY = target.targetVpY;
        _lastTargetCanvasY = target.targetCanvasY;
        _estimatedHeight = target.estH;
        _dockIndex = target.dockIndex;
        if (!isFarAboveViewport) {
          // User reversed scroll quickly enough that this canvas card came back
          // into the visible lane -> smoothly cancel exit & rejoin canvas!
          _isExiting = false;
          _errY = (_exitVisualVpY - target.targetVpY).clamp(-400.0, 400.0);
          _velY = _exitVelY;
          _exitVelY = 0.0;
          _motionNotifier.value = (
            dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
            opacity: _opacity.clamp(0.0, 1.0),
          );
          _ensureTickerRunning();
        } else {
          // Stay viewport-locked at gentle exit trajectory regardless of scroll speed.
          _exitTargetVpY = exitTopVpY;
          _motionNotifier.value = (
            dy: (snap.scrollOffset + _exitVisualVpY) - widget.baseCanvasTopY,
            opacity: _opacity.clamp(0.0, 1.0),
          );
          _ensureTickerRunning();
        }
      } else {
        final oldVisualVpY = _isExiting
            ? _exitVisualVpY
            : (_lastTargetVpY + _errY);
        if (_isExiting) {
          // Re-entered docked state mid-exit -> smoothly glide back in!
          _isExiting = false;
          _velY = _exitVelY;
          _exitVelY = 0.0;
        }
        final slotDelta = target.targetVpY - _lastTargetVpY;
        final discreteShift =
            stateFlipped || (target.isDocked && slotDelta.abs() > 0.5);

        if (discreteShift) {
          final nextErr = (oldVisualVpY - target.targetVpY).clamp(
            -600.0,
            600.0,
          );
          if (nextErr.abs() > 0.5) {
            _errY = nextErr;
          }
        }

        _lastTargetVpY = target.targetVpY;
        _lastTargetCanvasY = target.targetCanvasY;
        _estimatedHeight = target.estH;
        _dockIndex = target.dockIndex;

        _motionNotifier.value = (
          dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
          opacity: _opacity.clamp(0.0, 1.0),
        );

        if (_errY.abs() > 0.35 ||
            _velY.abs() > 5.0 ||
            (1.0 - _opacity).abs() > 0.015) {
          _ensureTickerRunning();
          if (_errY.abs() > 0.35 || _velY.abs() > 5.0) {
            _emitLiveLink(_lastTargetVpY + _errY);
          }
        } else {
          _errY = 0.0;
          _velY = 0.0;
          _opacity = 1.0;
          _stopTicker();
          _clearLiveLink();
        }
      }
    }

    // Rebuild TimelineSessionCard ONLY when docked/live/density flips or while
    // actively tracking the Viewing Axis when time moves meaningfully (~1 min).
    if (stateFlipped || liveFlipped || densityChanged) {
      _isDocked = target.isDocked;
      _isLiveActive = target.isLiveActive;
      _density = target.density;
      _readoutEpochH = snap.viewingEpochH;
      _dockedStatusLabel = target.isDocked ? _formatDockedLabel(snap) : null;
      setState(() {});
    } else if (_isDocked || _isLiveActive) {
      final nextLabel = _isDocked ? _formatDockedLabel(snap) : null;
      if ((snap.viewingEpochH - _readoutEpochH).abs() >= 0.015 ||
          nextLabel != _dockedStatusLabel) {
        _readoutEpochH = snap.viewingEpochH;
        _dockedStatusLabel = nextLabel;
        setState(() {});
      }
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    if (_isExiting) {
      final err = _exitVisualVpY - _exitTargetVpY;
      final decay = math.exp(-_exitOmega * dt);
      final c = _exitVelY + _exitOmega * err;
      final nextErr = decay * (err + c * dt);
      final nextVel = decay * (_exitVelY - _exitOmega * c * dt);
      _exitVisualVpY = _exitTargetVpY + nextErr;
      _exitVelY = nextVel;
      _opacity = _opacity * math.exp(-_exitOpacityDecayRate * dt);

      final posDone = nextErr.abs() < 1.0 && nextVel.abs() < 6.0;
      final fadeDone = _opacity < 0.025;
      if (posDone && fadeDone) {
        _isExiting = false;
        _exitVelY = 0.0;
        _errY = 0.0;
        _velY = 0.0;
        _stopTicker();
        if (widget.isOffCanvasPlaceholder) {
          _opacity = 0.0;
          _motionNotifier.value = (
            dy: (_lastScrollOffset + _exitTargetVpY) - widget.baseCanvasTopY,
            opacity: 0.0,
          );
          widget.onExitComplete?.call(widget.session.id);
        } else {
          // Card's true canvas slot is already off-screen above the clip rect.
          _opacity = 1.0;
          _motionNotifier.value = (
            dy: _lastTargetCanvasY - widget.baseCanvasTopY,
            opacity: 1.0,
          );
        }
      } else {
        _motionNotifier.value = (
          dy: (_lastScrollOffset + _exitVisualVpY) - widget.baseCanvasTopY,
          opacity: _opacity.clamp(0.0, 1.0),
        );
      }
      return;
    }

    // Exact closed-form analytical solution for critically damped 2nd-order
    // spring (zeta = 1.0): unconditionally stable for any frame delta, with
    // natural ease-in / ease-out, zero overshoot, and smooth velocity handover.
    final omega = _omega;
    final decay = math.exp(-omega * dt);
    final c = _velY + omega * _errY;
    final nextErr = decay * (_errY + c * dt);
    final nextVel = decay * (_velY - omega * c * dt);
    final nextOpacity = _opacity < 1.0
        ? (1.0 - (1.0 - _opacity) * math.exp(-12.0 * dt))
        : 1.0;

    final posDone = nextErr.abs() < 0.3 && nextVel.abs() < 4.0;
    final fadeDone = (1.0 - nextOpacity).abs() < 0.015;
    if (posDone && fadeDone) {
      _errY = 0.0;
      _velY = 0.0;
      _opacity = 1.0;
      _stopTicker();
      _motionNotifier.value = (
        dy: _lastTargetCanvasY - widget.baseCanvasTopY,
        opacity: 1.0,
      );
      _clearLiveLink();
    } else {
      _errY = posDone ? 0.0 : nextErr;
      _velY = posDone ? 0.0 : nextVel;
      _opacity = fadeDone ? 1.0 : nextOpacity;
      _motionNotifier.value = (
        dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
        opacity: _opacity.clamp(0.0, 1.0),
      );
      if (!posDone) {
        _emitLiveLink(_lastTargetVpY + _errY);
      } else {
        _clearLiveLink();
      }
    }
  }

  @override
  void didUpdateWidget(covariant _ReactiveSessionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.frameListenable, widget.frameListenable)) {
      oldWidget.frameListenable.removeListener(_onFrameChanged);
      widget.frameListenable.addListener(_onFrameChanged);
    }

    final snap = widget.frameListenable.value.pxPerHour > 0
        ? widget.frameListenable.value
        : widget.initialSnapshot;
    final target = _resolveTarget(snap);
    final axisChanged =
        (widget.canvasTopEpochH - oldWidget.canvasTopEpochH).abs() > 1e-4 ||
        (snap.pxPerHour - _lastPxPerHour).abs() > 0.05;

    if (!axisChanged &&
        !_isExiting &&
        (widget.baseCanvasTopY - oldWidget.baseCanvasTopY).abs() > 0.5 &&
        !target.isDocked &&
        widget.isMotionEnabled()) {
      final oldVisualCanvasY =
          oldWidget.baseCanvasTopY + _motionNotifier.value.dy;
      final delta = (oldVisualCanvasY - target.targetCanvasY).clamp(
        -400.0,
        400.0,
      );
      if (delta.abs() > 1.0) {
        _errY = delta;
        _ensureTickerRunning();
      }
    }

    _lastScrollOffset = snap.scrollOffset;
    _lastTopEpochH = snap.topEpochH;
    _lastPxPerHour = snap.pxPerHour;
    _lastTargetVpY = target.targetVpY;
    _lastTargetCanvasY = target.targetCanvasY;
    _estimatedHeight = target.estH;
    _dockIndex = target.dockIndex;
    _isDocked = target.isDocked;
    _isLiveActive = target.isLiveActive;
    _density = target.density;
    if (_isDocked || _isLiveActive) {
      _readoutEpochH = snap.viewingEpochH;
      _dockedStatusLabel = _isDocked ? _formatDockedLabel(snap) : null;
    } else {
      _dockedStatusLabel = null;
    }

    if (_isExiting && !target.isDocked) {
      _motionNotifier.value = (
        dy: (_lastScrollOffset + _exitVisualVpY) - widget.baseCanvasTopY,
        opacity: _opacity.clamp(0.0, 1.0),
      );
    } else {
      _isExiting = false;
      _motionNotifier.value = (
        dy: (_lastTargetCanvasY + _errY) - widget.baseCanvasTopY,
        opacity: _opacity.clamp(0.0, 1.0),
      );
    }
  }

  @override
  void dispose() {
    widget.frameListenable.removeListener(_onFrameChanged);
    _clearLiveLink(fromDispose: true);
    _ticker?.dispose();
    _motionNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<({double dy, double opacity})>(
      valueListenable: _motionNotifier,
      builder: (context, m, child) {
        Widget result = Transform.translate(
          offset: Offset(0, m.dy),
          child: child,
        );
        if (m.opacity < 0.999) {
          result = IgnorePointer(
            ignoring: _isExiting || m.opacity < 0.5,
            child: Opacity(opacity: m.opacity.clamp(0.0, 1.0), child: result),
          );
        }
        return result;
      },
      child: RepaintBoundary(
        key: ValueKey('tl-card-${widget.session.id}'),
        child: TimelineSessionCard(
          ctrl: widget.ctrl,
          session: widget.session,
          mode: widget.mode,
          evalEpochH: (_isDocked || _isLiveActive)
              ? _readoutEpochH
              : widget.session.anchorEpochH,
          isDocked: _isDocked,
          dockedStatusLabel: _isDocked ? _dockedStatusLabel : null,
          density: _isDocked ? _density : TimelineDoseCardDensity.full,
          pkPdCache: widget.pkPdCache,
          onTapDose: (_) => widget.ctrl.workbench.openDayDetail(
            widget.session.dayDate,
            widget.loc,
          ),
          onOpenDayDetail: () => widget.ctrl.workbench.openDayDetail(
            widget.session.dayDate,
            widget.loc,
          ),
        ),
      ),
    );
  }
}

/// Per-card GPU-composited independent spring wrapper for right-lane feeling
/// cards: incurs **0 rebuilds during 120Hz scrolling**, smoothly eases in when
/// a new feeling is inserted, and independently springs any sibling feeling
/// that shifts within the right lane — with zero canvas repaints and zero
/// coupling to left-lane dose cards.
class _IndependentCanvasCard extends StatefulWidget {
  const _IndependentCanvasCard({
    required this.canvasTopY,
    required this.topEpochH,
    required this.pxPerHour,
    required this.animateEntry,
    required this.child,
  });

  final double canvasTopY;
  final double topEpochH;
  final double pxPerHour;
  final bool animateEntry;
  final Widget child;

  @override
  State<_IndependentCanvasCard> createState() => _IndependentCanvasCardState();
}

class _IndependentCanvasCardState extends State<_IndependentCanvasCard>
    with SingleTickerProviderStateMixin {
  static const double _omega = 18.0;

  final ValueNotifier<({double dy, double opacity})> _motionNotifier =
      ValueNotifier<({double dy, double opacity})>((dy: 0.0, opacity: 1.0));

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  double _errY = 0.0;
  double _velY = 0.0;
  double _opacity = 1.0;

  @override
  void initState() {
    super.initState();
    if (widget.animateEntry) {
      _errY = 12.0;
      _velY = 0.0;
      _opacity = 0.0;
      _motionNotifier.value = (dy: _errY, opacity: _opacity);
      _ensureTickerRunning();
    }
  }

  void _ensureTickerRunning() {
    if (_ticker != null) {
      if (!_ticker!.isActive) {
        _lastTick = Duration.zero;
        _ticker!.start();
      }
      return;
    }
    _lastTick = Duration.zero;
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    final decay = math.exp(-_omega * dt);
    final c = _velY + _omega * _errY;
    final nextErr = decay * (_errY + c * dt);
    final nextVel = decay * (_velY - _omega * c * dt);
    final nextOpacity = 1.0 - (1.0 - _opacity) * math.exp(-16.0 * dt);

    final offsetDone = nextErr.abs() < 0.3 && nextVel.abs() < 4.0;
    final opacityDone = (1.0 - nextOpacity).abs() < 0.015;
    if (offsetDone && opacityDone) {
      _errY = 0.0;
      _velY = 0.0;
      _opacity = 1.0;
      _ticker?.stop();
      _lastTick = Duration.zero;
    } else {
      _errY = offsetDone ? 0.0 : nextErr;
      _velY = offsetDone ? 0.0 : nextVel;
      _opacity = opacityDone ? 1.0 : nextOpacity;
    }

    _motionNotifier.value = (dy: _errY, opacity: _opacity);
  }

  @override
  void didUpdateWidget(covariant _IndependentCanvasCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final axisUnchanged =
        (widget.topEpochH - oldWidget.topEpochH).abs() < 1e-4 &&
        (widget.pxPerHour - oldWidget.pxPerHour).abs() < 0.05;
    if (!axisUnchanged) {
      return;
    }
    final oldVisualY = oldWidget.canvasTopY + _errY;
    final delta = oldVisualY - widget.canvasTopY;
    if (delta.abs() > 1.0) {
      _errY = delta.clamp(-300.0, 300.0);
      _motionNotifier.value = (dy: _errY, opacity: _opacity);
      _ensureTickerRunning();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _motionNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<({double dy, double opacity})>(
      valueListenable: _motionNotifier,
      builder: (context, m, child) {
        var result = child!;
        if (m.dy != 0.0) {
          result = Transform.translate(offset: Offset(0, m.dy), child: result);
        }
        if (m.opacity < 1.0) {
          result = Opacity(opacity: m.opacity.clamp(0.0, 1.0), child: result);
        }
        return result;
      },
      child: widget.child,
    );
  }
}

/// Zero-rebuild GPU scissor clipper for the right dose lane so scrolling homed
/// dose cards cleanly avoid overlapping the translucent top floating Status
/// Watch and bottom Tolerance / Stats cards.
class _DoseLaneSafeZoneClipper extends CustomClipper<Rect> {
  _DoseLaneSafeZoneClipper({
    required this.frameListenable,
    required this.fallbackScrollOffset,
    required this.topAvoidY,
    required this.bottomAvoidY,
    required this.clipTop,
    required this.clipBottom,
  }) : super(reclip: frameListenable);

  final ValueListenable<_TimelineFrameSnapshot> frameListenable;
  final double fallbackScrollOffset;
  final double topAvoidY;
  final double bottomAvoidY;
  final bool clipTop;
  final bool clipBottom;

  @override
  Rect getClip(Size size) {
    if (!clipTop && !clipBottom) {
      return Rect.fromLTRB(0.0, 0.0, size.width, size.height);
    }
    final snap = frameListenable.value;
    final scroll = snap.pxPerHour > 0 ? snap.scrollOffset : fallbackScrollOffset;
    final top = clipTop ? math.max(0.0, scroll + topAvoidY - 2.0) : 0.0;
    final bottom = clipBottom
        ? math.min(size.height, math.max(top, scroll + bottomAvoidY + 2.0))
        : size.height;
    return Rect.fromLTRB(0.0, top, size.width, bottom);
  }

  @override
  bool shouldReclip(covariant _DoseLaneSafeZoneClipper oldClipper) =>
      oldClipper.topAvoidY != topAvoidY ||
      oldClipper.bottomAvoidY != bottomAvoidY ||
      oldClipper.clipTop != clipTop ||
      oldClipper.clipBottom != clipBottom ||
      oldClipper.fallbackScrollOffset != fallbackScrollOffset ||
      !identical(oldClipper.frameListenable, frameListenable);
}

class _ScrubReadoutBanner extends StatelessWidget {
  const _ScrubReadoutBanner({required this.epochH, required this.tracks});

  final double epochH;
  final List<VerticalCurveTrack> tracks;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    final timeStr = formatCompactDateTimeFromHours(epochH);
    final active = [
      for (final tr in tracks)
        if (tr.normAt(epochH) > 0.01) tr,
    ];

    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: t.bgElevated.withValues(alpha: 0.96),
          border: Border.all(color: t.secondary.base),
        ),
        child: Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              timeStr,
              style: TextStyle(
                color: t.secondary.text,
                fontSize: scale.fontXs,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            for (final tr in active.take(4))
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: tr.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${tr.label} ${(tr.normAt(epochH) * 100).round()}%',
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: scale.fontXs,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

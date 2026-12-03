import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// 2D Skyline Masonry / Waterfall grid supporting heterogeneous card column
/// spans (`1/3`, `1/2`, `2/3`, `full`). Each card is measured at its exact span
/// width and tucked cleanly into the lowest available contiguous column slot,
/// eliminating vertical voids between cards of different heights.
class MasonrySpanGrid extends MultiChildRenderObjectWidget {
  const MasonrySpanGrid({
    super.key,
    required this.totalCols,
    required this.mainAxisSpacing,
    required this.crossAxisSpacing,
    required super.children,
  });

  final int totalCols;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderMasonrySpanGrid(
        math.max(1, totalCols),
        mainAxisSpacing,
        crossAxisSpacing,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderMasonrySpanGrid renderObject,
  ) {
    renderObject
      ..totalCols = totalCols
      ..mainAxisSpacing = mainAxisSpacing
      ..crossAxisSpacing = crossAxisSpacing;
  }
}

class MasonrySpanParentData extends ContainerBoxParentData<RenderBox> {
  int colSpan = 1;
}

class MasonrySpanItem extends ParentDataWidget<MasonrySpanParentData> {
  const MasonrySpanItem({
    super.key,
    required this.colSpan,
    required super.child,
  });

  final int colSpan;

  @override
  void applyParentData(RenderObject renderObject) {
    final pd = renderObject.parentData! as MasonrySpanParentData;
    if (pd.colSpan != colSpan) {
      pd.colSpan = colSpan;
      final parent = renderObject.parent;
      if (parent is RenderObject) parent.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => MasonrySpanGrid;
}

class RenderMasonrySpanGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, MasonrySpanParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, MasonrySpanParentData> {
  RenderMasonrySpanGrid(
    this._totalCols,
    this._mainAxisSpacing,
    this._crossAxisSpacing,
  );

  int _totalCols;
  double _mainAxisSpacing;
  double _crossAxisSpacing;

  int get totalCols => _totalCols;
  set totalCols(int value) {
    final next = math.max(1, value);
    if (_totalCols == next) return;
    _totalCols = next;
    markNeedsLayout();
  }

  double get mainAxisSpacing => _mainAxisSpacing;
  set mainAxisSpacing(double value) {
    if (_mainAxisSpacing == value) return;
    _mainAxisSpacing = value;
    markNeedsLayout();
  }

  double get crossAxisSpacing => _crossAxisSpacing;
  set crossAxisSpacing(double value) {
    if (_crossAxisSpacing == value) return;
    _crossAxisSpacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! MasonrySpanParentData) {
      child.parentData = MasonrySpanParentData();
    }
  }

  double _computeSkylineHeight(
    double maxW,
    double Function(RenderBox child, double childW) measureHeight, {
    bool placeChildren = false,
  }) {
    final cols = math.max(1, _totalCols);
    final colW = math.max(
      1.0,
      (maxW - _crossAxisSpacing * (cols - 1)) / cols,
    );
    final colHeights = List<double>.filled(cols, 0.0);

    var child = firstChild;
    while (child != null) {
      final pd = child.parentData! as MasonrySpanParentData;
      final span = pd.colSpan.clamp(1, cols);
      final childW = span * colW + (span - 1) * _crossAxisSpacing;
      final childH = measureHeight(child, childW);

      var bestCol = 0;
      var bestTop = double.infinity;
      for (var c = 0; c <= cols - span; c++) {
        var slotTop = 0.0;
        for (var k = c; k < c + span; k++) {
          if (colHeights[k] > slotTop) slotTop = colHeights[k];
        }
        if (slotTop < bestTop - 0.5) {
          bestTop = slotTop;
          bestCol = c;
        }
      }

      final x = bestCol * (colW + _crossAxisSpacing);
      final y = bestTop > 0.0 ? bestTop + _mainAxisSpacing : 0.0;
      if (placeChildren) {
        pd.offset = Offset(x, y);
      }
      final nextBottom = y + childH;
      for (var k = bestCol; k < bestCol + span; k++) {
        colHeights[k] = nextBottom;
      }
      child = pd.nextSibling;
    }

    var totalH = 0.0;
    for (final h in colHeights) {
      if (h > totalH) totalH = h;
    }
    return totalH;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
    final totalH = _computeSkylineHeight(
      maxW,
      (child, childW) =>
          child.getDryLayout(BoxConstraints.tightFor(width: childW)).height,
    );
    return constraints.constrain(Size(maxW, totalH));
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    if (!width.isFinite) return 0.0;
    return _computeSkylineHeight(
      width,
      (child, childW) => child.getMinIntrinsicHeight(childW),
    );
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    if (!width.isFinite) return 0.0;
    return _computeSkylineHeight(
      width,
      (child, childW) => child.getMaxIntrinsicHeight(childW),
    );
  }

  @override
  void performLayout() {
    final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 600.0;
    final totalH = _computeSkylineHeight(
      maxW,
      (child, childW) {
        child.layout(
          BoxConstraints.tightFor(width: childW),
          parentUsesSize: true,
        );
        return child.size.height;
      },
      placeChildren: true,
    );
    size = constraints.constrain(Size(maxW, totalH));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}


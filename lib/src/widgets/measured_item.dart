import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A widget that measures its child after layout and reports the height.
///
/// Used internally by [ReaderView] to get Tier 3 (ground truth) heights.
/// The measurement happens in a post-frame callback, so it doesn't
/// affect the build phase.
class MeasuredItem extends SingleChildRenderObjectWidget {
  /// Called after layout with the measured height.
  final ValueChanged<double> onMeasured;

  /// The global item index (for tracking which item was measured).
  final int itemIndex;

  /// What the height is reported to; [ReaderView] passes its controller.
  ///
  /// A height is normally reported only when it changes. When this target
  /// or [itemIndex] changes, the item reports again even at the same
  /// height: a newly attached controller starts from estimates, and an
  /// index change means this render object now shows another item.
  final Object? reportTarget;

  const MeasuredItem({
    super.key,
    required super.child,
    required this.onMeasured,
    required this.itemIndex,
    this.reportTarget,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderMeasuredItem(
      onMeasured: onMeasured,
      itemIndex: itemIndex,
      reportTarget: reportTarget,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasuredItem renderObject,
  ) {
    renderObject
      ..onMeasured = onMeasured
      ..retarget(itemIndex: itemIndex, reportTarget: reportTarget);
  }
}

class _RenderMeasuredItem extends RenderProxyBox {
  ValueChanged<double> onMeasured;
  int _itemIndex;
  Object? _reportTarget;
  double? _lastReportedHeight;

  _RenderMeasuredItem({
    required this.onMeasured,
    required int itemIndex,
    required Object? reportTarget,
  }) : _itemIndex = itemIndex,
       _reportTarget = reportTarget;

  /// Forgets the last report when the item or its target changed, so the
  /// next layout reports the current height again.
  void retarget({required int itemIndex, required Object? reportTarget}) {
    if (itemIndex == _itemIndex && identical(reportTarget, _reportTarget)) {
      return;
    }
    _itemIndex = itemIndex;
    _reportTarget = reportTarget;
    _lastReportedHeight = null;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();

    // Report height if it changed
    final newHeight = size.height;
    if (_lastReportedHeight == null || _lastReportedHeight != newHeight) {
      _lastReportedHeight = newHeight;

      // Schedule callback to avoid calling during layout. Keep the callback
      // of this layout: by the time it runs, [onMeasured] may already
      // belong to another item or controller.
      final report = onMeasured;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        report(newHeight);
      });
    }
  }
}

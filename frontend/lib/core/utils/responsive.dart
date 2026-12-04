import 'package:flutter/material.dart';

/// Shared breakpoint and layout helpers derived from live viewport constraints
/// and [MediaQuery] rather than fixed device dimensions.
class Responsive {
  const Responsive._();

  static const double compactBreakpoint = 360;
  static const double expandedBreakpoint = 600;
  static const double twoColumnBreakpoint = 680;

  static bool isCompact(double width) => width < compactBreakpoint;
  static bool isExpanded(double width) => width >= expandedBreakpoint;
  static bool isTwoColumn(double width) => width >= twoColumnBreakpoint;

  static bool isLandscape(BuildContext context) =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  static double screenWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width;

  static double horizontalPadding(double width) {
    if (width < compactBreakpoint) return 14;
    if (width >= expandedBreakpoint) return 28;
    return 20;
  }

  static double authHorizontalPadding(double width) {
    if (width < compactBreakpoint) return 16;
    if (width >= expandedBreakpoint) return 32;
    return 24;
  }

  static double sectionSpacing(double width) {
    if (width < compactBreakpoint) return 14;
    if (width >= expandedBreakpoint) return 22;
    return 18;
  }

  static double horizontalCardWidth(
    double availableWidth, {
    bool isRecommended = false,
  }) {
    if (availableWidth <= 0) return 280;
    if (availableWidth >= twoColumnBreakpoint) {
      return isRecommended ? 324 : 310;
    }
    final double factor = isRecommended ? 0.82 : 0.78;
    return (availableWidth * factor).clamp(242.0, 320.0);
  }

  static double detailsHeroHeight(
    double availableWidth, {
    required bool isLandscape,
  }) {
    if (isLandscape) {
      return (availableWidth * 0.34).clamp(180.0, 260.0);
    }
    return (availableWidth * 0.54).clamp(190.0, 290.0);
  }
}

/// Renders cards in a single column below [Responsive.twoColumnBreakpoint]
/// and as balanced two-column rows at wider widths without fixed aspect-ratio
/// clipping.
class ResponsiveCardListView extends StatelessWidget {
  const ResponsiveCardListView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.footer,
    this.spacing = 16,
    this.topPadding = 6,
    this.bottomPadding = 24,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final Widget? footer;
  final double spacing;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double horizontal = Responsive.horizontalPadding(width);
        final bool twoColumn = Responsive.isTwoColumn(width);
        final int rowCount = twoColumn ? (itemCount / 2).ceil() : itemCount;
        final int totalCount = rowCount + (footer != null ? 1 : 0);

        return ListView.separated(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            horizontal,
            topPadding,
            horizontal,
            bottomPadding,
          ),
          itemCount: totalCount,
          separatorBuilder: (_, __) => SizedBox(height: spacing),
          itemBuilder: (BuildContext context, int index) {
            if (index >= rowCount) {
              return footer!;
            }

            if (!twoColumn) {
              return itemBuilder(context, index);
            }

            final int firstIndex = index * 2;
            final int secondIndex = firstIndex + 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: itemBuilder(context, firstIndex)),
                SizedBox(width: spacing),
                Expanded(
                  child: secondIndex < itemCount
                      ? itemBuilder(context, secondIndex)
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Centers content inside a bounded max width with breakpoint-aware padding.
class ResponsiveConstrainedBody extends StatelessWidget {
  const ResponsiveConstrainedBody({
    super.key,
    required this.child,
    this.maxWidth = 600,
    this.verticalPadding = 16,
  });

  final Widget child;
  final double maxWidth;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double horizontal = Responsive.horizontalPadding(
          constraints.maxWidth,
        );
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.symmetric(
            horizontal: horizontal,
            vertical: verticalPadding,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

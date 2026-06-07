import 'package:flutter/material.dart';

class ResizableRow extends StatefulWidget {
  final Widget leftChild;
  final Widget rightChild;
  final double initialLeftRatio;

  const ResizableRow({
    super.key,
    required this.leftChild,
    required this.rightChild,
    this.initialLeftRatio = 0.5,
  });

  @override
  State<ResizableRow> createState() => _ResizableRowState();
}

class _ResizableRowState extends State<ResizableRow> {
  late double _leftRatio;
  bool _isDragging = false;

  static const double _dividerWidth = 6.0;
  static const double _minPanelWidth = 200.0;

  @override
  void initState() {
    super.initState();
    _leftRatio = widget.initialLeftRatio;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final availableWidth = totalWidth - _dividerWidth;
        final leftWidth = availableWidth * _leftRatio;
        final rightWidth = availableWidth * (1 - _leftRatio);

        return Row(
          children: [
            SizedBox(width: leftWidth, child: widget.leftChild),
            _buildDivider(totalWidth, availableWidth),
            SizedBox(width: rightWidth, child: widget.rightChild),
          ],
        );
      },
    );
  }

  Widget _buildDivider(double totalWidth, double availableWidth) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        onHorizontalDragStart: (_) => setState(() => _isDragging = true),
        onHorizontalDragUpdate: (details) {
          setState(() {
            _leftRatio += details.delta.dx / totalWidth;
            // Enforce pixel-based minimums
            final minRatio = _minPanelWidth / availableWidth;
            final maxRatio = 1.0 - minRatio;
            _leftRatio = _leftRatio.clamp(minRatio, maxRatio);
          });
        },
        onHorizontalDragEnd: (_) => setState(() => _isDragging = false),
        child: Container(
          width: _dividerWidth,
          color: _isDragging
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)
              : Theme.of(context).dividerColor,
          child: Center(
            child: Container(
              width: 2,
              height: 32,
              decoration: BoxDecoration(
                color: _isDragging
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ResizableColumn extends StatefulWidget {
  final Widget topChild;
  final Widget bottomChild;
  final double initialTopRatio;

  const ResizableColumn({
    super.key,
    required this.topChild,
    required this.bottomChild,
    this.initialTopRatio = 0.7,
  });

  @override
  State<ResizableColumn> createState() => _ResizableColumnState();
}

class _ResizableColumnState extends State<ResizableColumn> {
  late double _topRatio;
  bool _isDragging = false;

  static const double _dividerHeight = 6.0;
  static const double _minSectionHeight = 80.0;

  @override
  void initState() {
    super.initState();
    _topRatio = widget.initialTopRatio;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalHeight = constraints.maxHeight;
        final availableHeight = totalHeight - _dividerHeight;
        final topHeight = availableHeight * _topRatio;
        final bottomHeight = availableHeight * (1 - _topRatio);

        return Column(
          children: [
            SizedBox(height: topHeight, child: widget.topChild),
            _buildDivider(totalHeight, availableHeight),
            SizedBox(height: bottomHeight, child: widget.bottomChild),
          ],
        );
      },
    );
  }

  Widget _buildDivider(double totalHeight, double availableHeight) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeRow,
      child: GestureDetector(
        onVerticalDragStart: (_) => setState(() => _isDragging = true),
        onVerticalDragUpdate: (details) {
          setState(() {
            _topRatio += details.delta.dy / totalHeight;
            // Enforce pixel-based minimums
            final minRatio = _minSectionHeight / availableHeight;
            final maxRatio = 1.0 - minRatio;
            _topRatio = _topRatio.clamp(minRatio, maxRatio);
          });
        },
        onVerticalDragEnd: (_) => setState(() => _isDragging = false),
        child: Container(
          height: _dividerHeight,
          color: _isDragging
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)
              : Theme.of(context).dividerColor,
          child: Center(
            child: Container(
              height: 2,
              width: 32,
              decoration: BoxDecoration(
                color: _isDragging
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

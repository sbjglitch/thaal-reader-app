import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Recolours [child] with [filter], like [ColorFiltered], but draws it
/// directly when [filter] is [identity]. A colour filter draws its child
/// into a layer of its own first, which over the engine's view is drawing
/// work every frame even when nothing changes colour.
///
/// It stays the same widget whichever the filter, so the engine view below
/// is never recreated (that would reload the publication).
class PageColorFilter extends SingleChildRenderObjectWidget {
  const PageColorFilter({
    super.key,
    required this.filter,
    required this.identity,
    super.child,
  });

  final ColorFilter filter;

  /// The filter that leaves colours as they are.
  final ColorFilter identity;

  @override
  RenderPageColorFilter createRenderObject(BuildContext context) =>
      RenderPageColorFilter(filter, identity);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPageColorFilter renderObject,
  ) {
    renderObject
      ..identity = identity
      ..filter = filter;
  }
}

/// The render object behind [PageColorFilter]. Visible for testing.
class RenderPageColorFilter extends RenderProxyBox {
  RenderPageColorFilter(this._filter, this._identity);

  ColorFilter _filter;
  ColorFilter _identity;

  /// Whether the child is drawn through the filter.
  bool get filters => _filter != _identity;

  set filter(ColorFilter value) => _update(value, _identity);
  set identity(ColorFilter value) => _update(_filter, value);

  void _update(ColorFilter filter, ColorFilter identity) {
    if (filter == _filter && identity == _identity) return;
    final filtered = filters;
    _filter = filter;
    _identity = identity;
    if (filters != filtered) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && filters;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || !filters) {
      layer = null;
      if (child != null) context.paintChild(child, offset);
      return;
    }
    layer = context.pushColorFilter(
      offset,
      _filter,
      super.paint,
      oldLayer: layer is ColorFilterLayer ? layer! as ColorFilterLayer : null,
    );
  }
}

enum Tool {
  pencil,
  brush,
  patterns,
  /// Tap to place a large sticker; size is fixed (not brush width).
  stamps,
  /// Soft scattered ink along the path (free canvas only).
  spray,
  /// Wax-like solid stroke (free canvas only); paints like [brush].
  crayon,
  /// Hue cycles along the path length (continuous spectrum line).
  rainbowTrail,
  fill,
  eraser,
  glow,
  bin,
}

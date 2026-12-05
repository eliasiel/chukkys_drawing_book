/// Consecutive linear mask pixels belonging to one fill region.
class RegionPixelRun {
  const RegionPixelRun(this.start, this.length);

  final int start;
  final int length;

  @override
  bool operator ==(Object other) =>
      other is RegionPixelRun && other.start == start && other.length == length;

  @override
  int get hashCode => Object.hash(start, length);

  static List<RegionPixelRun> fromSortedIndices(List<int> indices) {
    if (indices.isEmpty) return const [];
    final runs = <RegionPixelRun>[];
    var runStart = indices[0];
    var runLen = 1;
    for (var i = 1; i < indices.length; i++) {
      if (indices[i] == indices[i - 1] + 1) {
        runLen++;
      } else {
        runs.add(RegionPixelRun(runStart, runLen));
        runStart = indices[i];
        runLen = 1;
      }
    }
    runs.add(RegionPixelRun(runStart, runLen));
    return runs;
  }

  static Map<int, List<RegionPixelRun>> fromFlatIndices(
    Map<int, List<int>> indicesByRegion,
  ) {
    return {
      for (final e in indicesByRegion.entries)
        e.key: fromSortedIndices(e.value),
    };
  }
}

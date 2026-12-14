/// Electricity grid generation mix.
class GridMix {
  const GridMix({
    required this.renewablePercent,
    required this.solarPercent,
    required this.hydroPercent,
    required this.isOptimalTimeToCharge,
  });

  /// Share of renewables, 0 to 100.
  final int renewablePercent;
  final int solarPercent;
  final int hydroPercent;
  final bool isOptimalTimeToCharge;
}

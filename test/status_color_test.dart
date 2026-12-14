import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jomcharge/screens/map_screen.dart';

void main() {
  test('operational and available statuses are green', () {
    expect(colorForStatus('Operational'), Colors.green);
    expect(colorForStatus('Available'), Colors.green);
    expect(colorForStatus('  OPERATIONAL  '), Colors.green);
  });

  test('maintenance and planned statuses are orange', () {
    expect(colorForStatus('Maintenance'), Colors.orange);
    expect(colorForStatus('Planned For Future Date'), Colors.orange);
  });

  test('unavailable statuses are red, not green', () {
    expect(colorForStatus('Not Operational'), Colors.red);
    expect(colorForStatus('Temporarily Unavailable'), Colors.red);
    expect(colorForStatus('Offline'), Colors.red);
  });

  test('unknown or empty statuses are blue-grey', () {
    expect(colorForStatus('Unknown'), Colors.blueGrey);
    expect(colorForStatus(''), Colors.blueGrey);
    expect(colorForStatus('Removed (Decommissioned)'), Colors.blueGrey);
  });
}

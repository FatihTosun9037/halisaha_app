import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/widgets/rise_in.dart';

void main() {
  test('her sekme farklı yönden girer', () {
    final rise = motionSlide(MotionKind.rise, 0, incoming: true);
    final sweep = motionSlide(MotionKind.sweep, 0, incoming: true);
    final drift = motionSlide(MotionKind.drift, 0, incoming: true);

    expect(rise.dy, greaterThan(0));
    expect(rise.dx, 0);
    expect(sweep.dx, greaterThan(0));
    expect(sweep.dy, 0);
    expect(drift.dx, lessThan(0));
    expect(motionScale(MotionKind.pop, 0, incoming: true), lessThan(1));
    expect(motionSlide(MotionKind.rise, 1, incoming: true), Offset.zero);
  });

  test('ayrılırken hareket tersine döner', () {
    final leaving = motionSlide(MotionKind.sweep, 1, incoming: false);
    expect(leaving.dx, lessThan(0));
    expect(motionScale(MotionKind.pop, 1, incoming: false), lessThan(1));
  });
}

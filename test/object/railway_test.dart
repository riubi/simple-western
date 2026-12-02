import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/object/railroad.dart';

void main() {
  const width = 800.0;

  group('a train', () {
    final express = Railroad.runTime(stops: false, width: width);
    final local = Railroad.runTime(stops: true, width: width);

    test('runs on smoothly, slowing down and getting going again', () {
      for (final stops in [false, true]) {
        final end = stops ? local : express;
        var last = Railroad.runAt(0, stops: stops, width: width).distance;
        for (var t = .01; t < end; t += .01) {
          final run = Railroad.runAt(t, stops: stops, width: width);
          expect(run.distance, greaterThanOrEqualTo(last - 1e-9));
          expect(run.distance - last,
              lessThanOrEqualTo(Railroad.speed * .01 + 1e-6));
          expect(run.speed, inInclusiveRange(0, Railroad.speed));
          last = run.distance;
        }
      }
    });

    test('whistles well before it reaches the arena, and leaves it all', () {
      final lead = Railroad.speed * Railroad.warning;
      expect(
          Railroad.runAt(Railroad.warning - .1, stops: false, width: width)
              .distance,
          lessThan(lead));
      final gone = Railroad.runAt(express, stops: false, width: width).distance;
      expect(gone - lead - Railroad.length, greaterThan(width));
    });

    test('that stops stands with its middle by the middle of the arena', () {
      final standing = Railroad.departureTime(width: width) - .5;
      final run = Railroad.runAt(standing, stops: true, width: width);
      expect(run.speed, 0);
      final front = run.distance - Railroad.speed * Railroad.warning;
      expect(front - Railroad.length / 2, closeTo(width / 2, 1e-6));
    });
  });

  test("a railroad's clock follows the host's when it is off", () {
    final railroad = Railroad(
        band: const Rect.fromLTRB(0, 150, width, 190), width: width, seed: 1);
    expect(railroad.clock, 0);
    railroad.syncClock(.05);
    expect(railroad.clock, 0, reason: 'near enough: left alone');
    railroad.syncClock(7.5);
    expect(railroad.clock, 7.5);
  });

  group('the timetable', () {
    List<TrainRun> runs(int seed) {
      final timetable = Timetable(seed, width: width);
      final seen = <TrainRun>[];
      for (var t = 0.0; t < 300; t += .25) {
        final run = timetable.runAt(t);
        if (run != null && !seen.contains(run)) {
          seen.add(run);
        }
      }
      return seen;
    }

    test('is the same for the same seed, as on every screen', () {
      expect(runs(5), runs(5));
      expect(runs(5), isNot(runs(6)));
    });

    test('sends the first train soon, then one after another from each side',
        () {
      for (var seed = 0; seed < 30; seed++) {
        final all = runs(seed);
        expect(all.first.start, inInclusiveRange(6, 10));
        expect(all.length, greaterThan(5));
        for (var i = 1; i < all.length; i++) {
          final last = all[i - 1];
          expect(all[i].eastbound, !last.eastbound);
          final lastEnd =
              last.start + Railroad.runTime(stops: last.stops, width: width);
          expect(all[i].start, greaterThan(lastEnd + 5));
        }
        expect(all.where((run) => run.stops), isNotEmpty);
        expect(all.where((run) => !run.stops), isNotEmpty);
      }
    });
  });
}

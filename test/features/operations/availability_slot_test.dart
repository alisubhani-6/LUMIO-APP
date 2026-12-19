import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/features/operations/data/operations_repository.dart';

void main() {
  group('AvailabilitySlot.contains', () {
    const slot = AvailabilitySlot(
      id: 'slot',
      teacherId: 'teacher',
      dayOfWeek: DateTime.monday,
      startTime: '09:00:00',
      endTime: '11:00:00',
      isAvailable: true,
    );

    test('accepts a class that fits exactly within the slot', () {
      expect(slot.contains(DateTime(2026, 6, 1, 10), 1), isTrue);
    });

    test('rejects classes outside the slot or on unavailable days', () {
      expect(slot.contains(DateTime(2026, 6, 1, 10, 30), 1), isFalse);
      expect(slot.contains(DateTime(2026, 6, 2, 10), 1), isFalse);
      expect(
        const AvailabilitySlot(
          id: 'unavailable',
          teacherId: 'teacher',
          dayOfWeek: DateTime.monday,
          startTime: '09:00',
          endTime: '11:00',
          isAvailable: false,
        ).contains(DateTime(2026, 6, 1, 10), 1),
        isFalse,
      );
    });

    test('rejects malformed availability times explicitly', () {
      expect(
        () => const AvailabilitySlot(
          id: 'invalid',
          teacherId: 'teacher',
          dayOfWeek: DateTime.monday,
          startTime: 'bad',
          endTime: '11:00',
          isAvailable: true,
        ).contains(DateTime(2026, 6, 1, 10), 1),
        throwsFormatException,
      );
    });
  });
}

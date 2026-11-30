// ignore_for_file: subtype_of_sealed_class
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skazo_admin/pages/business_profile_page.dart';
import 'package:skazo_admin/providers/admin_providers.dart';
import 'package:skazo_admin/providers/collections_provider.dart';

class _FakeUser extends Fake implements User {
  @override
  String? get email => 'admin@skazo.test';

  @override
  String get uid => 'test_admin_uid';
}

class FakeAggregateQuerySnapshot extends Fake implements AggregateQuerySnapshot {
  @override
  final int count;
  FakeAggregateQuerySnapshot(this.count);
}

class FakeAggregateQuery extends Fake implements AggregateQuery {
  final int countValue;
  final Duration? delay;
  FakeAggregateQuery(this.countValue, {this.delay});

  @override
  Future<AggregateQuerySnapshot> get({AggregateSource source = AggregateSource.server}) async {
    if (delay != null) {
      await Future.delayed(delay!);
    }
    return FakeAggregateQuerySnapshot(countValue);
  }
}

class FakeCallLogsQuery extends Fake implements Query<Map<String, dynamic>> {
  final List<Map<String, dynamic>> callLogs;
  final Object? arrayContainsValue;
  final Duration? fetchDelay;

  FakeCallLogsQuery(this.callLogs, {this.arrayContainsValue, this.fetchDelay});

  @override
  AggregateQuery count() {
    int matchingCount = 0;
    for (final doc in callLogs) {
      final unlockedBy = doc['unlockedBy'];
      if (unlockedBy is List && unlockedBy.contains(arrayContainsValue)) {
        matchingCount++;
      }
    }
    return FakeAggregateQuery(matchingCount, delay: fetchDelay);
  }
}

class FakeCallLogsCollection extends Fake implements CollectionReference<Map<String, dynamic>> {
  final List<Map<String, dynamic>> callLogs;
  final Duration? fetchDelay;

  FakeCallLogsCollection(this.callLogs, {this.fetchDelay});

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    if (field == 'unlockedBy') {
      return FakeCallLogsQuery(callLogs, arrayContainsValue: arrayContains, fetchDelay: fetchDelay);
    }
    return FakeCallLogsQuery(callLogs, fetchDelay: fetchDelay);
  }

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    return FakeDocumentReference(path);
  }
}

class FakeDocumentReference extends Fake implements DocumentReference<Map<String, dynamic>> {
  @override
  final String path;
  FakeDocumentReference([String? path]) : path = path ?? 'dummy';

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    return const Stream.empty();
  }
}

class FakeFirestore extends Fake implements FirebaseFirestore {
  final List<Map<String, dynamic>> callLogs;
  final Duration? fetchDelay;

  FakeFirestore({this.callLogs = const [], this.fetchDelay});

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    if (collectionPath == 'callLogs') {
      return FakeCallLogsCollection(callLogs, fetchDelay: fetchDelay);
    }
    return FakeCallLogsCollection(const []);
  }
}

List<Override> _baseAdminOverrides() {
  return [
    authStateProvider.overrideWith(
      (ref) => Stream.value(_FakeUser()),
    ),
    cityAccessScopeProvider.overrideWithValue(
      CityAccessScope.authorized(
        isSuperAdmin: true,
        adminId: 'test_admin_uid',
        email: 'admin@skazo.test',
        displayName: 'Test Admin',
        role: 'super_admin',
      ),
    ),
    currentAdminProfileProvider.overrideWith(
      (ref) => Stream.value(<String, dynamic>{
        'name': 'Test Admin',
        'email': 'admin@skazo.test',
        'role': 'super_admin',
        'isActive': true,
      }),
    ),
    propertyPincodesProvider.overrideWith((ref) async => const <String, List<String>>{}),
  ];
}

Widget _wrapWithApp(Widget child) {
  return ProviderScope(
    overrides: _baseAdminOverrides(),
    child: MaterialApp(home: child),
  );
}

void main() {
  group('Business Profile & Settings - Unlocked Count Tests', () {
    const String targetUid = 'NHbbbgngWMhPRjoX4VxcVppxAYi1';
    const String otherUid1 = 'fJVwYUhfwgM5TGcPY3CpAh5Dn7c2';
    const String otherUid2 = 'kLmNoPqRsTuVwXyZ123456789a0';

    final baseProviderData = {
      'id': targetUid,
      'uid': targetUid,
      'businessname': 'Amit Rajput Tiles and granite work',
      'phone': '918019443552',
      'ActivePlan': '599',
      'callsAfterLastPayment': 9,
    };

    testWidgets('Scenario 1: Provider UID appears in 24 different callLogs documents -> Displays 24', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1366, 3000));
      tester.view.physicalSize = const Size(1366, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Create 24 callLogs where targetUid is in unlockedBy, plus 5 where it is not
      final List<Map<String, dynamic>> callLogs = [
        for (int i = 0; i < 24; i++)
          {
            'id': 'log_$i',
            'unlockedBy': [targetUid, otherUid1],
          },
        for (int j = 24; j < 29; j++)
          {
            'id': 'log_other_$j',
            'unlockedBy': [otherUid1, otherUid2],
          },
      ];

      final fakeFs = FakeFirestore(callLogs: callLogs);

      await tester.pumpWidget(
        _wrapWithApp(
          BusinessProfilePage(
            businessData: baseProviderData,
            callLogsFirestore: fakeFs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unlocked Count'), findsOneWidget);
      expect(find.text('24'), findsOneWidget);
      expect(find.text('Calls Post Payment'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
    });

    testWidgets('Scenario 2: Provider UID appears in 0 callLogs documents -> Displays 0', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1366, 3000));
      tester.view.physicalSize = const Size(1366, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final List<Map<String, dynamic>> callLogs = [
        for (int j = 0; j < 10; j++)
          {
            'id': 'log_$j',
            'unlockedBy': [otherUid1, otherUid2],
          },
      ];

      final fakeFs = FakeFirestore(callLogs: callLogs);

      await tester.pumpWidget(
        _wrapWithApp(
          BusinessProfilePage(
            businessData: baseProviderData,
            callLogsFirestore: fakeFs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unlocked Count'), findsOneWidget);
      expect(find.text('0'), findsWidgets);
    });

    testWidgets('Scenario 3: Provider UID appears alongside other provider UIDs in same unlockedBy array -> Counts doc once', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1366, 3000));
      tester.view.physicalSize = const Size(1366, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 5 documents where targetUid is present alongside other UIDs,
      // and one doc where targetUid is duplicated inside the array
      final List<Map<String, dynamic>> callLogs = [
        {
          'id': 'log_multi_1',
          'unlockedBy': [otherUid1, targetUid, otherUid2],
        },
        {
          'id': 'log_multi_2',
          'unlockedBy': [targetUid, otherUid1],
        },
        {
          'id': 'log_multi_3',
          // Duplicated UID in same array
          'unlockedBy': [targetUid, targetUid, otherUid2],
        },
        {
          'id': 'log_multi_4',
          'unlockedBy': [otherUid2, otherUid1], // Not targetUid
        },
      ];

      final fakeFs = FakeFirestore(callLogs: callLogs);

      await tester.pumpWidget(
        _wrapWithApp(
          BusinessProfilePage(
            businessData: baseProviderData,
            callLogsFirestore: fakeFs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unlocked Count'), findsOneWidget);
      // 3 matching documents out of 4
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('Scenario 4: unlockedBy field is missing or empty -> No crash; displays 0', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1366, 3000));
      tester.view.physicalSize = const Size(1366, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final List<Map<String, dynamic>> callLogs = [
        {
          'id': 'log_no_unlocked_1',
          'customerName': 'Test Customer',
          // unlockedBy is completely missing
        },
        {
          'id': 'log_empty_unlocked_2',
          'customerName': 'Test Customer 2',
          'unlockedBy': <String>[], // empty list
        },
        {
          'id': 'log_null_unlocked_3',
          'customerName': 'Test Customer 3',
          'unlockedBy': null, // null field
        },
      ];

      final fakeFs = FakeFirestore(callLogs: callLogs);

      await tester.pumpWidget(
        _wrapWithApp(
          BusinessProfilePage(
            businessData: baseProviderData,
            callLogsFirestore: fakeFs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Unlocked Count'), findsOneWidget);
      expect(find.text('0'), findsWidgets);
    });

    testWidgets('Scenario 5: Switching to another provider fetches and displays that provider own unlock count', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1366, 3000));
      tester.view.physicalSize = const Size(1366, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final List<Map<String, dynamic>> callLogs = [
        // 5 documents for targetUid
        for (int i = 0; i < 5; i++)
          {
            'id': 'log_target_$i',
            'unlockedBy': [targetUid],
          },
        // 12 documents for otherUid1
        for (int j = 0; j < 12; j++)
          {
            'id': 'log_other1_$j',
            'unlockedBy': [otherUid1],
          },
      ];

      final fakeFs = FakeFirestore(callLogs: callLogs);

      // Initially open profile for targetUid
      await tester.pumpWidget(
        _wrapWithApp(
          BusinessProfilePage(
            key: const ValueKey('profile_page'),
            businessData: baseProviderData,
            callLogsFirestore: fakeFs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unlocked Count'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);

      // Switch to otherUid1 provider
      final otherProviderData = {
        'id': otherUid1,
        'uid': otherUid1,
        'businessname': 'Suresh Electricals',
        'phone': '919876543210',
        'ActivePlan': '999',
      };

      await tester.pumpWidget(
        _wrapWithApp(
          BusinessProfilePage(
            key: const ValueKey('profile_page'),
            businessData: otherProviderData,
            callLogsFirestore: fakeFs,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Unlocked count updates to 12
      expect(find.text('Unlocked Count'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
    });

    testWidgets('Displays loading indicator while count is being fetched', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1366, 3000));
      tester.view.physicalSize = const Size(1366, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeFs = FakeFirestore(
        callLogs: [
          {'id': 'log_1', 'unlockedBy': [targetUid]},
        ],
        fetchDelay: const Duration(milliseconds: 300),
      );

      await tester.pumpWidget(
        _wrapWithApp(
          BusinessProfilePage(
            businessData: baseProviderData,
            callLogsFirestore: fakeFs,
          ),
        ),
      );
      // Pump initial frame (before async completes)
      await tester.pump();

      // Loading indicator should be visible
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      // Allow async fetch to complete
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      // Now value is rendered
      expect(find.text('Unlocked Count'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('Pre-injected unlockedCount renders immediately without Firestore fetch', (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1366, 3000));
      tester.view.physicalSize = const Size(1366, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapWithApp(
          BusinessProfilePage(
            businessData: baseProviderData,
            unlockedCount: 42,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unlocked Count'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
    });
  });
}

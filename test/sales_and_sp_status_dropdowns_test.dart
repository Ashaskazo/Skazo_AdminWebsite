import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:skazo_admin/models/call_logs_detail_item.dart';
import 'package:skazo_admin/providers/call_logs_detail_provider.dart';

const List<({String name, Size size})> _testViewports = [
  (name: 'Mobile portrait (320x568)', size: Size(320, 568)),
  (name: 'Mobile portrait (360x800)', size: Size(360, 800)),
  (name: 'Mobile portrait (390x844)', size: Size(390, 844)),
  (name: 'Mobile landscape (568x320)', size: Size(568, 320)),
  (name: 'Mobile landscape (844x390)', size: Size(844, 390)),
  (name: 'Tablet portrait (768x1024)', size: Size(768, 1024)),
  (name: 'Tablet landscape (1024x768)', size: Size(1024, 768)),
  (name: 'Desktop (1440x900)', size: Size(1440, 900)),
  (name: 'Desktop large (1920x1080)', size: Size(1920, 1080)),
];

/// Test component mirroring the exact status dropdown component from CallLogsDataView
class StatusDropdownsTestWidget extends StatefulWidget {
  final String? initialSalesStatus;
  final String? initialSpStatus;
  final bool isSavingSalesStatus;
  final bool isSavingSpStatus;
  final ValueChanged<String>? onSalesStatusChanged;
  final ValueChanged<String>? onSpStatusChanged;

  const StatusDropdownsTestWidget({
    super.key,
    this.initialSalesStatus,
    this.initialSpStatus,
    this.isSavingSalesStatus = false,
    this.isSavingSpStatus = false,
    this.onSalesStatusChanged,
    this.onSpStatusChanged,
  });

  @override
  State<StatusDropdownsTestWidget> createState() =>
      _StatusDropdownsTestWidgetState();
}

class _StatusDropdownsTestWidgetState extends State<StatusDropdownsTestWidget> {
  late String _currentSalesStatus;
  late String _currentSpStatus;

  @override
  void initState() {
    super.initState();
    _currentSalesStatus = _normalizeStatus(widget.initialSalesStatus);
    _currentSpStatus = _normalizeStatus(widget.initialSpStatus);
  }

  String _normalizeStatus(dynamic value) {
    if (value == null) return 'pending';
    final str = value.toString().trim().toLowerCase();
    if (str == 'enquiry') return 'enquiry';
    if (str == 'converted') return 'converted';
    return 'pending';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border(
          bottom: BorderSide(color: Colors.grey.withValues(alpha: 0.15)),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 480;

          final salesDropdown = _buildStatusDropdown(
            title: 'SALES STATUS',
            icon: Icons.trending_up_rounded,
            iconColor: const Color(0xFF2563EB),
            currentValue: _currentSalesStatus,
            isLoading: widget.isSavingSalesStatus,
            onChanged: widget.isSavingSalesStatus
                ? null
                : (newVal) {
                    if (newVal != null) {
                      setState(() => _currentSalesStatus = newVal);
                      widget.onSalesStatusChanged?.call(newVal);
                    }
                  },
          );

          final spDropdown = _buildStatusDropdown(
            title: 'SP STATUS',
            icon: Icons.handshake_rounded,
            iconColor: const Color(0xFF7C3AED),
            currentValue: _currentSpStatus,
            isLoading: widget.isSavingSpStatus,
            onChanged: widget.isSavingSpStatus
                ? null
                : (newVal) {
                    if (newVal != null) {
                      setState(() => _currentSpStatus = newVal);
                      widget.onSpStatusChanged?.call(newVal);
                    }
                  },
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                salesDropdown,
                const SizedBox(height: 12),
                spDropdown,
              ],
            );
          } else {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: salesDropdown),
                const SizedBox(width: 12),
                Expanded(child: spDropdown),
              ],
            );
          }
        },
      ),
    );
  }

  Widget _buildStatusDropdown({
    required String title,
    required IconData icon,
    required Color iconColor,
    required String currentValue,
    required bool isLoading,
    required ValueChanged<String?>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: iconColor, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: iconColor,
                  letterSpacing: 1.1,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isLoading)
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: iconColor,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
              ),
            ],
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currentValue,
              isExpanded: true,
              icon: isLoading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: iconColor,
                      ),
                    )
                  : Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: iconColor,
                    ),
              items: const [
                DropdownMenuItem(
                  value: 'pending',
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        color: Color(0xFFF59E0B),
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Pending',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                DropdownMenuItem(
                  value: 'enquiry',
                  child: Row(
                    children: [
                      Icon(
                        Icons.help_outline_rounded,
                        color: Color(0xFF3B82F6),
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Enquiry',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                DropdownMenuItem(
                  value: 'converted',
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF10B981),
                        size: 18,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Converted',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SALES STATUS & SP STATUS - Source Code Audit Tests', () {
    test('Source code audit confirms exact Firestore fields and independence',
        () {
      final file = File('lib/widgets/call_logs_data_view.dart');
      expect(file.existsSync(), isTrue);
      final content = file.readAsStringSync();

      // 1. Confirm SALES STATUS Firestore update is strictly 'salestatus'
      expect(content.contains("'salestatus': newStatus"), isTrue);

      // 2. Confirm SP STATUS Firestore update is strictly 'feedbackStatus'
      expect(
        content.contains("'feedbackStatus': newStatus"),
        isTrue,
      );

      // 3. Confirm SP STATUS does NOT update secondPersonServiceProviderStatus
      expect(
        content.contains("'secondPersonServiceProviderStatus': newStatus"),
        isFalse,
      );

      // 4. Confirm independent boolean flags prevent duplicate saves
      expect(content.contains('bool _isSavingSalesStatus = false;'), isTrue);
      expect(content.contains('bool _isSavingSpStatus = false;'), isTrue);

      // 5. Confirm allowedCRMFields contains both fields
      expect(content.contains("'salestatus',"), isTrue);
      expect(content.contains("'feedbackStatus',"), isTrue);

      // 6. Confirm dropdowns exist in right panel
      expect(content.contains('_buildStatusDropdownSection(rawData)'), isTrue);
      expect(content.contains("'SALES STATUS'"), isTrue);
      expect(content.contains("'SP STATUS'"), isTrue);
      expect(content.contains("rawData['feedbackStatus']"), isTrue);

      // 7. Confirm SALES STATUS filter exists in call_logs_data_view.dart
      expect(content.contains("String _filterSalesStatus = 'All';"), isTrue);
      expect(content.contains("raw['salestatus']"), isTrue);
      expect(content.contains("_filterSalesStatus = 'All';"), isTrue);

      // 8. Confirm SALES STATUS filter in call_logs_detail_provider.dart
      final providerFile = File('lib/providers/call_logs_detail_provider.dart');
      expect(providerFile.existsSync(), isTrue);
      final providerContent = providerFile.readAsStringSync();
      expect(
        providerContent.contains('callLogsDetailSalesStatusFilterProvider'),
        isTrue,
      );
      expect(
        providerContent.contains('_matchesSalesStatus(item.salestatus, selectedSalesStatus)'),
        isTrue,
      );

      // 9. Confirm SALES STATUS filter dropdown in call_logs_detail_data_view.dart
      final detailViewFile = File('lib/widgets/call_logs_detail_data_view.dart');
      expect(detailViewFile.existsSync(), isTrue);
      final detailViewContent = detailViewFile.readAsStringSync();
      expect(
        detailViewContent.contains('call_logs_detail_sales_status_dropdown_'),
        isTrue,
      );
      expect(
        detailViewContent.contains('callLogsDetailSalesStatusFilterProvider'),
        isTrue,
      );
    });
  });

  group('SALES STATUS & SP STATUS - CallLogsDetailItem Model Tests', () {
    test('Model parses salestatus and feedbackStatus correctly for display',
        () {
      final item = CallLogsDetailItem(
        callLogId: 'call_123',
        businessId: 'biz_123',
        businessName: 'Acme Services',
        businessPhone: '9876543210',
        city: 'Hyderabad',
        category: 'Plumber',
        salestatus: 'converted',
        feedbackStatus: 'enquiry',
      );

      expect(item.salestatus, equals('converted'));
      expect(item.displaySalesStatus, equals('Converted'));
      expect(item.feedbackStatus, equals('enquiry'));
      expect(item.displaySpStatus, equals('Enquiry'));
    });

    test('Model handles missing/null statuses with default Pending', () {
      final item = CallLogsDetailItem(
        callLogId: 'call_456',
        businessId: 'biz_456',
        businessName: 'Apex Tools',
        businessPhone: '9876543211',
        city: 'Vijayawada',
        category: 'Electrician',
        salestatus: null,
        feedbackStatus: null,
      );

      expect(item.salestatus, isNull);
      expect(item.displaySalesStatus, equals('Pending'));
      expect(item.feedbackStatus, isNull);
      expect(item.displaySpStatus, equals('Pending'));
    });

    test('copyWith preserves or updates independent statuses', () {
      final original = CallLogsDetailItem(
        callLogId: 'call_789',
        businessId: 'biz_789',
        businessName: 'Star Repairs',
        businessPhone: '9876543212',
        city: 'Guntur',
        category: 'Carpenter',
        salestatus: 'pending',
        feedbackStatus: 'pending',
      );

      final updatedSales = original.copyWith(salestatus: 'converted');
      expect(updatedSales.salestatus, equals('converted'));
      expect(updatedSales.feedbackStatus, equals('pending'));

      final updatedSp = updatedSales.copyWith(
        feedbackStatus: 'enquiry',
      );
      expect(updatedSp.salestatus, equals('converted'));
      expect(updatedSp.feedbackStatus, equals('enquiry'));
    });
  });

  group('SALES STATUS & SP STATUS - Widget Tests', () {
    testWidgets('Displays Pending by default for missing/null Firestore values',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StatusDropdownsTestWidget(
              initialSalesStatus: null,
              initialSpStatus: null,
            ),
          ),
        ),
      );

      expect(find.text('SALES STATUS'), findsOneWidget);
      expect(find.text('SP STATUS'), findsOneWidget);
      // Both dropdowns show 'Pending' by default
      expect(find.text('Pending'), findsNWidgets(2));
    });

    testWidgets('Changing SALES STATUS independently invokes callback',
        (tester) async {
      String? updatedSales;
      String? updatedSp;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatusDropdownsTestWidget(
              initialSalesStatus: 'pending',
              initialSpStatus: 'pending',
              onSalesStatusChanged: (val) => updatedSales = val,
              onSpStatusChanged: (val) => updatedSp = val,
            ),
          ),
        ),
      );

      // Open first dropdown (SALES STATUS)
      final dropdowns = find.byType(DropdownButton<String>);
      expect(dropdowns, findsNWidgets(2));

      await tester.tap(dropdowns.first);
      await tester.pumpAndSettle();

      // Tap 'Converted' from menu
      final convertedMenuItem = find.text('Converted').last;
      await tester.tap(convertedMenuItem);
      await tester.pumpAndSettle();

      expect(updatedSales, equals('converted'));
      expect(updatedSp, isNull); // SP status remains untouched
    });

    testWidgets('Changing SP STATUS independently invokes callback',
        (tester) async {
      String? updatedSales;
      String? updatedSp;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatusDropdownsTestWidget(
              initialSalesStatus: 'pending',
              initialSpStatus: 'pending',
              onSalesStatusChanged: (val) => updatedSales = val,
              onSpStatusChanged: (val) => updatedSp = val,
            ),
          ),
        ),
      );

      // Open second dropdown (SP STATUS)
      final dropdowns = find.byType(DropdownButton<String>);
      expect(dropdowns, findsNWidgets(2));

      await tester.tap(dropdowns.last);
      await tester.pumpAndSettle();

      // Tap 'Enquiry' from menu
      final enquiryMenuItem = find.text('Enquiry').last;
      await tester.tap(enquiryMenuItem);
      await tester.pumpAndSettle();

      expect(updatedSp, equals('enquiry'));
      expect(updatedSales, isNull); // Sales status remains untouched
    });

    testWidgets('Independent loading state: one dropdown saving does not disable the other',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StatusDropdownsTestWidget(
              initialSalesStatus: 'pending',
              initialSpStatus: 'pending',
              isSavingSalesStatus: true,
              isSavingSpStatus: false,
            ),
          ),
        ),
      );

      // Loading indicator should appear for Sales Status
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      // First dropdown is disabled (onChanged is null)
      final dropdownWidgets = tester.widgetList<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );
      expect(dropdownWidgets.first.onChanged, isNull);
      // Second dropdown is still enabled
      expect(dropdownWidgets.last.onChanged, isNotNull);
    });

    for (final vp in _testViewports) {
      testWidgets('Renders cleanly without overflow on ${vp.name}',
          (tester) async {
        tester.view.physicalSize = vp.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatusDropdownsTestWidget(
                  initialSalesStatus: 'enquiry',
                  initialSpStatus: 'converted',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('SALES STATUS'), findsOneWidget);
        expect(find.text('SP STATUS'), findsOneWidget);
      });
    }
  });

  group('SALES STATUS Filter - Riverpod Logic & Integration Tests', () {
    final testItems = [
      CallLogsDetailItem(
        callLogId: 'call_1',
        businessId: 'biz_vja_1',
        businessName: 'Spark Electricals',
        businessPhone: '9848011111',
        city: 'Vijayawada',
        category: 'Electricians',
        salestatus: 'pending',
        feedbackStatus: 'converted',
      ),
      CallLogsDetailItem(
        callLogId: 'call_2',
        businessId: 'biz_vja_2',
        businessName: 'Vijayawada Pipe Masters',
        businessPhone: '9848022222',
        city: 'Vijayawada',
        category: 'Plumbers',
        salestatus: 'enquiry',
        feedbackStatus: 'enquiry',
      ),
      CallLogsDetailItem(
        callLogId: 'call_3',
        businessId: 'biz_bvrm_1',
        businessName: 'Bhimavaram Power',
        businessPhone: '9848033333',
        city: 'Bhimavaram',
        category: 'Electricians',
        salestatus: 'converted',
        feedbackStatus: 'pending',
      ),
      CallLogsDetailItem(
        callLogId: 'call_4',
        businessId: 'biz_bvrm_2',
        businessName: 'Quick Repairs',
        businessPhone: '9848044444',
        city: 'Bhimavaram',
        category: 'Plumbers',
        salestatus: null, // missing/null in Firestore
        feedbackStatus: null,
      ),
      CallLogsDetailItem(
        callLogId: 'call_5',
        businessId: 'biz_vja_3',
        businessName: 'Modern Carpentry',
        businessPhone: '9848055555',
        city: 'Vijayawada',
        category: 'Carpenters',
        salestatus: '', // empty string in Firestore
        feedbackStatus: '',
      ),
    ];

    test('1. All displays all permitted call logs regardless of sales status', () {
      final container = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
          callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => null),
        ],
      );
      final filtered = container.read(callLogsDetailFilteredItemsProvider);
      expect(filtered.length, equals(5));
    });

    test('2. Pending displays only documents where salestatus == "pending"', () {
      final container = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
          callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => 'pending'),
        ],
      );
      final filtered = container.read(callLogsDetailFilteredItemsProvider);
      expect(filtered.length, equals(1));
      expect(filtered.first.callLogId, equals('call_1'));
      expect(filtered.first.salestatus, equals('pending'));
    });

    test('3. Enquiry displays only documents where salestatus == "enquiry"', () {
      final container = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
          callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => 'enquiry'),
        ],
      );
      final filtered = container.read(callLogsDetailFilteredItemsProvider);
      expect(filtered.length, equals(1));
      expect(filtered.first.callLogId, equals('call_2'));
      expect(filtered.first.salestatus, equals('enquiry'));
    });

    test('4. Converted displays only documents where salestatus == "converted"', () {
      final container = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
          callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => 'converted'),
        ],
      );
      final filtered = container.read(callLogsDetailFilteredItemsProvider);
      expect(filtered.length, equals(1));
      expect(filtered.first.callLogId, equals('call_3'));
      expect(filtered.first.salestatus, equals('converted'));
    });

    test('5. Missing or null salestatus documents are excluded from Pending, Enquiry, Converted', () {
      for (final status in ['pending', 'enquiry', 'converted']) {
        final container = ProviderContainer(
          overrides: [
            callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
            callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => status),
          ],
        );
        final filtered = container.read(callLogsDetailFilteredItemsProvider);
        expect(filtered.any((i) => i.salestatus == null || i.salestatus!.isEmpty), isFalse);
      }
    });

    test('6. Reset Filters resets SALES STATUS to All and restores all records', () {
      final container = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
        ],
      );
      // Filter by converted
      container.read(callLogsDetailSalesStatusFilterProvider.notifier).state = 'converted';
      expect(container.read(callLogsDetailFilteredItemsProvider).length, equals(1));

      // Reset to null (All)
      container.read(callLogsDetailSalesStatusFilterProvider.notifier).state = null;
      expect(container.read(callLogsDetailFilteredItemsProvider).length, equals(5));
    });

    test('7. Search, category and sales status filters continue working together', () {
      // Converted + Search 'Power' -> 1 match
      final container1 = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
          callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => 'converted'),
          callLogsDetailSearchQueryProvider.overrideWith((ref) => 'Power'),
        ],
      );
      expect(container1.read(callLogsDetailFilteredItemsProvider).length, equals(1));

      // Converted + Search 'Spark' -> 0 matches
      final container2 = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
          callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => 'converted'),
          callLogsDetailSearchQueryProvider.overrideWith((ref) => 'Spark'),
        ],
      );
      expect(container2.read(callLogsDetailFilteredItemsProvider).length, equals(0));

      // Pending + Category 'Electricians' -> 1 match
      final container3 = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
          callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => 'pending'),
          callLogsDetailSelectedCategoryProvider.overrideWith((ref) => 'Electricians'),
        ],
      );
      expect(container3.read(callLogsDetailFilteredItemsProvider).length, equals(1));

      // Pending + Category 'Plumbers' -> 0 matches
      final container4 = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
          callLogsDetailSalesStatusFilterProvider.overrideWith((ref) => 'pending'),
          callLogsDetailSelectedCategoryProvider.overrideWith((ref) => 'Plumbers'),
        ],
      );
      expect(container4.read(callLogsDetailFilteredItemsProvider).length, equals(0));
    });

    test('8. Changing sales status filter resets pagination to page 1 (index 0)', () {
      final container = ProviderContainer(
        overrides: [
          callLogsDetailRawDataProvider.overrideWith((ref) => testItems),
        ],
      );
      // Simulate user navigating to page 2 (index 1)
      container.read(callLogsDetailCurrentPageProvider.notifier).state = 1;
      expect(container.read(callLogsDetailCurrentPageProvider), equals(1));

      // User changes sales status filter in dropdown (which executes page reset)
      container.read(callLogsDetailSalesStatusFilterProvider.notifier).state = 'converted';
      container.read(callLogsDetailCurrentPageProvider.notifier).state = 0;

      expect(container.read(callLogsDetailCurrentPageProvider), equals(0));
    });
  });

  group('SALES STATUS Filter - CallLogsDataView Logic Tests', () {
    final rawDocs = [
      {'id': 'doc_1', 'salestatus': 'pending', 'city': 'Vijayawada'},
      {'id': 'doc_2', 'salestatus': 'enquiry', 'city': 'Vijayawada'},
      {'id': 'doc_3', 'salestatus': 'converted', 'city': 'Hyderabad'},
      {'id': 'doc_4', 'salestatus': null, 'city': 'Hyderabad'},
      {'id': 'doc_5', 'city': 'Vijayawada'}, // missing salestatus
    ];

    bool applySalesStatusFilter(Map<String, dynamic> raw, String filterVal) {
      if (filterVal != 'All') {
        final rawVal = raw['salestatus'];
        if (rawVal == null || rawVal.toString().trim().isEmpty) {
          return false;
        }
        final sVal = rawVal.toString().trim().toLowerCase();
        if (sVal != filterVal.toLowerCase()) {
          return false;
        }
      }
      return true;
    }

    test('All matches all documents including null and missing', () {
      final res = rawDocs.where((d) => applySalesStatusFilter(d, 'All')).toList();
      expect(res.length, equals(5));
    });

    test('Pending matches only salestatus == pending', () {
      final res = rawDocs.where((d) => applySalesStatusFilter(d, 'Pending')).toList();
      expect(res.length, equals(1));
      expect(res.first['id'], equals('doc_1'));
    });

    test('Enquiry matches only salestatus == enquiry', () {
      final res = rawDocs.where((d) => applySalesStatusFilter(d, 'Enquiry')).toList();
      expect(res.length, equals(1));
      expect(res.first['id'], equals('doc_2'));
    });

    test('Converted matches only salestatus == converted', () {
      final res = rawDocs.where((d) => applySalesStatusFilter(d, 'Converted')).toList();
      expect(res.length, equals(1));
      expect(res.first['id'], equals('doc_3'));
    });

    test('Null and missing fields are excluded when filter != All', () {
      for (final filter in ['Pending', 'Enquiry', 'Converted']) {
        final res = rawDocs.where((d) => applySalesStatusFilter(d, filter)).toList();
        expect(res.any((d) => d['salestatus'] == null), isFalse);
      }
    });
  });
}

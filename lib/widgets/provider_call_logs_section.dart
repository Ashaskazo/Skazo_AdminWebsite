// ignore_for_file: deprecated_member_use
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:skazo_admin/utils/responsive.dart';

/// Data model representing a single call log record associated with a Provider.
class ProviderCallLogItem {
  final String id;
  final String businessId;
  final String customerName;
  final String customerPhone;
  final String rawCustomerPhone;
  final String feedbackStatus;
  final String salesStatus;
  final String userResponseFeedback;
  final DateTime? timestamp;
  final Map<String, dynamic> rawData;

  const ProviderCallLogItem({
    required this.id,
    required this.businessId,
    required this.customerName,
    required this.customerPhone,
    required this.rawCustomerPhone,
    required this.feedbackStatus,
    required this.salesStatus,
    this.userResponseFeedback = '—',
    this.timestamp,
    this.rawData = const {},
  });

  factory ProviderCallLogItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return ProviderCallLogItem.fromMap(doc.id, data);
  }

  factory ProviderCallLogItem.fromMap(
    String docId,
    Map<String, dynamic> data,
  ) {
    // 1. Customer Name (Firestore field: customerName, fallback to callerName)
    final rawName = (data['customerName'] ?? data['callerName'])?.toString().trim();
    final customerName = (rawName != null &&
            rawName.isNotEmpty &&
            rawName.toLowerCase() != 'null')
        ? rawName
        : 'N/A';

    // 2. Customer Phone (Firestore field: customerPhone, fallback to customerNumber or callerPhone)
    final rawPhone = (data['customerPhone'] ??
            data['customerNumber'] ??
            data['callerPhone'])
        ?.toString()
        .trim() ??
        '';
    final formattedPhone = formatReadablePhoneNumber(rawPhone);

    // 3. Service Provider Status (Firestore field: feedbackStatus)
    final rawFeedback = (data['feedbackStatus'] ?? data['salesFeedbackStatus'])
        ?.toString()
        .trim();
    final feedbackStatus = (rawFeedback != null &&
            rawFeedback.isNotEmpty &&
            rawFeedback.toLowerCase() != 'null')
        ? rawFeedback
        : 'N/A';

    // 4. Sales Status (Firestore field: status)
    final rawSales = data['status']?.toString().trim();
    final salesStatus = (rawSales != null &&
            rawSales.isNotEmpty &&
            rawSales.toLowerCase() != 'null')
        ? rawSales
        : 'N/A';

    // 5. Customer Feedback (Firestore field: userResponseFeedback)
    final rawCustomerFeedback =
        (data['userResponseFeedback'] ?? data['customerFeedback'])
            ?.toString()
            .trim();
    final userResponseFeedback = (rawCustomerFeedback != null &&
            rawCustomerFeedback.isNotEmpty &&
            rawCustomerFeedback.toLowerCase() != 'null')
        ? rawCustomerFeedback
        : '—';

    // 6. Timestamp
    final ts = _parseTimestamp(data['timestamp'] ?? data['createdAt']);

    // 7. Business ID
    final bId = (data['businessId'] ??
            data['business_id'] ??
            data['providerId'] ??
            data['uid'])
        ?.toString()
        .trim() ??
        '';

    return ProviderCallLogItem(
      id: docId,
      businessId: bId,
      customerName: customerName,
      customerPhone: formattedPhone,
      rawCustomerPhone: rawPhone,
      feedbackStatus: feedbackStatus,
      salesStatus: salesStatus,
      userResponseFeedback: userResponseFeedback,
      timestamp: ts,
      rawData: data,
    );
  }

  /// Formats raw phone number string into a clean readable format.
  /// Preserves the original format if already formatted or not a standard 10/12-digit number.
  static String formatReadablePhoneNumber(String? rawPhone) {
    if (rawPhone == null ||
        rawPhone.trim().isEmpty ||
        rawPhone.trim().toLowerCase() == 'null') {
      return 'N/A';
    }
    final phone = rawPhone.trim();
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) {
      return '+91 ${digits.substring(0, 5)} ${digits.substring(5)}';
    } else if (digits.length == 12 && digits.startsWith('91')) {
      final ten = digits.substring(2);
      return '+91 ${ten.substring(0, 5)} ${ten.substring(5)}';
    }
    return phone;
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) {
      final str = value.trim();
      if (str.isEmpty || str.toLowerCase() == 'null') return null;
      return DateTime.tryParse(str);
    }
    return null;
  }

  String get formattedDateTime {
    if (timestamp == null) return '—';
    try {
      return DateFormat('dd MMM yyyy, hh:mm a').format(timestamp!.toLocal());
    } catch (_) {
      return '—';
    }
  }
}

/// Provider Call Logs Section
/// Displays all call log records associated with the selected provider made
/// on or after their latest paymentDate from Firestore `callLogs` collection.
class ProviderCallLogsSection extends StatefulWidget {
  final String providerId;
  final String? providerUid;
  final Map<String, dynamic>? providerData;
  final DateTime? paymentDate;
  final Stream<List<ProviderCallLogItem>>? callLogsStream;
  final FirebaseFirestore? firestore;

  const ProviderCallLogsSection({
    super.key,
    String? providerId,
    String? providerUid,
    this.providerData,
    this.paymentDate,
    this.callLogsStream,
    this.firestore,
  })  : providerId = providerId ?? providerUid ?? '',
        providerUid = providerUid ?? providerId;

  @override
  State<ProviderCallLogsSection> createState() => _ProviderCallLogsSectionState();
}

class _ProviderCallLogsSectionState extends State<ProviderCallLogsSection> {
  late Stream<List<ProviderCallLogItem>> _stream;
  int _currentPage = 0;
  int _pageSize = 10;
  DateTime? _asyncPaymentDate;
  bool _isFetchingPaymentDate = false;

  @override
  void initState() {
    super.initState();
    _initOrUpdateStream();
  }

  @override
  void didUpdateWidget(covariant ProviderCallLogsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providerId != widget.providerId ||
        oldWidget.providerUid != widget.providerUid ||
        oldWidget.paymentDate != widget.paymentDate ||
        oldWidget.providerData != widget.providerData ||
        oldWidget.callLogsStream != widget.callLogsStream) {
      _initOrUpdateStream();
      _currentPage = 0;
    }
  }

  DateTime? get _effectivePaymentDate {
    if (widget.paymentDate != null) return widget.paymentDate;
    if (widget.providerData != null &&
        widget.providerData!.containsKey('paymentDate')) {
      return ProviderCallLogItem._parseTimestamp(
        widget.providerData!['paymentDate'],
      );
    }
    return _asyncPaymentDate;
  }

  DateTime? _resolveImmediatePaymentDate() {
    if (widget.paymentDate != null) return widget.paymentDate;
    if (widget.providerData != null &&
        widget.providerData!.containsKey('paymentDate')) {
      return ProviderCallLogItem._parseTimestamp(
        widget.providerData!['paymentDate'],
      );
    }
    return null;
  }

  void _initOrUpdateStream() {
    final immediateDate = _resolveImmediatePaymentDate();
    if (immediateDate != null ||
        widget.callLogsStream != null ||
        widget.providerData != null) {
      _stream = _buildCallLogsStream(immediateDate);
    } else if (widget.providerId.trim().isNotEmpty) {
      _fetchPaymentDateAndBuildStream();
    } else {
      _stream = Stream.value(const <ProviderCallLogItem>[]);
    }
  }

  void _fetchPaymentDateAndBuildStream() {
    setState(() {
      _isFetchingPaymentDate = true;
    });

    try {
      final fs = widget.firestore ?? FirebaseFirestore.instance;
      fs
          .collection('users')
          .doc(widget.providerId.trim())
          .get()
          .then((doc) {
        if (!mounted) return;
        DateTime? fetchedDate;
        if (doc.exists) {
          fetchedDate = ProviderCallLogItem._parseTimestamp(
            doc.data()?['paymentDate'],
          );
        }
        setState(() {
          _asyncPaymentDate = fetchedDate;
          _isFetchingPaymentDate = false;
          _stream = _buildCallLogsStream(fetchedDate);
        });
      }).catchError((_) {
        if (!mounted) return;
        setState(() {
          _isFetchingPaymentDate = false;
          _stream = Stream.value(const <ProviderCallLogItem>[]);
        });
      });
    } catch (_) {
      setState(() {
        _isFetchingPaymentDate = false;
        _stream = Stream.value(const <ProviderCallLogItem>[]);
      });
    }
  }

  Stream<List<ProviderCallLogItem>> _buildCallLogsStream(DateTime? pDate) {
    if (widget.callLogsStream != null) {
      return widget.callLogsStream!.map((list) {
        if (pDate == null) {
          // Missing or null paymentDate: do not silently display incorrect records
          return const <ProviderCallLogItem>[];
        }

        final seenIds = <String>{};
        final filtered = <ProviderCallLogItem>[];

        for (final item in list) {
          if (!seenIds.add(item.id)) continue; // Ensure no duplicates
          // Show calls created on or after provider's paymentDate
          if (item.timestamp != null && !item.timestamp!.isBefore(pDate)) {
            filtered.add(item);
          }
        }

        // Descending chronological order (latest call first)
        filtered.sort((a, b) {
          if (a.timestamp == null && b.timestamp == null) return 0;
          if (a.timestamp == null) return 1;
          if (b.timestamp == null) return -1;
          return b.timestamp!.compareTo(a.timestamp!);
        });

        return filtered;
      });
    }

    final pid = widget.providerId.trim();
    if (pid.isEmpty || pDate == null) {
      return Stream.value(const <ProviderCallLogItem>[]);
    }

    try {
      final fs = widget.firestore ?? FirebaseFirestore.instance;

      final uid = widget.providerData?['uid']?.toString().trim();
      final docId = (widget.providerData?['id'] ?? widget.providerData?['docId'])
          ?.toString()
          .trim();
      final Set<String> ids = {
        pid,
        if (uid != null && uid.isNotEmpty) uid,
        if (docId != null && docId.isNotEmpty) docId,
      };

      Query<Map<String, dynamic>> query = fs.collection('callLogs');
      if (ids.length == 1) {
        query = query.where('businessId', isEqualTo: ids.first);
      } else {
        query = query.where('businessId', whereIn: ids.toList());
      }

      return query.snapshots().map((snapshot) {
        final seenIds = <String>{};
        final list = <ProviderCallLogItem>[];

        for (final doc in snapshot.docs) {
          if (!seenIds.add(doc.id)) continue; // Ensure no duplicate call records

          final item = ProviderCallLogItem.fromFirestore(doc);

          // Filtering: Show calls created on or after that provider's paymentDate.
          // Do not include calls before the latest paymentDate.
          if (item.timestamp != null && !item.timestamp!.isBefore(pDate)) {
            list.add(item);
          }
        }

        // Descending chronological order (latest call first)
        list.sort((a, b) {
          if (a.timestamp == null && b.timestamp == null) return 0;
          if (a.timestamp == null) return 1;
          if (b.timestamp == null) return -1;
          return b.timestamp!.compareTo(a.timestamp!);
        });

        return list;
      });
    } catch (_) {
      return Stream.value(const <ProviderCallLogItem>[]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final paymentDate = _effectivePaymentDate;

    // Handle missing or null paymentDate safely before rendering call records
    if (_isFetchingPaymentDate) {
      return _buildLoadingState();
    }

    if (paymentDate == null) {
      return _buildNoPaymentDateState();
    }

    return StreamBuilder<List<ProviderCallLogItem>>(
      stream: _stream,
      builder: (context, snapshot) {
        // 1. Loading State
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _buildLoadingState();
        }

        // 2. Error State
        if (snapshot.hasError) {
          return _buildErrorState(snapshot.error.toString());
        }

        final items = snapshot.data ?? const <ProviderCallLogItem>[];

        // 3. Empty State
        if (items.isEmpty) {
          return _buildEmptyState(paymentDate);
        }

        // 4. Data Table with Pagination
        final totalItems = items.length;
        final totalPages = (totalItems / _pageSize).ceil();
        if (_currentPage >= totalPages && totalPages > 0) {
          _currentPage = totalPages - 1;
        }

        final startIndex = _currentPage * _pageSize;
        final endIndex = min(startIndex + _pageSize, totalItems);
        final pageItems = items.sublist(startIndex, endIndex);

        return Container(
          key: const ValueKey('provider_call_logs_content'),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Summary Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runAlignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Call Log Records',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$totalItems ${totalItems == 1 ? 'Record' : 'Records'}',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0284C7),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'After ${DateFormat('dd MMM yyyy').format(paymentDate.toLocal())}',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF059669),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Live Data',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),

              // Desktop DataTable or Mobile Cards
              if (!isMobile)
                _buildDesktopTable(pageItems, startIndex)
              else
                _buildMobileCards(pageItems, startIndex),

              // Pagination Footer
              if (totalItems > 10) ...[
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                _buildPaginationBar(
                  startIndex: startIndex + 1,
                  endIndex: endIndex,
                  totalItems: totalItems,
                  totalPages: totalPages,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  /// Desktop / Tablet DataTable
  Widget _buildDesktopTable(
    List<ProviderCallLogItem> pageItems,
    int startIndex,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 850),
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
          dataRowMaxHeight: 58,
          columnSpacing: 24,
          horizontalMargin: 20,
          columns: [
            DataColumn(
              label: Text(
                'Sl. No.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF475569),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Customer Name',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF475569),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Customer Number',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF475569),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Service Provider',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF475569),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Sales Status',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF475569),
                ),
              ),
            ),
            DataColumn(
              label: Text(
                'Customer',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF475569),
                ),
              ),
            ),
          ],
          rows: List.generate(pageItems.length, (index) {
            final item = pageItems[index];
            final slNo = startIndex + index + 1;

            final nameDisplay = _formatCleanText(item.customerName);
            final phoneDisplay = _formatCleanText(item.customerPhone);

            return DataRow(
              cells: [
                // 1. Sl. No. (dynamically generated based on displayed list)
                DataCell(
                  Text(
                    '$slNo',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),

                // 2. Customer Name (Firebase field: customerName)
                DataCell(
                  Text(
                    nameDisplay,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: nameDisplay != '—'
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: nameDisplay != '—'
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ),

                // 3. Customer Number (Firebase field: customerPhone)
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SelectableText(
                        phoneDisplay,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: phoneDisplay != '—'
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: phoneDisplay != '—'
                              ? const Color(0xFF334155)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                      if (phoneDisplay != '—') ...[
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(
                            Icons.copy_rounded,
                            size: 14,
                            color: Color(0xFF94A3B8),
                          ),
                          tooltip: 'Copy Phone',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => _copyPhone(item.rawCustomerPhone),
                        ),
                      ],
                    ],
                  ),
                ),

                // 4. Service Provider (Firebase field: feedbackStatus)
                DataCell(
                  _buildStatusBadge(
                    item.feedbackStatus,
                    _getFeedbackBadgeColor,
                  ),
                ),

                // 5. Sales Status (Firebase field: status)
                DataCell(
                  _buildStatusBadge(
                    item.salesStatus,
                    _getSalesStatusBadgeColor,
                  ),
                ),

                // 6. Customer (Firebase field: userResponseFeedback)
                DataCell(
                  _buildStatusBadge(
                    item.userResponseFeedback,
                    _getCustomerFeedbackColor,
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  /// Mobile Cards List (< 720px)
  Widget _buildMobileCards(
    List<ProviderCallLogItem> pageItems,
    int startIndex,
  ) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: pageItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = pageItems[index];
        final slNo = startIndex + index + 1;

        final nameDisplay = _formatCleanText(item.customerName);
        final phoneDisplay = _formatCleanText(item.customerPhone);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Sl. No. + Customer Name + Copy Action
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '#$slNo',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      nameDisplay,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: nameDisplay != '—'
                            ? const Color(0xFF0F172A)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                  if (phoneDisplay != '—')
                    IconButton(
                      icon: const Icon(
                        Icons.copy_rounded,
                        size: 15,
                        color: Color(0xFF64748B),
                      ),
                      tooltip: 'Copy Phone',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => _copyPhone(item.rawCustomerPhone),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Customer Number Row
              Row(
                children: [
                  const Icon(
                    Icons.phone_rounded,
                    size: 14,
                    color: Color(0xFF64748B),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    phoneDisplay,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: phoneDisplay != '—'
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: phoneDisplay != '—'
                          ? const Color(0xFF334155)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Status Badges: Service Provider, Sales Status, Customer
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Service Provider: ',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      _buildStatusBadge(
                        item.feedbackStatus,
                        _getFeedbackBadgeColor,
                      ),
                    ],
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Sales Status: ',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      _buildStatusBadge(
                        item.salesStatus,
                        _getSalesStatusBadgeColor,
                      ),
                    ],
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Customer: ',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      _buildStatusBadge(
                        item.userResponseFeedback,
                        _getCustomerFeedbackColor,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatCleanText(String? value) {
    if (value == null) return '—';
    final str = value.trim();
    if (str.isEmpty ||
        str == '—' ||
        str.toLowerCase() == 'n/a' ||
        str.toLowerCase() == 'null') {
      return '—';
    }
    return str;
  }

  /// Status badge builder displaying actual Firestore values, or '—' if empty/null
  Widget _buildStatusBadge(
    String status,
    Color Function(String) colorResolver,
  ) {
    final cleanStatus = _formatCleanText(status);
    if (cleanStatus == '—') {
      return Text(
        '—',
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF94A3B8),
        ),
      );
    }

    final color = colorResolver(cleanStatus);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        cleanStatus, // Actual Firestore value
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Color _getFeedbackBadgeColor(String status) {
    final norm = status.trim().toLowerCase();
    if (norm == 'completed' ||
        norm == 'converted' ||
        norm == 'connected' ||
        norm == 'interested' ||
        norm == 'satisfied' ||
        norm == 'won' ||
        norm == 'yes') {
      return const Color(0xFF059669); // Emerald green
    }
    if (norm == 'pending' ||
        norm == 'in_progress' ||
        norm == 'callback' ||
        norm == 'ringing' ||
        norm == 'follow_up' ||
        norm == 'open') {
      return const Color(0xFFD97706); // Amber
    }
    if (norm == 'failed' ||
        norm == 'rejected' ||
        norm == 'not converted' ||
        norm == 'not converetd' ||
        norm == 'lost' ||
        norm == 'declined' ||
        norm == 'cancelled' ||
        norm == 'no') {
      return const Color(0xFFDC2626); // Red
    }
    return const Color(0xFF64748B); // Slate
  }

  Color _getSalesStatusBadgeColor(String status) {
    final norm = status.trim().toLowerCase();
    if (norm == 'won' ||
        norm == 'success' ||
        norm == 'converted' ||
        norm == 'closed') {
      return const Color(0xFF059669); // Emerald green
    }
    if (norm == 'contacted' ||
        norm == 'open' ||
        norm == 'follow_up' ||
        norm == 'pending' ||
        norm == 'enquiry') {
      return const Color(0xFF0284C7); // Sky blue
    }
    if (norm == 'lost' || norm == 'rejected' || norm == 'cancelled') {
      return const Color(0xFFDC2626); // Red
    }
    return const Color(0xFF6366F1); // Indigo
  }

  Color _getCustomerFeedbackColor(String status) {
    final norm = status.trim().toLowerCase();
    if (norm == 'interested' ||
        norm == 'converted' ||
        norm == 'positive' ||
        norm == 'happy' ||
        norm == 'satisfied' ||
        norm == 'agreed' ||
        norm == 'connected' ||
        norm == 'answered') {
      return const Color(0xFF059669); // Emerald green
    }
    if (norm == 'neutral' ||
        norm == 'callback' ||
        norm == 'pending' ||
        norm == 'thinking' ||
        norm == 'follow_up') {
      return const Color(0xFFD97706); // Amber
    }
    if (norm == 'not interested' ||
        norm == 'rejected' ||
        norm == 'negative' ||
        norm == 'disconnected' ||
        norm == 'declined' ||
        norm == 'busy' ||
        norm == 'wrong number' ||
        norm == 'not reachable') {
      return const Color(0xFFDC2626); // Red
    }
    return const Color(0xFF6366F1); // Indigo
  }

  /// Pagination Footer Bar
  Widget _buildPaginationBar({
    required int startIndex,
    required int endIndex,
    required int totalItems,
    required int totalPages,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Showing $startIndex–$endIndex of $totalItems records',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Per page: ',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
              ),
              DropdownButton<int>(
                value: _pageSize,
                underline: const SizedBox.shrink(),
                items: const [10, 25, 50].map((size) {
                  return DropdownMenuItem<int>(
                    value: size,
                    child: Text(
                      '$size',
                      style: GoogleFonts.poppins(fontSize: 12),
                    ),
                  );
                }).toList(),
                onChanged: (newSize) {
                  if (newSize != null) {
                    setState(() {
                      _pageSize = newSize;
                      _currentPage = 0;
                    });
                  }
                },
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const ValueKey('provider_call_logs_prev_btn'),
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                onPressed: _currentPage > 0
                    ? () => setState(() => _currentPage--)
                    : null,
                tooltip: 'Previous Page',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              Text(
                '${_currentPage + 1} / $totalPages',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF334155),
                ),
              ),
              IconButton(
                key: const ValueKey('provider_call_logs_next_btn'),
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                onPressed: _currentPage < totalPages - 1
                    ? () => setState(() => _currentPage++)
                    : null,
                tooltip: 'Next Page',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Safe State Card when paymentDate is missing or null
  Widget _buildNoPaymentDateState() {
    return Container(
      key: const ValueKey('provider_call_logs_no_payment_date_state'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0xFFFEF3C7),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_busy_rounded,
              size: 32,
              color: Color(0xFFD97706),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No Payment Date Recorded',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(
              'Call logs are only displayed for calls made on or after the provider\'s latest payment date. No payment date is recorded for this provider.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: const Color(0xFF64748B),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Empty State Card when provider has a paymentDate but no calls after it
  Widget _buildEmptyState([DateTime? paymentDate]) {
    final dateStr = paymentDate != null
        ? DateFormat('dd MMM yyyy').format(paymentDate.toLocal())
        : null;

    return Container(
      key: const ValueKey('provider_call_logs_empty_state'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.phone_missed_rounded,
              size: 32,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'No Call Logs Found',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Text(
              dateStr != null
                  ? 'There are no call log records associated with this provider after their payment date ($dateStr).'
                  : 'There are no call log records associated with this provider yet.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: const Color(0xFF64748B),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Error State Card
  Widget _buildErrorState(String error) {
    return Container(
      key: const ValueKey('provider_call_logs_error_state'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 34,
            color: Color(0xFFEF4444),
          ),
          const SizedBox(height: 10),
          Text(
            'Error Loading Provider Call Logs',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF991B1B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            error,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: const Color(0xFFB91C1C),
            ),
          ),
        ],
      ),
    );
  }

  /// Loading State Card
  Widget _buildLoadingState() {
    return Container(
      key: const ValueKey('provider_call_logs_loading_state'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Color(0xFF0284C7),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Loading provider call logs...',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  void _copyPhone(String phone) {
    if (phone.isEmpty) return;
    Clipboard.setData(ClipboardData(text: phone));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Phone copied: $phone'),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

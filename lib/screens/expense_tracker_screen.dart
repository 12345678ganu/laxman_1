import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../translations.dart';
import '../transaction_sync_service.dart';

enum FilterType { month, year, custom }

enum TransactionTypeFilter { all, income, expense }

class ExpenseTrackerScreen extends StatefulWidget {
  const ExpenseTrackerScreen({super.key});

  @override
  State<ExpenseTrackerScreen> createState() => _ExpenseTrackerScreenState();
}

class _ExpenseTrackerScreenState extends State<ExpenseTrackerScreen> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _otherCategoryController =
      TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _deleteReasonController = TextEditingController();

  final List<String> _expenseCategories = [
    'seeds',
    'labor',
    'fertilizer',
    'pesticides',
    'machinery',
    'transport',
    'irrigation',
    'other',
  ];
  final List<String> _incomeCategories = [
    'crop_sale',
    'government_subsidy',
    'equipment_rental',
    'livestock_sale',
    'other_income',
    'other',
  ];

  final _firestore = FirebaseFirestore.instance;
  final _user = FirebaseAuth.instance.currentUser;

  FilterType _activeFilter = FilterType.month;
  TransactionTypeFilter _typeFilter = TransactionTypeFilter.all;
  DateTime _selectedMonthYear = DateTime.now();
  DateTimeRange? _customRange;

  final Set<String> _selectedIds = {};
  bool _isSelectionMode = false;
  bool _isSearching = false;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _syncAutomaticTransactions();
      if (mounted) await _checkDailyRecord();
    });
  }

  Future<void> _syncAutomaticTransactions() async {
    final email = _user?.email;
    if (email == null || email.isEmpty) return;

    final cropSales = await _firestore
        .collection('farmer_orders')
        .where('farmerEmail', isEqualTo: email)
        .where(
          'status',
          whereIn: [
            'Shipping',
            'Shipped',
            'Delivered',
            'Completed',
            'Received',
          ],
        )
        .get();

    for (final doc in cropSales.docs) {
      await TransactionSyncService.safelyRecordCropSaleIncome(
        farmerEmail: email,
        orderId: doc.id,
        order: doc.data(),
      );
    }

    final storePurchases = await _firestore
        .collection('orders')
        .where('buyerEmail', isEqualTo: email)
        .where(
          'status',
          whereIn: ['Ready to Pickup', 'Accepted', 'Completed', 'Delivered'],
        )
        .get();

    for (final doc in storePurchases.docs) {
      await TransactionSyncService.safelyRecordStorePurchaseExpense(
        orderId: doc.id,
        order: doc.data(),
      );
    }
  }

  Future<void> _checkDailyRecord() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    final snapshot = await _firestore
        .collection('users')
        .doc(_user?.email)
        .collection('transactions')
        .where('timestamp', isGreaterThanOrEqualTo: startOfDay)
        .where('timestamp', isLessThan: endOfDay)
        .where('isDeleted', isEqualTo: false) // Only count non-deleted records
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) {
      _showDailyReminder();
    }
  }

  void _showDailyReminder() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            const Icon(Icons.notification_important, color: Color(0xFF4A6D41)),
            const SizedBox(width: 10),
            Text(AppTranslations.translate(context, 'daily_reminder')),
          ],
        ),
        content: Text(
          AppTranslations.translate(context, 'daily_reminder_message'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppTranslations.translate(context, 'later').toUpperCase(),
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4A6D41),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _showAddDialog();
            },
            child: Text(
              AppTranslations.translate(context, 'add_now').toUpperCase(),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _resetAllFilters() {
    setState(() {
      _activeFilter = FilterType.month;
      _typeFilter = TransactionTypeFilter.all;
      _selectedMonthYear = DateTime.now();
      _customRange = null;
      _isSearching = false;
      _searchQuery = "";
      _searchController.clear();
    });
  }

  Future<void> _exportAndSharePDF(
    List<DocumentSnapshot> docs,
    String farmerName,
    double totalIn,
    double totalOut,
  ) async {
    final pdf = pw.Document();
    final lang = Localizations.localeOf(context).languageCode;
    final net = totalIn - totalOut;
    final isProfit = net >= 0;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  AppTranslations.translateForLocale(
                    lang,
                    'farming_financial_report',
                  ),
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(DateFormat('dd/MM/yyyy').format(DateTime.now())),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            '${AppTranslations.translateForLocale(lang, 'farmer_name')}: $farmerName',
            style: pw.TextStyle(fontSize: 14),
          ),
          pw.Divider(),
          pw.SizedBox(height: 20),

          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.green800),
            cellAlignment: pw.Alignment.centerLeft,
            headers: [
              AppTranslations.translateForLocale(lang, 'date_label'),
              AppTranslations.translateForLocale(lang, 'type'),
              AppTranslations.translateForLocale(lang, 'crop_type'),
              AppTranslations.translateForLocale(lang, 'amount'),
              AppTranslations.translateForLocale(lang, 'status'),
            ],
            data: docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final date = (data['timestamp'] as Timestamp).toDate();
              final bool isDeleted = data['isDeleted'] ?? false;
              return [
                DateFormat('dd/MM/yy').format(date),
                data['isIncome']
                    ? AppTranslations.translateForLocale(lang, 'income')
                    : AppTranslations.translateForLocale(lang, 'expense'),
                data['category'].toString().toUpperCase(),
                "INR ${data['amount']}",
                isDeleted
                    ? '${AppTranslations.translateForLocale(lang, 'deleted').toUpperCase()} (${data['deleteReason']})'
                    : AppTranslations.translateForLocale(lang, 'active'),
              ];
            }).toList(),
          ),

          pw.SizedBox(height: 30),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  AppTranslations.translateForLocale(
                    lang,
                    'summary_active_records',
                  ),
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 5),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      AppTranslations.translateForLocale(lang, 'total_income'),
                    ),
                    pw.Text(
                      "INR ${totalIn.toStringAsFixed(2)}",
                      style: pw.TextStyle(color: PdfColors.green),
                    ),
                  ],
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      AppTranslations.translateForLocale(lang, 'total_expense'),
                    ),
                    pw.Text(
                      "INR ${totalOut.toStringAsFixed(2)}",
                      style: pw.TextStyle(color: PdfColors.red),
                    ),
                  ],
                ),
                pw.Divider(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      AppTranslations.translateForLocale(lang, 'final_balance'),
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      'INR ${net.abs().toStringAsFixed(2)} ${isProfit ? '(${AppTranslations.translateForLocale(lang, 'profit')})' : '(${AppTranslations.translateForLocale(lang, 'loss')})'}',
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        color: isProfit ? PdfColors.green : PdfColors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.Footer(
            padding: const pw.EdgeInsets.only(top: 20),
            trailing: pw.Text(
              AppTranslations.translateForLocale(
                lang,
                'generated_via_expense_tracker',
              ),
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey),
            ),
          ),
        ],
      ),
    );

    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename:
          'Farm_Report_${farmerName}_${DateFormat('dd_MM_yy').format(DateTime.now())}.pdf',
    );
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _isSelectionMode = false;
      } else {
        _selectedIds.add(id);
        _isSelectionMode = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _firestore.collection('users').doc(_user?.email).snapshots(),
      builder: (context, userSnapshot) {
        String farmerName = userSnapshot.data?.data() != null
            ? userSnapshot.data!['name']
            : AppTranslations.translate(context, 'farmer_label');

        return StreamBuilder<QuerySnapshot>(
          stream: _firestore
              .collection('users')
              .doc(_user?.email)
              .collection('transactions')
              .orderBy('timestamp', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            final allDocs = snapshot.data?.docs ?? [];
            final filteredDocs = allDocs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              if (data['timestamp'] == null) return false;

              if (_searchQuery.isNotEmpty) {
                bool matchesTitle = data['title']
                    .toString()
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase());
                bool matchesCategory = data['category']
                    .toString()
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase());
                if (!matchesTitle && !matchesCategory) return false;
              }

              if (_typeFilter == TransactionTypeFilter.income &&
                  !data['isIncome']) {
                return false;
              }
              if (_typeFilter == TransactionTypeFilter.expense &&
                  data['isIncome']) {
                return false;
              }

              DateTime date = (data['timestamp'] as Timestamp).toDate();
              if (_activeFilter == FilterType.month) {
                return date.month == _selectedMonthYear.month &&
                    date.year == _selectedMonthYear.year;
              }
              if (_activeFilter == FilterType.year) {
                return date.year == _selectedMonthYear.year;
              }
              if (_activeFilter == FilterType.custom && _customRange != null) {
                return date.isAfter(_customRange!.start) &&
                    date.isBefore(
                      _customRange!.end.add(const Duration(days: 1)),
                    );
              }
              return true;
            }).toList();

            double totalIn = 0;
            double totalOut = 0;
            for (var doc in filteredDocs) {
              final data = doc.data() as Map<String, dynamic>;
              // 📍 Only add to totals if NOT deleted
              if (data['isDeleted'] == false || data['isDeleted'] == null) {
                double amt = (data['amount'] as num).toDouble();
                data['isIncome'] ? totalIn += amt : totalOut += amt;
              }
            }

            return Scaffold(
              appBar: AppBar(
                backgroundColor: _isSelectionMode
                    ? Colors.red[800]
                    : const Color(0xFF4A6D41),
                foregroundColor: Colors.white,
                title: _isSearching
                    ? TextField(
                        controller: _searchController,
                        autofocus: true,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: AppTranslations.translate(
                            context,
                            'search_category_or_items',
                          ),
                          hintStyle: const TextStyle(color: Colors.white70),
                          border: InputBorder.none,
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      )
                    : Text(
                        _isSelectionMode
                            ? '${_selectedIds.length} ${AppTranslations.translate(context, 'selected')}'
                            : AppTranslations.translate(
                                context,
                                'farming_accounts',
                              ),
                      ),
                actions: [
                  if (_isSelectionMode)
                    IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: _confirmBatchDeletion,
                    )
                  else ...[
                    if (_typeFilter != TransactionTypeFilter.all ||
                        _searchQuery.isNotEmpty ||
                        _activeFilter != FilterType.month)
                      IconButton(
                        icon: const Icon(Icons.rotate_left),
                        tooltip: AppTranslations.translate(
                          context,
                          'reset_filters',
                        ),
                        onPressed: _resetAllFilters,
                      ),
                    IconButton(
                      icon: Icon(_isSearching ? Icons.close : Icons.search),
                      onPressed: () => setState(() {
                        _isSearching = !_isSearching;
                        if (!_isSearching) {
                          _searchQuery = "";
                          _searchController.clear();
                        }
                      }),
                    ),
                    IconButton(
                      icon: const Icon(Icons.share),
                      onPressed: () => _exportAndSharePDF(
                        filteredDocs,
                        farmerName,
                        totalIn,
                        totalOut,
                      ),
                    ),
                  ],
                ],
              ),
              body: Column(
                children: [
                  _buildHeader(farmerName),
                  _buildFilterSelector(),
                  _buildProfitCard(totalIn, totalOut, totalIn - totalOut),
                  if (_typeFilter != TransactionTypeFilter.all)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: ActionChip(
                        avatar: const Icon(Icons.clear, size: 16),
                        label: Text(
                          '${AppTranslations.translate(context, 'showing')}: ${_typeFilter == TransactionTypeFilter.income ? AppTranslations.translate(context, 'incomes_only') : AppTranslations.translate(context, 'expenses_only')}',
                        ),
                        onPressed: () => setState(
                          () => _typeFilter = TransactionTypeFilter.all,
                        ),
                      ),
                    ),
                  Expanded(
                    child: filteredDocs.isEmpty
                        ? Center(
                            child: Text(
                              AppTranslations.translate(
                                context,
                                'no_records_found',
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filteredDocs.length,
                            itemBuilder: (context, index) {
                              final doc = filteredDocs[index];
                              final isSelected = _selectedIds.contains(doc.id);
                              return InkWell(
                                onLongPress: () => _toggleSelection(doc.id),
                                onTap: () {
                                  if (_isSelectionMode) {
                                    _toggleSelection(doc.id);
                                  } else if (!(doc['isDeleted'] ?? false)) {
                                    _confirmSingleDeletion(doc.id);
                                  }
                                },
                                child: Container(
                                  color: isSelected
                                      ? Colors.green.withValues(alpha: 0.1)
                                      : null,
                                  child: _buildTransactionItem(doc, isSelected),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
              floatingActionButton: _isSelectionMode
                  ? null
                  : FloatingActionButton(
                      backgroundColor: const Color(0xFF4A6D41),
                      onPressed: _showAddDialog,
                      child: const Icon(Icons.add, color: Colors.white),
                    ),
            );
          },
        );
      },
    );
  }

  // --- DELETE LOGIC ---

  void _confirmSingleDeletion(String id) {
    _deleteReasonController.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppTranslations.translate(context, 'delete_record')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppTranslations.translate(context, 'delete_record_message')),
            const SizedBox(height: 10),
            TextField(
              controller: _deleteReasonController,
              decoration: InputDecoration(
                labelText: AppTranslations.translate(
                  context,
                  'reason_required',
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppTranslations.translate(context, 'cancel').toUpperCase(),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (_deleteReasonController.text.trim().isEmpty) return;
              _performDelete([id], _deleteReasonController.text.trim());
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(
              AppTranslations.translate(context, 'delete').toUpperCase(),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmBatchDeletion() {
    _deleteReasonController.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${AppTranslations.translate(context, 'delete_records')} ${_selectedIds.length}?',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppTranslations.translate(context, 'delete_records_message')),
            const SizedBox(height: 10),
            TextField(
              controller: _deleteReasonController,
              decoration: InputDecoration(
                labelText: AppTranslations.translate(context, 'reason_label'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppTranslations.translate(context, 'cancel').toUpperCase(),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (_deleteReasonController.text.trim().isEmpty) return;
              _performDelete(
                _selectedIds.toList(),
                _deleteReasonController.text.trim(),
              );
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(
              AppTranslations.translate(context, 'delete_all').toUpperCase(),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _performDelete(List<String> ids, String reason) async {
    final batch = _firestore.batch();
    for (var id in ids) {
      batch.update(
        _firestore
            .collection('users')
            .doc(_user?.email)
            .collection('transactions')
            .doc(id),
        {
          'isDeleted': true,
          'deleteReason': reason,
          'deletedAt': Timestamp.now(),
        },
      );
    }
    await batch.commit();
    setState(() {
      _selectedIds.clear();
      _isSelectionMode = false;
    });
  }

  // --- UI HELPER WIDGETS ---

  Widget _buildHeader(String name) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: const Color(0xFF4A6D41),
          child: Text(
            name.isNotEmpty ? name[0].toUpperCase() : "F",
            style: const TextStyle(color: Colors.white),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '${AppTranslations.translate(context, 'welcome')} $name!',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF4A6D41),
          ),
        ),
      ],
    ),
  );

  Widget _buildProfitCard(double inVal, double outVal, double net) {
    bool isProfit = net >= 0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: () =>
                    setState(() => _typeFilter = TransactionTypeFilter.income),
                child: _cardSub(
                  AppTranslations.translate(context, 'income'),
                  inVal,
                  Colors.green,
                  _typeFilter == TransactionTypeFilter.income,
                ),
              ),
              GestureDetector(
                onTap: () =>
                    setState(() => _typeFilter = TransactionTypeFilter.expense),
                child: _cardSub(
                  AppTranslations.translate(context, 'expense'),
                  outVal,
                  Colors.red,
                  _typeFilter == TransactionTypeFilter.expense,
                ),
              ),
            ],
          ),
          const Divider(height: 30),
          GestureDetector(
            onTap: () =>
                setState(() => _typeFilter = TransactionTypeFilter.all),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isProfit
                      ? AppTranslations.translate(context, 'in_profit')
                      : AppTranslations.translate(context, 'in_loss'),
                  style: TextStyle(
                    color: isProfit ? Colors.green : Colors.red,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                Text(
                  "₹${net.abs().toStringAsFixed(2)}",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: isProfit ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardSub(String label, double val, Color col, bool isActive) =>
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isActive ? col.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isActive ? Border.all(color: col) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 10),
            ),
            Text(
              "₹${val.toStringAsFixed(0)}",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: col,
              ),
            ),
          ],
        ),
      );

  Widget _buildFilterSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      child: Row(
        children: [
          _filterBtn(
            AppTranslations.translate(context, 'month'),
            FilterType.month,
          ),
          _filterBtn(
            AppTranslations.translate(context, 'year'),
            FilterType.year,
          ),
          _filterBtn(
            AppTranslations.translate(context, 'custom'),
            FilterType.custom,
          ),
        ],
      ),
    );
  }

  Widget _filterBtn(String label, FilterType type) {
    bool isSelected = _activeFilter == type;
    return Expanded(
      child: InkWell(
        onTap: () async {
          setState(() => _activeFilter = type);
          if (type == FilterType.custom) {
            final range = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            if (range != null) setState(() => _customRange = range);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF4A6D41) : Colors.grey[200],
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.black,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTransactionItem(DocumentSnapshot doc, bool selected) {
    final data = doc.data() as Map<String, dynamic>;
    bool isInc = data['isIncome'];
    bool isDeleted = data['isDeleted'] ?? false;
    DateTime date = (data['timestamp'] as Timestamp).toDate();
    String formattedDate = DateFormat('dd MMM yyyy, hh:mm a').format(date);

    return Opacity(
      opacity: isDeleted ? 0.5 : 1.0,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isDeleted
              ? Colors.grey[200]
              : (isInc ? Colors.green[50] : Colors.red[50]),
          child: Icon(
            isDeleted
                ? Icons.delete_outline
                : (isInc ? Icons.arrow_downward : Icons.arrow_upward),
            color: isDeleted
                ? Colors.grey
                : (isInc ? Colors.green : Colors.red),
            size: 20,
          ),
        ),
        title: Text(
          AppTranslations.translate(
            context,
            data['category'].toString(),
          ).toUpperCase(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: isDeleted ? Colors.grey : const Color(0xFF4A6D41),
            decoration: isDeleted ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              data['title'],
              style: TextStyle(
                color: Colors.black87,
                fontSize: 14,
                decoration: isDeleted ? TextDecoration.lineThrough : null,
              ),
            ),
            if (isDeleted)
              Text(
                '${AppTranslations.translate(context, 'reason_label')}: ${data['deleteReason']}',
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            Text(
              formattedDate,
              style: const TextStyle(color: Colors.grey, fontSize: 11),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              "₹${data['amount']}",
              style: TextStyle(
                color: isDeleted
                    ? Colors.grey
                    : (isInc ? Colors.green : Colors.red),
                fontWeight: FontWeight.bold,
                fontSize: 16,
                decoration: isDeleted ? TextDecoration.lineThrough : null,
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: Colors.blue, size: 16),
          ],
        ),
      ),
    );
  }

  void _showAddDialog() {
    bool incomeMode = false;
    String? cat;
    DateTime selectedDate = DateTime.now();
    _amountController.clear();
    _titleController.clear();
    _otherCategoryController.clear();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: BoxDecoration(
            color: incomeMode ? Colors.green[50] : Colors.red[50],
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                incomeMode
                    ? AppTranslations.translate(context, 'add_new_income')
                    : AppTranslations.translate(context, 'add_new_expense'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: incomeMode ? Colors.green[900] : Colors.red[900],
                ),
              ),
              const SizedBox(height: 15),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ChoiceChip(
                    label: Text(AppTranslations.translate(context, 'expense')),
                    selected: !incomeMode,
                    selectedColor: Colors.red[200],
                    onSelected: (s) => setModalState(() {
                      incomeMode = false;
                      cat = null;
                    }),
                  ),
                  const SizedBox(width: 20),
                  ChoiceChip(
                    label: Text(AppTranslations.translate(context, 'income')),
                    selected: incomeMode,
                    selectedColor: Colors.green[200],
                    onSelected: (s) => setModalState(() {
                      incomeMode = true;
                      cat = null;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setModalState(() => selectedDate = picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${AppTranslations.translate(context, 'date_label')}: ${DateFormat('dd/MM/yyyy').format(selectedDate)}',
                      ),
                      const Icon(Icons.calendar_today, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: AppTranslations.translate(context, 'amount'),
                  border: const OutlineInputBorder(),
                  fillColor: Colors.white,
                  filled: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: cat,
                hint: Text(
                  AppTranslations.translate(context, 'select_category'),
                ),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  fillColor: Colors.white,
                  filled: true,
                ),
                items: (incomeMode ? _incomeCategories : _expenseCategories)
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(
                          AppTranslations.translate(context, c).toUpperCase(),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setModalState(() => cat = v),
              ),
              if (cat == 'other') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _otherCategoryController,
                  decoration: InputDecoration(
                    labelText: AppTranslations.translate(
                      context,
                      'type_category_name',
                    ),
                    hintText: AppTranslations.translate(
                      context,
                      'category_hint_example',
                    ),
                    border: const OutlineInputBorder(),
                    fillColor: Colors.white,
                    filled: true,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: AppTranslations.translate(context, 'description'),
                  border: const OutlineInputBorder(),
                  fillColor: Colors.white,
                  filled: true,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  if (_amountController.text.isEmpty || cat == null) return;

                  String finalCategory =
                      (cat == 'other' &&
                          _otherCategoryController.text.isNotEmpty)
                      ? _otherCategoryController.text.trim()
                      : cat!;

                  await _firestore
                      .collection('users')
                      .doc(_user?.email)
                      .collection('transactions')
                      .add({
                        'title': _titleController.text.trim(),
                        'amount': double.parse(_amountController.text),
                        'category': finalCategory,
                        'isIncome': incomeMode,
                        'isDeleted': false, // 📍 Default to false
                        'timestamp': Timestamp.fromDate(selectedDate),
                      });
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: incomeMode
                      ? Colors.green[700]
                      : Colors.red[700],
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  AppTranslations.translate(
                    context,
                    'save_record',
                  ).toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

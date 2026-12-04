import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show rootBundle, FilteringTextInputFormatter;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// Mobile
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'dart:io';

// 👇 IMPORTANT (conditional import)
import 'pdf_stub.dart'
if (dart.library.html) 'pdf_web.dart';
// import analytics page
import 'analytics_page.dart';

class SalesReportPage extends StatefulWidget {

  final String storeId;
  final String storeName;
  final String storeTmZn;
  final String storePlace;
  final String salesReportKey;

  const SalesReportPage({
    super.key,
    required this.storeId,
    required this.storeName,
    required this.storeTmZn,
    required this.storePlace,
    required this.salesReportKey,
  });

  @override
  State<SalesReportPage> createState() =>
      _SalesReportPageState();
}

class _SalesReportPageState
    extends State<SalesReportPage> {
  //added for access key
  bool isAccessGranted = false;
  bool isCheckingAccess = true;

  final TextEditingController _keyController = TextEditingController();
  //
  bool isMonthlyReport = false;

  int startMonth = DateTime.now().month;
  int startYear = DateTime.now().year;

  int endMonth = DateTime.now().month;
  int endYear = DateTime.now().year;

  DateTime startDate =
  DateTime.now().subtract(
    const Duration(days: 1),
  );

  DateTime endDate = DateTime.now();

  bool loading = false;

  List<Map<String, dynamic>> itemSummaries = [];

  num grandTotal = 0;

  int totalBills = 0;
  num cashTotal = 0;
  num upiTotal = 0;
  final List<String> months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  late List<int> years;

  @override
  void initState() {
    super.initState();

    years = List.generate(
      5,
          (i) => DateTime.now().year - 2 + i,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      showAccessKeyDialog();
    });
  }
  ////////
  /// access key check
  ////////
  Future<void> showAccessKeyDialog() async {
    if (!mounted) return;

    // Existing stores without a configured key
    if (widget.salesReportKey.isEmpty) {
      setState(() {
        isCheckingAccess = false;
      });

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Access Key Not Configured'),
          content: const Text(
            'A Sales Report access key has not been configured for this store. '
                'Please contact the administrator.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: const Text('Go Back'),
            ),
          ],
        ),
      );

      return;
    }

    bool hasError = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Sales Report Access'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Enter your 4-digit access key to continue.',
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _keyController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 4,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: InputDecoration(
                      hintText: 'Enter 4-digit key',
                      counterText: '',
                      errorText: hasError
                          ? 'Incorrect access key'
                          : null,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    Navigator.of(context).pop();
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (_keyController.text ==
                        widget.salesReportKey) {
                      Navigator.of(dialogContext).pop(true);
                    } else {
                      setDialogState(() {
                        hasError = true;
                      });
                    }
                  },
                  child: const Text('Verify'),
                ),
              ],
            );
          },
        );
      },
    ).then((result) {
      if (!mounted) return;

      if (result == true) {
        setState(() {
          isAccessGranted = true;
          isCheckingAccess = false;
        });

        initializeSalesReport();
      } else {
        setState(() {
          isCheckingAccess = false;
        });
      }
    });
  }

  ///////////////////////////////////////////////////////
  /// MAIN INITIALIZATION
  ///////////////////////////////////////////////////////

  Future<void> initializeSalesReport() async {

    setState(() {

      loading = true;

      itemSummaries.clear();

      grandTotal = 0;

      totalBills = 0;
      cashTotal = 0;
      upiTotal = 0;
    });

    try {

      ///////////////////////////////////////////////////
      /// RUN ARCHIVAL PROCESS
      ///////////////////////////////////////////////////

      await Supabase.instance.client
          .rpc(
        'process_store_archival',
        params: {
          'p_store_id': widget.storeId,
          'v_tz': widget.storeTmZn,
        },
      )
          .timeout(
        const Duration(seconds: 20),
      );

      ///////////////////////////////////////////////////
      /// FETCH SALES REPORT
      ///////////////////////////////////////////////////

      await fetchSalesDataOnly();

    } catch (e) {

      debugPrint(
        'Sales report initialization error: $e',
      );

      if (mounted) {

        ScaffoldMessenger.of(context)
            .showSnackBar(
          const SnackBar(
            content: Text(
              'Failed to load sales report',
            ),
          ),
        );
      }

    } finally {

      if (mounted) {

        setState(() {
          loading = false;
        });
      }
    }
  }

  ///////////////////////////////////////////////////////
  /// FETCH SALES DATA
  ///////////////////////////////////////////////////////

  Future<void> fetchSalesDataOnly() async {

    dynamic response;

    if (isMonthlyReport) {

      final startMonthDate =
      DateTime(startYear, startMonth, 1);

      final endMonthDate =
      DateTime(endYear, endMonth, 1);

      final startMonthValue =
      DateFormat('yyyy-MM-01')
          .format(startMonthDate);

      final endMonthValue =
      DateFormat('yyyy-MM-01')
          .format(endMonthDate);

      response =
      await Supabase.instance.client.rpc(

        'get_sales_report_onmonthrange',

        params: {

          'p_store_id': widget.storeId,

          'p_start_month': startMonthValue,

          'p_end_month': endMonthValue,
        },
      );

    } else {

      final start =
      DateFormat('yyyy-MM-dd')
          .format(startDate);

      final end =
      DateFormat('yyyy-MM-dd')
          .format(endDate);

      response =
      await Supabase.instance.client.rpc(

        'get_sales_report_ondaterange',

        params: {

          'p_store_id': widget.storeId,

          'p_start_date': start,

          'p_end_date': end,
        },
      );
    }

    if (response == null || response.isEmpty) {

      if (mounted) {

        setState(() {

          itemSummaries = [];

          grandTotal = 0;

          totalBills = 0;
          cashTotal = 0;
          upiTotal = 0;
        });
      }

      return;
    }

    final summaryList =
    response.map<Map<String, dynamic>>(

          (row) {

        return {

          "name":
          row['product_name'] ?? 'Unknown',

          "qty":
          (row['total_qty'] as num?) ?? 0,

          "total":
          (row['total_sales'] as num?) ?? 0,
        };
      },
    ).toList();

    final firstRow = response.first;

    final revenue =
        (firstRow['total_revenue'] as num?) ?? 0;

    final bills =
        (firstRow['total_bills'] as num?) ?? 0;

    final cash =
        (firstRow['cash_total'] as num?) ?? 0;

    final upi =
        (firstRow['upi_total'] as num?) ?? 0;

    if (mounted) {

      setState(() {

        itemSummaries = summaryList;

        grandTotal = revenue;

        totalBills = bills.toInt();
        cashTotal = cash;
        upiTotal = upi;
      });
    }
  }

  ///////////////////////////////////////////////////////
  /// DATE RANGE PICKER
  ///////////////////////////////////////////////////////

  Future<void> pickDateRange() async {

    final now = DateTime.now();

    /////////////////////////////////////////////////////
    /// CURRENT MONTH - 2 MONTHS
    /////////////////////////////////////////////////////

    final firstAllowedDate = DateTime(
      now.year,
      now.month - 2,
      1,
    );

    final picked =
    await showDateRangePicker(

      context: context,

      firstDate: firstAllowedDate,

      lastDate: now,

      initialDateRange: DateTimeRange(
        start: startDate,
        end: endDate,
      ),
    );

    if (picked != null) {

      setState(() {

        startDate = picked.start;

        endDate = picked.end;
      });
      isMonthlyReport = false;
      await initializeSalesReport();
    }
  }

  /// MONTH range picker


  ///////////////////////////////////////////////////////
  /// PDF DOWNLOAD
  ///////////////////////////////////////////////////////

  Future<void> downloadPdf() async {

    final pdf = pw.Document();
    final Uint8List logoBytes =
    (await rootBundle.load('assets/images/product_logo.jpeg'))
        .buffer
        .asUint8List();

    final logo = pw.MemoryImage(logoBytes);

    pdf.addPage(

      pw.Page(

        pageFormat: PdfPageFormat.a4,

        build: (context) {

          return pw.Column(

            crossAxisAlignment:
            pw.CrossAxisAlignment.start,

            children: [

              pw.Row(

                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,

                crossAxisAlignment: pw.CrossAxisAlignment.center,

                children: [

                  pw.Text(

                    'Sales Report',

                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),

                  pw.Image(
                    logo,
                    width: 45,
                    height: 45,
                  ),

                ],

              ),

              pw.SizedBox(height: 4),

              pw.Text(

                '${widget.storeName}',

                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight:
                  pw.FontWeight.bold,
                  color: PdfColors.teal,
                ),
              ),

              pw.SizedBox(height: 8),

              pw.Text(

                isMonthlyReport

                    ? 'Month Range: '
                    '${months[startMonth - 1]} $startYear'
                    ' - '
                    '${months[endMonth - 1]} $endYear'

                    : 'Date Range: '
                    '${startDate.day}/${startDate.month}/${startDate.year}'
                    ' - '
                    '${endDate.day}/${endDate.month}/${endDate.year}',
              ),

              pw.SizedBox(height: 4),

              pw.Text(
                'Total Bills: $totalBills',
              ),

              pw.SizedBox(height: 6),

              pw.Text(
                'Cash Total: Rs. ${cashTotal.toStringAsFixed(2)}',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.Text(
                'UPI Total: Rs. ${upiTotal.toStringAsFixed(2)}',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 12),

              pw.Table.fromTextArray(

                headerStyle: pw.TextStyle(
                  fontWeight:
                  pw.FontWeight.bold,
                  color: PdfColors.white,
                ),

                headerDecoration:
                const pw.BoxDecoration(
                  color: PdfColors.red,
                ),

                headers: [
                  'Item Name',
                  'Qty',
                  'Total Rs',
                ],

                data: [

                  ...itemSummaries.map(

                        (item) => [

                      item['name'],

                      (item['qty'] as num)
                          .toStringAsFixed(3),

                      (item['total'] as num)
                          .toStringAsFixed(2),
                    ],
                  ),

                  [
                    'Total Revenue',
                    '',
                    'Rs. ${grandTotal.toStringAsFixed(2)}',
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );

    final Uint8List bytes =
    await pdf.save();

    final fileName =
        'sales_report_${widget.storeName}_${DateTime.now().millisecondsSinceEpoch}.pdf';

    if (kIsWeb) {

      downloadPdfWeb(
        bytes,
        fileName,
      );

    } else {

      final dir =
      await getApplicationDocumentsDirectory();

      final file = File(
        '${dir.path}/$fileName',
      );

      await file.writeAsBytes(bytes);

      await OpenFile.open(file.path);
    }
  }

  ///////////////////////////////////////////////////////
  /// PAYMENT SUMMARY ITEM
///////////////////////////////////////////////////////

  Widget _buildPaymentSummaryItem({
    required String title,
    required num amount,
    required IconData icon,
    required Color iconColor,
    required Color backgroundColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [

          ///////////////////////////////////////////////////
          /// ICON
          ///////////////////////////////////////////////////

          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 25,
            ),
          ),

          const SizedBox(width: 10),

          ///////////////////////////////////////////////////
          /// TEXT
          ///////////////////////////////////////////////////

          Flexible(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [

                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),

                const SizedBox(height: 3),

                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '₹${amount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }
  ///////////////////////////////////////////////////////
  /// UI
  ///////////////////////////////////////////////////////

  @override
  Widget build(BuildContext context) {

    final dateRangeText = isMonthlyReport

        ? "${months[startMonth - 1]} $startYear"
        " - "
        "${months[endMonth - 1]} $endYear"

        : "${startDate.day}/${startDate.month}/${startDate.year}"
        " - "
        "${endDate.day}/${endDate.month}/${endDate.year}";

    return Scaffold(

      appBar: AppBar(

        title: const  Text(
          "Sales Report",
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        backgroundColor: Colors.teal,
        iconTheme: const IconThemeData(
          color: Colors.white,
        ),

        actions: [
          // ANALYTICS BUTTON
          IconButton(
            icon: const Icon(
              Icons.analytics_outlined,
            ),
            tooltip: 'Business Analytics',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AnalyticsPage(
                    storeId: widget.storeId,
                    storeName: widget.storeName,
                  ),
                ),
              );
            },
          ),


          IconButton(

            icon: const Icon(
              Icons.calendar_month_sharp,
            ),

            onPressed: pickDateRange,
          ),

          IconButton(

            icon: const Icon(
              Icons.picture_as_pdf,
            ),

            onPressed: downloadPdf,
          ),
        ],
      ),

      body: isCheckingAccess
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : !isAccessGranted
          ? const Center(
        child: Text(
          'Sales Report access required',
        ),
      )
          : loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : RefreshIndicator(

        onRefresh:
        initializeSalesReport,

        child: ListView(

          padding:
          const EdgeInsets.all(16),

          children: [

            SwitchListTile(
              title: const Text('Monthly Report'),
              value: isMonthlyReport,
              onChanged: (value) {

                setState(() {

                  isMonthlyReport = value;

                  itemSummaries.clear();

                  grandTotal = 0;

                  totalBills = 0;
                });
              },
            ),



            ///////////////////////////////////////////////////
            /// DATE RANGE
            ///////////////////////////////////////////////////
            if (isMonthlyReport)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [

                      const Text(
                        "Month Range",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Row(
                        children: [

                          Expanded(
                            child: DropdownButton<int>(
                              value: startMonth,
                              isExpanded: true,
                              items: List.generate(
                                12,
                                    (i) => DropdownMenuItem(
                                  value: i + 1,
                                  child: Text(months[i]),
                                ),
                              ),
                              onChanged: (value) {
                                setState(() {
                                  startMonth = value!;
                                });
                              },
                            ),
                          ),

                          const SizedBox(width: 10),

                          Expanded(
                            child: DropdownButton<int>(
                              value: startYear,
                              isExpanded: true,
                              items: years.map((y) {
                                return DropdownMenuItem(
                                  value: y,
                                  child: Text(y.toString()),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  startYear = value!;
                                });
                              },
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      Row(
                        children: [

                          Expanded(
                            child: DropdownButton<int>(
                              value: endMonth,
                              isExpanded: true,
                              items: List.generate(
                                12,
                                    (i) => DropdownMenuItem(
                                  value: i + 1,
                                  child: Text(months[i]),
                                ),
                              ),
                              onChanged: (value) {
                                setState(() {
                                  endMonth = value!;
                                });
                              },
                            ),
                          ),

                          const SizedBox(width: 10),

                          Expanded(
                            child: DropdownButton<int>(
                              value: endYear,
                              isExpanded: true,
                              items: years.map((y) {
                                return DropdownMenuItem(
                                  value: y,
                                  child: Text(y.toString()),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  endYear = value!;
                                });
                              },
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      ElevatedButton(
                        onPressed: initializeSalesReport,
                        child: const Text('Load Report'),
                      ),
                    ],
                  ),
                ),
              ),

            Text(

              isMonthlyReport
                  ? "Month Range: $dateRangeText"
                  : "Date Range: $dateRangeText",

              style: const TextStyle(
                fontSize: 16,
                fontWeight:
                FontWeight.bold,
              ),
            ),

            const SizedBox(height: 4),

            ///////////////////////////////////////////////////
            /// TOTAL BILLS
            ///////////////////////////////////////////////////

            ///////////////////////////////////////////////////////
            /// TOTAL BILLS
///////////////////////////////////////////////////////

            Text(
              "Total Bills: $totalBills",
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 10),

///////////////////////////////////////////////////////
            /// PAYMENT SUMMARY
///////////////////////////////////////////////////////
///////////////////////////////////////////////////////
            /// PAYMENT SUMMARY
///////////////////////////////////////////////////////

            Card(
              elevation: 3,
              shadowColor: Colors.black.withOpacity(0.12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [

                    ///////////////////////////////////////////////////
                    /// HEADER
                    ///////////////////////////////////////////////////

                    Row(
                      children: [

                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.teal.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: Colors.teal,
                            size: 21,
                          ),
                        ),

                        const SizedBox(width: 10),

                        const Text(
                          'Payment Summary',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    ///////////////////////////////////////////////////
                    /// CASH + UPI
                    ///////////////////////////////////////////////////

                    Row(
                      children: [

                        Expanded(
                          child: _buildPaymentSummaryItem(
                            title: 'Cash',
                            amount: cashTotal,
                            icon: Icons.payments_rounded,
                            iconColor: Colors.green,
                            backgroundColor:
                            Colors.green.withOpacity(0.08),
                          ),
                        ),

                        Container(
                          width: 1,
                          height: 72,
                          color: Colors.grey.shade300,
                        ),

                        Expanded(
                          child: _buildPaymentSummaryItem(
                            title: 'UPI',
                            amount: upiTotal,
                            icon: Icons.qr_code_2_rounded,
                            iconColor: Colors.teal,
                            backgroundColor:
                            Colors.teal.withOpacity(0.08),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    ///////////////////////////////////////////////////
                    /// TOTAL REVENUE
                    ///////////////////////////////////////////////////

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.grey.shade200,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                        children: [

                          const Row(
                            children: [

                              Icon(
                                Icons.bar_chart_rounded,
                                size: 20,
                                color: Colors.teal,
                              ),

                              SizedBox(width: 8),

                              Text(
                                'Total Revenue',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),

                          Text(
                            '₹${grandTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

///////////////////////////////////////////////////////
            /// TABLE
///////////////////////////////////////////////////////

            ///////////////////////////////////////////////////
            /// TABLE
            ///////////////////////////////////////////////////

            if (itemSummaries.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    'No sales found or click on load report ',
                  ),
                ),
              )
            else
            Table(

              border: TableBorder.all(
                color: Colors.grey,
              ),

              columnWidths: const {

                0: FlexColumnWidth(3),

                1: FlexColumnWidth(2),

                2: FlexColumnWidth(2),
              },

              children: [

                ///////////////////////////////////////////////////
                /// HEADER
                ///////////////////////////////////////////////////

                const TableRow(

                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                  ),

                  children: [

                    Padding(

                      padding:
                      EdgeInsets.all(8.0),

                      child: Text(

                        'Item Name',

                        style: TextStyle(
                          fontWeight:
                          FontWeight.bold,

                          color:
                          Colors.white,
                        ),
                      ),
                    ),

                    Padding(

                      padding:
                      EdgeInsets.all(8.0),

                      child: Text(

                        'Qty',

                        style: TextStyle(
                          fontWeight:
                          FontWeight.bold,

                          color:
                          Colors.white,
                        ),
                      ),
                    ),

                    Padding(

                      padding:
                      EdgeInsets.all(8.0),

                      child: Text(

                        'Total ₹',

                        style: TextStyle(
                          fontWeight:
                          FontWeight.bold,

                          color:
                          Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),

                ///////////////////////////////////////////////////
                /// PRODUCT ROWS
                ///////////////////////////////////////////////////

                ...itemSummaries.map(

                      (item) => TableRow(

                    children: [

                      Padding(

                        padding:
                        const EdgeInsets.all(8.0),

                        child: Text(
                          item['name'],
                        ),
                      ),

                      Padding(

                        padding:
                        const EdgeInsets.all(8.0),

                        child: Text(

                          (item['qty']
                          as num)
                              .toStringAsFixed(3),
                        ),
                      ),

                      Padding(

                        padding:
                        const EdgeInsets.all(8.0),

                        child: Text(

                          (item['total']
                          as num)
                              .toStringAsFixed(2),
                        ),
                      ),
                    ],
                  ),
                ),

                ///////////////////////////////////////////////////
                /// GRAND TOTAL
                ///////////////////////////////////////////////////

                TableRow(

                  decoration: BoxDecoration(
                    color:
                    Colors.grey[200],
                  ),

                  children: [

                    const Padding(

                      padding:
                      EdgeInsets.all(8.0),

                      child: Text(

                        'Total Revenue',

                        style: TextStyle(
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(),

                    Padding(

                      padding:
                      const EdgeInsets.all(8.0),

                      child: Text(

                        '₹${grandTotal.toStringAsFixed(2)}',

                        style:
                        const TextStyle(
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
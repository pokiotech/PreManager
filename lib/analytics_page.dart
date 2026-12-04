
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';

import 'pdf_stub.dart'
if (dart.library.html) 'pdf_web.dart';

class AnalyticsPage extends StatefulWidget {
  final String storeId;
  final String storeName;

  const AnalyticsPage({
    super.key,
    required this.storeId,
    required this.storeName,
  });

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class AnalyticsPoint {
  final DateTime date;
  final double revenue;
  final double bills;

  AnalyticsPoint({
    required this.date,
    required this.revenue,
    required this.bills,
  });
}

class _AnalyticsPageState extends State<AnalyticsPage>
    with TickerProviderStateMixin {
  late AnimationController _lineController;
  late AnimationController _barController;

  late Animation<double> _lineAnimation;

  String selectedPeriod = '12 Months';
  String selectedView = 'Graph';

  bool loading = true;
  bool pdfLoading = false;
  String? errorMessage;

  List<AnalyticsPoint> monthlyData = [];
  List<AnalyticsPoint> dailyData = [];

  // --------------------------------
  // ACTIVE DATA
  // --------------------------------

  List<AnalyticsPoint> get activeData =>
      selectedPeriod == '12 Months' ? monthlyData : dailyData;

  List<double> get activeRevenue =>
      activeData.map((e) => e.revenue).toList();

  List<double> get activeBills =>
      activeData.map((e) => e.bills).toList();

  double get totalRevenue =>
      activeRevenue.fold(0, (a, b) => a + b);

  double get totalBills =>
      activeBills.fold(0, (a, b) => a + b);

  double get revenueMaxY => _niceMax(activeRevenue);

  double get billsMaxY => _niceMax(activeBills);

  // --------------------------------
  // NICE CHART MAXIMUM
  // --------------------------------

  double _niceMax(List<double> values) {
    if (values.isEmpty) return 5;

    final maxValue = values.reduce(math.max);

    if (maxValue <= 0) return 5;

    final rawInterval = maxValue / 5;

    final magnitude = math.pow(
      10,
      (math.log(rawInterval) / math.ln10).floor(),
    ).toDouble();

    final interval =
        (rawInterval / magnitude).ceil() * magnitude;

    return interval * 5;
  }

  // --------------------------------
  // TWO-LINE X-AXIS LABEL
  // --------------------------------

  Widget buildAxisLabel(int index) {
    if (index < 0 || index >= activeData.length) {
      return const SizedBox();
    }

    final date = activeData[index].date;

    final firstLine = selectedPeriod == '12 Months'
        ? DateFormat('MMM').format(date).toUpperCase()
        : DateFormat('dd').format(date);

    final secondLine = selectedPeriod == '12 Months'
        ? DateFormat('yy').format(date)
        : DateFormat('MM').format(date);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            firstLine,
            style: const TextStyle(
              fontSize: 10,
              color: Colors.grey,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            secondLine,
            style: const TextStyle(
              fontSize: 10,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------
  // INIT
  // --------------------------------

  @override
  void initState() {
    super.initState();

    _lineController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    _lineAnimation = CurvedAnimation(
      parent: _lineController,
      curve: Curves.easeInOut,
    );

    _barController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );

    loadAnalytics();
  }

  @override
  void dispose() {
    _lineController.dispose();
    _barController.dispose();
    super.dispose();
  }

  // --------------------------------
  // FETCH ANALYTICS - SINGLE RPC
  // --------------------------------

  Future<void> loadAnalytics() async {
    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final client = Supabase.instance.client;

      final response = await client.rpc(
        'get_store_analytics',
        params: {
          'p_store_id': widget.storeId,
        },
      );

      if (response == null || response is! Map) {
        throw Exception('Invalid analytics response');
      }

      final responseMap = Map<String, dynamic>.from(response);

      final monthly = _parseResponse(
        responseMap['monthly'],
        isMonthly: true,
      );

      final daily = _parseResponse(
        responseMap['daily'],
        isMonthly: false,
      );

      if (!mounted) return;

      setState(() {
        monthlyData = monthly;
        dailyData = daily;
        loading = false;
      });

      replayAnimations();

      debugPrint('Monthly records: ${monthlyData.length}');
      debugPrint('Daily records: ${dailyData.length}');
    } catch (e) {
      debugPrint('Analytics loading error: $e');

      if (!mounted) return;

      setState(() {
        loading = false;
        errorMessage = 'Failed to load analytics data';
      });
    }
  }

  // --------------------------------
  // PARSE JSON ARRAYS
  // --------------------------------

  List<AnalyticsPoint> _parseResponse(
      dynamic response, {
        required bool isMonthly,
      }) {
    if (response == null || response is! List) {
      return [];
    }

    final result = <AnalyticsPoint>[];

    for (final item in response) {
      if (item is! Map) continue;

      final row = Map<String, dynamic>.from(item);

      final dateValue = isMonthly ? row['month'] : row['date'];

      if (dateValue == null) continue;

      final date = DateTime.parse(dateValue.toString());

      final revenue = num.tryParse(
        row['revenue']?.toString() ?? '',
      ) ??
          0;

      final bills = num.tryParse(
        row['bill_count']?.toString() ?? '',
      ) ??
          0;

      result.add(
        AnalyticsPoint(
          date: date,
          revenue: revenue.toDouble(),
          bills: bills.toDouble(),
        ),
      );
    }

    result.sort((a, b) => a.date.compareTo(b.date));

    return result;
  }

  // --------------------------------
  // PERIOD SELECTOR
  // --------------------------------

  void changePeriod(String period) {
    if (period == selectedPeriod) return;

    setState(() {
      selectedPeriod = period;
    });

    if (selectedView == 'Graph') {
      replayAnimations();
    }
  }

  // --------------------------------
  // GRAPH / TABLE SELECTOR
  // --------------------------------

  void changeView(String view) {
    if (view == selectedView) return;

    setState(() {
      selectedView = view;
    });

    if (view == 'Graph' && activeData.isNotEmpty) {
      replayAnimations();
    }
  }

  // --------------------------------
  // AUTOMATIC ANIMATIONS
  // --------------------------------

  void replayAnimations() {
    if (activeData.isEmpty) return;

    _lineController.forward(from: 0);
    _barController.forward(from: 0);
  }

  // --------------------------------
  // ANIMATED LINE SPOTS
  // --------------------------------

  List<FlSpot> getAnimatedSpots(double progress) {
    final data = activeRevenue;

    if (data.isEmpty) return [];

    if (data.length == 1) {
      return [FlSpot(0, data[0])];
    }

    if (progress <= 0) {
      return [FlSpot(0, data[0])];
    }

    final totalSegments = data.length - 1;
    final currentPosition = progress * totalSegments;
    final visibleCount = currentPosition.floor();

    final partialProgress = currentPosition - visibleCount;

    final spots = <FlSpot>[];

    for (int i = 0; i <= visibleCount; i++) {
      spots.add(
        FlSpot(i.toDouble(), data[i]),
      );
    }

    if (visibleCount < data.length - 1) {
      final nextValue = data[visibleCount] +
          (data[visibleCount + 1] - data[visibleCount]) *
              partialProgress;

      spots.add(
        FlSpot(
          visibleCount + partialProgress,
          nextValue,
        ),
      );
    }

    return spots;
  }

  // --------------------------------
  // REVENUE LINE CHART
  // --------------------------------

  Widget buildRevenueChart() {
    if (activeData.isEmpty) {
      return buildNoDataMessage('No revenue data available');
    }

    return AnimatedBuilder(
      animation: _lineAnimation,
      builder: (context, child) {
        final spots = getAnimatedSpots(_lineAnimation.value);

        return LineChart(
          LineChartData(
            minX: 0,
            maxX: math.max(1, activeData.length - 1).toDouble(),
            minY: 0,
            maxY: revenueMaxY,

            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: revenueMaxY / 5,
            ),

            borderData: FlBorderData(show: false),

            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),

              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),

              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 48,
                  interval: revenueMaxY / 5,
                  getTitlesWidget: (value, meta) {
                    final label = value >= 1000
                        ? '${(value / 1000).toStringAsFixed(
                      value % 1000 == 0 ? 0 : 1,
                    )}k'
                        : value.toInt().toString();

                    return Text(
                      label,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.grey,
                      ),
                    );
                  },
                ),
              ),

              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 42,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();

                    if (index < 0 ||
                        index >= activeData.length ||
                        value != index.toDouble()) {
                      return const SizedBox();
                    }

                    return buildAxisLabel(index);
                  },
                ),
              ),
            ),

            lineTouchData: LineTouchData(
              enabled: true,
              touchTooltipData: LineTouchTooltipData(
                getTooltipItems: (spots) {
                  return spots.map((spot) {
                    final index = spot.x.round().clamp(
                      0,
                      activeData.length - 1,
                    );

                    final point = activeData[index];

                    return LineTooltipItem(
                      '${DateFormat(
                        selectedPeriod == '12 Months'
                            ? 'MMM yyyy'
                            : 'dd MMM yyyy',
                      ).format(point.date)}\n'
                          '₹${spot.y.toStringAsFixed(2)}',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  }).toList();
                },
              ),
            ),

            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                curveSmoothness: 0.3,
                barWidth: 3,
                color: const Color(0xFF168C85),

                dotData: FlDotData(
                  show: true,
                  getDotPainter: (
                      spot,
                      percent,
                      barData,
                      index,
                      ) {
                    return FlDotCirclePainter(
                      radius: 3,
                      color: const Color(0xFF168C85),
                      strokeWidth: 1,
                      strokeColor: Colors.white,
                    );
                  },
                ),

                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF168C85).withValues(alpha: 0.25),
                      const Color(0xFF168C85).withValues(alpha: 0.01),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ],
          ),
          duration: Duration.zero,
        );
      },
    );
  }

  // --------------------------------
  // ANIMATED BILLS BAR CHART
  // --------------------------------

  Widget buildBillsChart() {
    if (activeData.isEmpty) {
      return buildNoDataMessage('No bill data available');
    }

    return AnimatedBuilder(
      animation: _barController,
      builder: (context, child) {
        return BarChart(
          BarChartData(
            minY: 0,
            maxY: billsMaxY,

            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: billsMaxY / 5,
            ),

            borderData: FlBorderData(show: false),

            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),

              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),

              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 35,
                  interval: billsMaxY / 5,
                  getTitlesWidget: (value, meta) {
                    return Text(
                      value.toInt().toString(),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.grey,
                      ),
                    );
                  },
                ),
              ),

              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 42,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();

                    if (index < 0 ||
                        index >= activeData.length ||
                        value != index.toDouble()) {
                      return const SizedBox();
                    }

                    return buildAxisLabel(index);
                  },
                ),
              ),
            ),

            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (
                    group,
                    groupIndex,
                    rod,
                    rodIndex,
                    ) {
                  if (group.x < 0 ||
                      group.x >= activeData.length) {
                    return null;
                  }

                  final point = activeData[group.x];

                  return BarTooltipItem(
                    '${DateFormat(
                      selectedPeriod == '12 Months'
                          ? 'MMM yyyy'
                          : 'dd MMM yyyy',
                    ).format(point.date)}\n'
                        '${rod.toY.toInt()} bills',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  );
                },
              ),
            ),

            barGroups: List.generate(
              activeBills.length,
                  (index) {
                final localProgress = (
                    (_barController.value * activeBills.length) - index
                ).clamp(0.0, 1.0);

                final animatedProgress =
                Curves.easeOutCubic.transform(localProgress);

                final animatedValue =
                    activeBills[index] * animatedProgress;

                return BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: animatedValue,
                      width: selectedPeriod == '12 Months' ? 15 : 10,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF168C85),
                          Color(0xFF65C9B8),
                        ],
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          duration: Duration.zero,
        );
      },
    );
  }

  // --------------------------------
  // SUMMARY CARDS
  // --------------------------------

  Widget buildSummaryCard(
      String title,
      String value,
      IconData icon,
      Color color,
      ) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: color,
            size: 22,
          ),

          const SizedBox(height: 12),

          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 5),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------
  // CHART CARD
  // --------------------------------

  Widget buildChartCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            subtitle,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 25),

          child,
        ],
      ),
    );
  }

  // --------------------------------
  // NO DATA MESSAGE
  // --------------------------------

  Widget buildNoDataMessage(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 45,
          horizontal: 10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.insert_chart_outlined,
              size: 42,
              color: Colors.grey.shade400,
            ),

            const SizedBox(height: 12),

            Text(
              message,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------
  // ANALYTICS TABLE
  // --------------------------------

  Widget buildAnalyticsTable() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Analytics Details',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            selectedPeriod == '12 Months'
                ? 'Monthly revenue and bills'
                : 'Daily revenue and bills',
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 20),

          if (activeData.isEmpty)
            buildNoDataMessage('No analytics records available')
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(
                  const Color(0xFFEAF5F4),
                ),
                columnSpacing: 28,
                columns: const [
                  DataColumn(
                    label: Text('Month / Day'),
                  ),
                  DataColumn(
                    label: Text('Revenue'),
                    numeric: true,
                  ),
                  DataColumn(
                    label: Text('No. of Bills'),
                    numeric: true,
                  ),
                ],
                rows: activeData.map((point) {
                  return DataRow(
                    cells: [
                      DataCell(
                        Text(
                          DateFormat(
                            selectedPeriod == '12 Months'
                                ? 'MMM yyyy'
                                : 'dd MMM yyyy',
                          ).format(point.date),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          '₹${point.revenue.toStringAsFixed(2)}',
                        ),
                      ),
                      DataCell(
                        Text(
                          point.bills.toInt().toString(),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  // --------------------------------
  // DOWNLOAD ANALYTICS PDF
  // --------------------------------

  Future<void> downloadPdf() async {
    if (activeData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No analytics data available to export'),
        ),
      );
      return;
    }

    setState(() {
      pdfLoading = true;
    });

    try {
      final pdf = pw.Document();

      // Load the existing PreManager logo.
      pw.MemoryImage? logoImage;

      try {
        final logoData = await rootBundle.load(
          'assets/images/product_logo.jpeg',
        );

        logoImage = pw.MemoryImage(
          logoData.buffer.asUint8List(),
        );
      } catch (e) {
        debugPrint('PDF logo loading error: $e');
      }

      final isMonthly = selectedPeriod == '12 Months';

      final reportTitle = isMonthly
          ? 'Monthly Analytics Report'
          : 'Daily Analytics Report';

      final reportDescription = isMonthly
          ? 'Last 12 months'
          : 'Last 14 days';

      final dateFormat = isMonthly
          ? 'MMM yyyy'
          : 'dd MMM yyyy';

      final tableRows = activeData.map((point) {
        return [
          DateFormat(dateFormat).format(point.date),
          'Rs. ${point.revenue.toStringAsFixed(2)}',
          point.bills.toInt().toString(),
        ];
      }).toList();

      // Add total row.
      tableRows.add([
        'TOTAL',
        'Rs. ${totalRevenue.toStringAsFixed(2)}',
        totalBills.toInt().toString(),
      ]);

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(30),

          header: (context) {
            return pw.Column(
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      'Business Analytics',
                      style: pw.TextStyle(
                        fontSize: 19,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),

                    if (logoImage != null)
                      pw.Image(
                        logoImage,
                        width: 65,
                        height: 45,
                        fit: pw.BoxFit.contain,
                      ),
                  ],
                ),

                pw.SizedBox(height: 8),
                pw.Divider(),
                pw.SizedBox(height: 12),
              ],
            );
          },

          build: (context) {
            return [
              pw.Text(
                widget.storeName,
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 5),

              pw.Text(
                reportTitle,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 3),

              pw.Text(
                reportDescription,
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),

              pw.SizedBox(height: 18),

              // Summary section.
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Total Revenue',
                          style: const pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        pw.Text(
                          'Rs. ${totalRevenue.toStringAsFixed(2)}',
                          style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),

                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Total Bills',
                          style: const pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        pw.Text(
                          totalBills.toInt().toString(),
                          style: pw.TextStyle(
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 22),

              // Analytics table.
              pw.Table.fromTextArray(
                headers: [
                  isMonthly ? 'Month' : 'Date',
                  'Revenue',
                  'No. of Bills',
                ],
                data: tableRows,
                headerStyle: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFF168C85),
                ),
                cellStyle: const pw.TextStyle(
                  fontSize: 9,
                ),
                cellAlignment: pw.Alignment.centerLeft,
                cellPadding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 7,
                ),
                border: pw.TableBorder.all(
                  color: PdfColors.grey300,
                  width: 0.5,
                ),
                oddRowDecoration: const pw.BoxDecoration(
                  color: PdfColors.grey100,
                ),
              ),

              pw.SizedBox(height: 18),
            ];
          },

          footer: (context) {
            return pw.Column(
              children: [
                pw.Divider(color: PdfColors.grey400),

                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Powered by Pokio | PreManager',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey600,
                      ),
                    ),

                    pw.Text(
                      'Page ${context.pageNumber} of ${context.pagesCount}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );

      final bytes = await pdf.save();

      final safeStoreName = widget.storeName.replaceAll(
        RegExp(r'[^A-Za-z0-9_-]'),
        '_',
      );

      final fileName =
          'analytics_${safeStoreName}_${DateTime.now().millisecondsSinceEpoch}.pdf';

      if (kIsWeb) {
        downloadPdfWeb(
          bytes,
          fileName,
        );
      } else {
        final dir = await getApplicationDocumentsDirectory();

        final file = File(
          '${dir.path}/$fileName',
        );

        await file.writeAsBytes(bytes);

        await OpenFile.open(file.path);
      }
    } catch (e) {
      debugPrint('Analytics PDF error: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to generate analytics PDF'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          pdfLoading = false;
        });
      }
    }
  }

  // --------------------------------
  // ANIMATION PROGRESS
  // --------------------------------

  Widget buildProgress(double value) {
    return Column(
      children: [
        LinearProgressIndicator(
          value: value,
          minHeight: 5,
          borderRadius: BorderRadius.circular(10),
          backgroundColor: Colors.grey.shade200,
          color: const Color(0xFF168C85),
        ),

        const SizedBox(height: 8),

        Text(
          '${(value * 100).toInt()}% completed',
          style: const TextStyle(
            fontSize: 11,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  // --------------------------------
  // DASHBOARD UI
  // --------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),

      appBar: AppBar(
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(
          color: Colors.black,
        ),
        title: const Text(
          'Business Analytics',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 19,
          ),
        ),

        // PDF download is available only in Table mode.
        actions: [
          if (selectedView == 'Table')
            IconButton(
              tooltip: 'Download PDF',
              onPressed: pdfLoading || loading || activeData.isEmpty
                  ? null
                  : downloadPdf,
              icon: pdfLoading
                  ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF168C85),
                ),
              )
                  : const Icon(
                Icons.picture_as_pdf,
                color: Color(0xFF168C85),
              ),
            ),
        ],
      ),

      body: loading
          ? const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF168C85),
        ),
      )
          : errorMessage != null
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 45,
              color: Colors.redAccent,
            ),

            const SizedBox(height: 12),

            Text(errorMessage!),

            const SizedBox(height: 15),

            ElevatedButton.icon(
              onPressed: loadAnalytics,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      )
          : _buildDashboard(),
    );
  }

  // --------------------------------
  // DASHBOARD CONTENT
  // --------------------------------

  Widget _buildDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.storeName,
            style: const TextStyle(
              fontSize: 15,
              color: Colors.grey,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 5),

          const Text(
            'Business Analytics',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 5),

          const Text(
            'Explore your business performance',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 20),

          // PERIOD SELECTOR

          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: '12 Months',
                  label: Text('12 Months'),
                  icon: Icon(Icons.calendar_month),
                ),
                ButtonSegment(
                  value: '14 Days',
                  label: Text('Last 14 Days'),
                  icon: Icon(Icons.date_range),
                ),
              ],
              selected: {selectedPeriod},
              onSelectionChanged: (selection) {
                changePeriod(selection.first);
              },
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: const Color(0xFF168C85),
                selectedForegroundColor: Colors.white,
              ),
            ),
          ),

          const SizedBox(height: 12),

          // GRAPH / TABLE SELECTOR

          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'Graph',
                  label: Text('Graph'),
                  icon: Icon(Icons.show_chart),
                ),
                ButtonSegment(
                  value: 'Table',
                  label: Text('Table'),
                  icon: Icon(Icons.table_chart),
                ),
              ],
              selected: {selectedView},
              onSelectionChanged: (selection) {
                changeView(selection.first);
              },
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: const Color(0xFF168C85),
                selectedForegroundColor: Colors.white,
              ),
            ),
          ),

          const SizedBox(height: 20),

          // SUMMARY CARDS

          Row(
            children: [
              Expanded(
                child: buildSummaryCard(
                  'Total Revenue',
                  '₹${totalRevenue.toStringAsFixed(0)}',
                  Icons.currency_rupee,
                  const Color(0xFF168C85),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: buildSummaryCard(
                  'Total Bills',
                  totalBills.toInt().toString(),
                  Icons.receipt_long,
                  Colors.orange,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ANALYTICS DISPLAY

          if (selectedView == 'Graph') ...[
            // REVENUE CHART

            buildChartCard(
              title: 'Revenue Analytics',
              subtitle: selectedPeriod == '12 Months'
                  ? 'Monthly revenue performance'
                  : 'Daily revenue performance',
              child: Column(
                children: [
                  SizedBox(
                    height: 260,
                    child: buildRevenueChart(),
                  ),

                  if (activeData.isNotEmpty) ...[
                    const SizedBox(height: 15),

                    AnimatedBuilder(
                      animation: _lineAnimation,
                      builder: (context, child) {
                        return buildProgress(_lineAnimation.value);
                      },
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 20),

            // BILLS CHART

            buildChartCard(
              title: 'Bills Analytics',
              subtitle: selectedPeriod == '12 Months'
                  ? 'Number of bills generated monthly'
                  : 'Number of bills generated daily',
              child: Column(
                children: [
                  SizedBox(
                    height: 250,
                    child: buildBillsChart(),
                  ),

                  if (activeData.isNotEmpty) ...[
                    const SizedBox(height: 15),

                    AnimatedBuilder(
                      animation: _barController,
                      builder: (context, child) {
                        return buildProgress(_barController.value);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            buildAnalyticsTable(),
          ],

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

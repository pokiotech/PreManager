import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/receipt_print_service.dart';
import 'package:timezone/timezone.dart' as tz;

class BillhistoryPage extends StatefulWidget {
  final String storeName;
  final String storeId;
  final String storeTmZn;
  final String storePlace;
  final String storeMobile;

  const BillhistoryPage({
    super.key,
    required this.storeName,
    required this.storeId,
    required this.storeTmZn,
    required this.storePlace,
    required this.storeMobile,
  });

  @override
  State<BillhistoryPage> createState() =>
      _BillhistoryPageState();
}

class _BillhistoryPageState
    extends State<BillhistoryPage> {

  final ReceiptPrintService _receiptPrintService = ReceiptPrintService();

  int _todayBills = 0;

  bool _loading = true;

  String _searchText = '';

  List<Map<String, dynamic>> _allBills = [];

  List<Map<String, dynamic>> _filteredBills = [];

  String get _salesTable =>
      '${widget.storeId}_sales';

  ///////////////////////////////////////////////////////
  /// INIT
  ///////////////////////////////////////////////////////

  @override
  void initState() {

    super.initState();

    _loadSalesSummary();
  }

  ///////////////////////////////////////////////////////
  /// LOAD SALES SUMMARY
  ///////////////////////////////////////////////////////

  Future<void> _loadSalesSummary() async {

    try {

      ///////////////////////////////////////////////////
      /// CURRENT STORE LOCAL TIME
      ///////////////////////////////////////////////////



      final response = await Supabase.instance.client
          .rpc(
        'get_bill_history_last_2days',
        params: {

          'p_store_id': widget.storeId,

          'p_tz': widget.storeTmZn,
        },
      );

      ///////////////////////////////////////////////////
      /// TOTAL TODAY BILLS
      ///////////////////////////////////////////////////

      final today = DateFormat('yyyy-MM-dd')
          .format(DateTime.now());

      final todayBills = response
          .where(
            (e) =>
        e['local_date'] == today,
      )
          .map(
            (e) => e['sale_id'],
      )
          .toSet()
          .length;

      ///////////////////////////////////////////////////
      /// GROUP UNIQUE BILLS
      ///////////////////////////////////////////////////

      final grouped =
      <String, Map<String, dynamic>>{};

      for (final row in response) {

        final saleId = row['sale_id'];

        grouped[saleId] = {

          'sale_id': saleId,

          'date': row['local_datetime'],

          'bill_total': row['bill_total'] ?? 0,
        };
      }

      final bills =
      grouped.values.toList()

        ..sort(

              (a, b) =>

              DateTime.parse(b['date'])
                  .compareTo(
                DateTime.parse(a['date']),
              ),
        );

      setState(() {

        _todayBills = todayBills;

        _allBills = bills;

        _filteredBills = bills;

        _loading = false;
      });

    } catch (e) {

      ScaffoldMessenger.of(context)
          .showSnackBar(

        SnackBar(
          content: Text('Error: please check the internet connection'),
        ),
      );

      setState(() {
        _loading = false;
      });
    }
  }

  ///////////////////////////////////////////////////////
  /// SEARCH
  ///////////////////////////////////////////////////////

  void _searchBills(String value) {

    _searchText = value.toLowerCase();

    setState(() {

      _filteredBills = _allBills.where(

            (bill) {

          final billId =
          bill['sale_id']
              .toString()
              .toLowerCase();

          final amount =
          bill['bill_total']
              .toString()
              .toLowerCase();

          return billId.contains(_searchText)
              ||
              amount.contains(_searchText);
        },
      ).toList();
    });
  }
  ////////////////
  /// bill printing
  /////////////////
  Future<void> _printBill(
      List<dynamic> response,
      String saleId,
      ) async {
    try {
      if (response.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No items found in this bill'),
          ),
        );
        return;
      }

      final firstItem = response.first;

      final receiptItems = response.map((item) {
        return ReceiptItem(
          name: item['product_name'].toString(),
          qty: (item['qty'] as num).toDouble(),
          amount: (item['item_total'] as num).toDouble(),
        );
      }).toList();

      final total =
      (firstItem['bill_total'] as num).toDouble();

      final paymentMode =
          firstItem['payment_mode']?.toString() ?? 'Cash';

      final utcDate = DateTime.parse(
        firstItem['date'].toString(),
      ).toUtc();

      final storeDate = tz.TZDateTime.from(
        utcDate,
        tz.getLocation(widget.storeTmZn),
      );

      final billDate = DateFormat(
        'dd-MM-yyyy HH:mm',
      ).format(storeDate);

      final printed = await _receiptPrintService.printReceipt(
        storeName: widget.storeName,
        storePlace: widget.storePlace,
        storeMobile: widget.storeMobile,
        billNo: saleId,
        date: billDate,
        items: receiptItems,
        total: total,
        paymentMode: paymentMode,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            printed
                ? 'Bill #$saleId printed successfully ✅'
                : 'Printing failed ❌',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Failed to print bill ❌',
          ),
        ),
      );
    }
  }

  ///////////////////////////////////////////////////////
  /// OPEN BILL DETAILS
  ///////////////////////////////////////////////////////

  Future<void> _openBillDetails(
      String saleId,
      ) async {

    try {

      final response =
      await Supabase.instance.client

          .from(_salesTable)

          .select()

          .eq('sale_id', saleId)

          .order(
        'product_name',
      );

      if (!mounted) return;

      showModalBottomSheet(

        context: context,

        isScrollControlled: true,

        builder: (context) {

          return StatefulBuilder(

            builder: (context, setModalState) {

              return Padding(

                padding: EdgeInsets.only(

                  left: 16,
                  right: 16,
                  top: 16,

                  bottom:
                  MediaQuery.of(context)
                      .viewInsets
                      .bottom + 16,
                ),

                child: Column(

                  mainAxisSize:
                  MainAxisSize.min,

                  children: [

                    Text(

                      'Bill: $saleId',

                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight:
                        FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.print_rounded),
                        label: const Text(
                          'Print Bill',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onPressed: () async {
                          await _printBill(
                            response,
                            saleId,
                          );
                        },
                      ),
                    ),
                    SizedBox(

                      width: double.infinity,

                      child: ElevatedButton.icon(

                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),

                        icon: const Icon(Icons.delete_forever),

                        label: const Text(
                          'Delete Entire Bill',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        onPressed: () async {

                          final confirm = await showDialog<bool>(

                            context: context,

                            builder: (context) => AlertDialog(

                              title: const Text(
                                'Delete Bill',
                              ),

                              content: Text(
                                'Delete entire bill $saleId ?',
                              ),

                              actions: [

                                TextButton(

                                  onPressed: () =>
                                      Navigator.pop(context, false),

                                  child: const Text('Cancel'),
                                ),

                                TextButton(

                                  onPressed: () =>
                                      Navigator.pop(context, true),

                                  child: const Text(
                                    'Delete',
                                    style: TextStyle(
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );

                          if (confirm != true) return;

                          try {

                            await Supabase.instance.client.rpc(

                              'delete_full_bill',

                              params: {

                                'p_store_id': widget.storeId,

                                'p_sale_id': saleId,

                                'p_tz': widget.storeTmZn,
                              },
                            );

                            if (!mounted) return;

                            Navigator.pop(context);

                            await _loadSalesSummary();

                            ScaffoldMessenger.of(context).showSnackBar(

                              const SnackBar(

                                content: Text(
                                  'Bill deleted successfully',
                                ),
                              ),
                            );

                          } catch (e) {

                            ScaffoldMessenger.of(context).showSnackBar(

                              SnackBar(
                                content: Text(
                                  'Failed to delete bill: please check the internet connection',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ),

                    const SizedBox(height: 16),

                    Flexible(

                      child: ListView.builder(

                        shrinkWrap: true,

                        itemCount:
                        response.length,

                        itemBuilder:
                            (context, index) {

                          final item =
                          response[index];

                          final qtyController =
                          TextEditingController(
                            text:
                            item['qty']
                                .toString(),
                          );

                          return Card(

                            child: Padding(

                              padding:
                              const EdgeInsets.all(12),

                              child: Column(

                                crossAxisAlignment:
                                CrossAxisAlignment.start,

                                children: [

                                  Text(

                                    item['product_name'],

                                    style:
                                    const TextStyle(
                                      fontWeight:
                                      FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),

                                  const SizedBox(height: 8),

                                  Row(

                                    children: [

                                      Expanded(

                                        child:
                                        TextFormField(

                                          controller:
                                          qtyController,

                                          keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                          inputFormatters: [

                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'^\d*\.?\d{0,3}$'),
                                            ),

                                          ],

                                          decoration:
                                          const InputDecoration(
                                            labelText:
                                            'Qty',
                                            border:
                                            OutlineInputBorder(),
                                          ),
                                        ),
                                      ),

                                      const SizedBox(width: 10),

                                      IconButton(

                                        onPressed: () async {

                                          final confirm = await showDialog<bool>(

                                            context: context,

                                            builder: (context) => AlertDialog(

                                              title: const Text(
                                                'Delete Product',
                                              ),

                                              content: Text(
                                                'Remove ${item['product_name']} from this bill?',
                                              ),

                                              actions: [

                                                TextButton(

                                                  onPressed: () =>
                                                      Navigator.pop(context, false),

                                                  child: const Text(
                                                    'Cancel',
                                                  ),
                                                ),

                                                TextButton(

                                                  onPressed: () =>
                                                      Navigator.pop(context, true),

                                                  child: const Text(

                                                    'Delete',

                                                    style: TextStyle(
                                                      color: Colors.red,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );

                                          if (confirm != true) return;

                                          try {

                                            await Supabase.instance.client.rpc(

                                              'delete_product_from_bill',

                                              params: {

                                                'p_store_id': widget.storeId,

                                                'p_sale_id': item['sale_id'],

                                                'p_product_id': item['product_id'],

                                                'p_tz': widget.storeTmZn,
                                              },
                                            );

                                            if (!mounted) return;

                                            Navigator.pop(context);

                                            await _loadSalesSummary();

                                            ScaffoldMessenger.of(context).showSnackBar(

                                              const SnackBar(

                                                content: Text(
                                                  'Product deleted successfully',
                                                ),
                                              ),
                                            );

                                          } catch (e) {

                                            if (!mounted) return;

                                            ScaffoldMessenger.of(context).showSnackBar(

                                              SnackBar(

                                                content: Text(
                                                  'Failed to delete product: please check the internet connection',
                                                ),
                                              ),
                                            );
                                          }
                                        },

                                        icon: const Icon(
                                          Icons.delete,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 10),

                                  Row(

                                    children: [

                                      Expanded(

                                        child:
                                        ElevatedButton(

                                          onPressed:
                                              () async {

                                            ///////////////////////////////////////////////////
                                            /// UPDATE QTY
                                            ///////////////////////////////////////////////////

                                                final qty =
                                                    double.tryParse(
                                                      qtyController.text,
                                                    ) ?? 0;

                                                if (qty <= 0) {

                                                  ScaffoldMessenger.of(context).showSnackBar(

                                                    const SnackBar(

                                                      content: Text(
                                                        'Quantity must be greater than zero',
                                                      ),
                                                    ),
                                                  );

                                                  return;
                                                }

                                                final confirm = await showDialog<bool>(

                                                  context: context,

                                                  builder: (context) => AlertDialog(

                                                    title: const Text(
                                                      'Update Quantity',
                                                    ),

                                                    content: Text(
                                                      'Update ${item['product_name']} quantity to $qty ?',
                                                    ),

                                                    actions: [

                                                      TextButton(

                                                        onPressed: () =>
                                                            Navigator.pop(context, false),

                                                        child: const Text(
                                                          'Cancel',
                                                        ),
                                                      ),

                                                      TextButton(

                                                        onPressed: () =>
                                                            Navigator.pop(context, true),

                                                        child: const Text(
                                                          'Update',
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );

                                                if (confirm != true) return;

                                                try {

                                                  await Supabase.instance.client.rpc(

                                                    'update_product_in_bill',

                                                    params: {

                                                      'p_store_id': widget.storeId,

                                                      'p_sale_id': item['sale_id'],

                                                      'p_product_id': item['product_id'],

                                                      'p_new_qty': qty,
                                                    },
                                                  );

                                                  if (!mounted) return;

                                                  Navigator.pop(context);

                                                  await _loadSalesSummary();

                                                  ScaffoldMessenger.of(context).showSnackBar(

                                                    const SnackBar(

                                                      content: Text(
                                                        'Product updated successfully',
                                                      ),
                                                    ),
                                                  );

                                                } catch (e) {

                                                  if (!mounted) return;

                                                  ScaffoldMessenger.of(context).showSnackBar(

                                                    SnackBar(

                                                      content: Text(
                                                        'Failed to update product: please check the internet connection',
                                                      ),
                                                    ),
                                                  );
                                                }
                                                },

                                          child:
                                          const Text(
                                            'Update Qty',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blueAccent,
                                              )
                                          ),
                                        ),
                                      ),

                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );

    } catch (e) {

      ScaffoldMessenger.of(context)
          .showSnackBar(

        SnackBar(
          content: Text(
            'Error loading bill: please check the internet connection',
          ),
        ),
      );
    }
  }

  ///////////////////////////////////////////////////////
  /// UI
  ///////////////////////////////////////////////////////

  @override
  Widget build(BuildContext context) {

    return Scaffold(

      appBar: AppBar(
        title: const  Text(
          "Bill History",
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
      ),

      body: _loading

          ? const Center(
        child:
        CircularProgressIndicator(),
      )

          : Padding(

        padding:
        const EdgeInsets.all(16),

        child: Column(

          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [

            ///////////////////////////////////////////////////
            /// TODAY TOTAL BILLS
            ///////////////////////////////////////////////////

            Card(

              color:
              Colors.teal.shade50,

              child: Padding(

                padding:
                const EdgeInsets.all(16),

                child: Text(

                  'Total Bills Today: $_todayBills',

                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            ///////////////////////////////////////////////////
            /// SEARCH
            ///////////////////////////////////////////////////

            TextField(

              decoration: InputDecoration(

                hintText:
                'Search Bill ID or Amount',

                prefixIcon:
                const Icon(Icons.search),

                border:
                OutlineInputBorder(
                  borderRadius:
                  BorderRadius.circular(12),
                ),
              ),

              onChanged: _searchBills,
            ),

            const SizedBox(height: 20),

            ///////////////////////////////////////////////////
            /// TITLE
            ///////////////////////////////////////////////////

            const Text(

              'Last 2 Days Bills',

              style: TextStyle(
                fontSize: 18,
                fontWeight:
                FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            ///////////////////////////////////////////////////
            /// BILL LIST
            ///////////////////////////////////////////////////

            Expanded(

              child: ListView.builder(

                itemCount:
                _filteredBills.length,

                itemBuilder:
                    (context, index) {

                  final bill =
                  _filteredBills[index];

                  return Card(

                    child: ListTile(

                      onTap: () {

                        _openBillDetails(
                          bill['sale_id'],
                        );
                      },

                      title: Text(
                        'Bill ID: ${bill['sale_id']}',
                      ),

                      subtitle: Text(
                        'Date: ${bill['date']}',
                      ),

                      trailing: Text(

                        '₹${(bill['bill_total'] as num).toStringAsFixed(2)}',

                        style: const TextStyle(
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
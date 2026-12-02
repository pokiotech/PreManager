import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

import 'services/voice_parser.dart';
import 'services/voice_service.dart';

import 'services/receipt_print_service.dart';

class BillingPage extends StatefulWidget {
  final String storeId;
  final String storeName;
  final String storeTmZn;
  final String storePlace;
  final String storeMobile;

  const BillingPage({
    super.key,
    required this.storeId,
    required this.storeName,
    required this.storeTmZn,
    required this.storePlace,
    required this.storeMobile,
  });

  @override
  State<BillingPage> createState() => _BillingPageState();
}

class _BillingPageState extends State<BillingPage> {
  final supabase = Supabase.instance.client;

  // Voice service
  final VoiceService _voiceService = VoiceService();
  //Receipt printing
  final ReceiptPrintService _receiptPrintService = ReceiptPrintService();

  String recognizedText = "";
  bool isListening = false;

  // Products
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> filteredProducts = [];
  List<String> categories = [];

  String selectedCategory = "All";
  String searchQuery = "";
  bool isLoading = true;

  // Cart
  final Map<String, double> cart = {};

  // Payment mode
  // Cash is the default payment mode for every new bill.
  String paymentMode = 'Cash';

  // Quantity controllers for unpacked products
  final Map<String, TextEditingController> controllers = {};

  // WhatsApp
  final TextEditingController phoneController = TextEditingController();

  // NEW: Search Controller
  final TextEditingController searchController = TextEditingController();

  int hoveredIndex = -1;

  static const Color primaryTeal = Color(0xFF00897B);
  static const Color darkTeal = Color(0xFF00695C);
  static const Color lightTeal = Color(0xFFE0F2F1);
  static const Color pageBackground = Color(0xFFF6F8F8);

  @override
  void initState() {
    super.initState();
    fetchProducts();
  }

  @override
  void dispose() {
    phoneController.dispose();
    searchController.dispose(); // NEW

    for (final controller in controllers.values) {
      controller.dispose();
    }

    _voiceService.stopListening();

    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // PRODUCT FETCHING
  // ---------------------------------------------------------------------------

  Future<void> fetchProducts() async {
    try {
      final tableName = "${widget.storeId}_products";

      final response = await supabase.from(tableName).select();

      final productList =
      List<Map<String, dynamic>>.from(response);

      productList.sort(
            (a, b) => (a['name'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo(
          (b['name'] ?? '')
              .toString()
              .toLowerCase(),
        ),
      );

      if (!mounted) return;

      setState(() {
        products = productList;
        filteredProducts = products;

        categories = [
          "All",
          ...{
            for (final p in products)
              p['category']?.toString() ?? ""
          }
        ].toList();

        categories.sort((a, b) {
          if (a == "All") return -1;
          if (b == "All") return 1;

          return a
              .toLowerCase()
              .compareTo(b.toLowerCase());
        });

        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

     // debugPrint("Error fetching products: $e");
    }
  }

  // ---------------------------------------------------------------------------
  // VOICE BILLING
  // ---------------------------------------------------------------------------

  Future<void> toggleListening() async {
    if (isListening) {
      await _voiceService.stopListening();

      if (!mounted) return;

      setState(() {
        isListening = false;
      });

      return;
    }

    final initialized =
    await _voiceService.initialize();

    if (!initialized) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Microphone unavailable"),
          ),
        );
      }

      return;
    }

    if (!mounted) return;

    setState(() {
      isListening = true;
      recognizedText = "";
    });

    await _voiceService.startListening(
      onResult: (text) {
        if (!mounted) return;

        setState(() {
          recognizedText = text;
        });

        final command = VoiceParser.parse(
          text,
          products,
        );

        //debugPrint("Speech : $text");

        if (command != null &&
            command.productName != null) {
          //debugPrint("Product : ${command.productName}",);

          //debugPrint("Quantity : ${command.quantity}",);

          addVoiceProductToCart(command);

          setState(() {
            isListening = false;
          });
        } else {
          //debugPrint("No command recognized");
          setState(() {
            isListening = false;
          });
        }
      },
    );
  }

  void addVoiceProductToCart(
      VoiceCommand command,
      ) {
    if (command.productName == null) return;

    final existing =
        cart[command.productName!] ?? 0;

    setState(() {
      cart[command.productName!] =
          existing + command.quantity;
    });

    if (controllers.containsKey(
      command.productName!,
    )) {
      controllers[command.productName!]!.text =
          cart[command.productName!]!
              .toStringAsFixed(3)
              .replaceAll(
            RegExp(r'\.?0+$'),
            '',
          );
    }
  }

  // ---------------------------------------------------------------------------
  // FILTER
  // ---------------------------------------------------------------------------

  void filterProducts() {
    setState(() {
      filteredProducts = products.where((p) {
        final matchesCategory =
            selectedCategory == "All" ||
                p['category'] ==
                    selectedCategory;

        final matchesSearch =
        p['name']
            .toString()
            .toLowerCase()
            .contains(
          searchQuery.toLowerCase(),
        );

        return matchesCategory &&
            matchesSearch;
      }).toList();

      filteredProducts.sort(
            (a, b) => (a['name'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo(
          (b['name'] ?? '')
              .toString()
              .toLowerCase(),
        ),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // SALE SAVE
  // ---------------------------------------------------------------------------

  Future<String?> saveSaleToSupabase(double billTotal) async {
    try {
      final salesTable = "${widget.storeId}_sales";
      final now = DateTime.now();
      final yyyymm = DateFormat('yyMM').format(now);

      // Generate the SALE ID exactly once.
      final response = await supabase.rpc(
        'generate_sale_id',
        params: {
          'p_store_id': widget.storeId,
          'p_yyyymm': yyyymm,
        },
      );

      final saleId = response as String;

      final rows = cart.entries.map((entry) {
        final product = products.firstWhere(
              (p) => p['name'] == entry.key,
        );

        final price = product['price'] is int
            ? (product['price'] as int).toDouble()
            : (product['price'] ?? 0.0) as double;

        final qty = entry.value;
        final itemTotal = price * qty;

        return {
          'date': now.toUtc().toIso8601String(),
          'sale_id': saleId,
          'product_id': product['product_id'],
          'product_name': product['name'],
          'qty': qty,
          'item_total': itemTotal,
          'bill_total': billTotal,
          'payment_mode': paymentMode,
        };
      }).toList();

      await supabase
          .from(salesTable)
          .insert(rows);

      return saleId;
    } catch (e) {
      //debugPrint("Error saving sale: $e");

      if (!mounted) return null;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to save sale ❌"),
        ),
      );

      return null;
    }
  }
// the destinguisher fn for the two button actions print bill and save sale

  Future<void> _processSale({
    required bool printBill,
    required BuildContext sheetContext,
  }) async {
    // ---------------------------------------------------------
    // Save the WhatsApp number BEFORE clearing the cart.
    // ---------------------------------------------------------
    final phone = phoneController.text.trim();

    final cleanPhone = phone.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );

    final hasPhone = cleanPhone.isNotEmpty;

    // ---------------------------------------------------------
    // Save the sale.
    //
    // This generates the sale ID exactly once.
    // ---------------------------------------------------------
    final saleId = await saveSaleToSupabase(cartTotal);

    if (!mounted || saleId == null) {
      return;
    }

    // ---------------------------------------------------------
    // Build the complete WhatsApp bill BEFORE clearing cart.
    // ---------------------------------------------------------
    final billText = buildBillText(
      cartTotal,
      saleId,
    );

    bool printed = false;

    // ---------------------------------------------------------
    // PRINT ONLY WHEN "Print Bill" IS SELECTED.
    // ---------------------------------------------------------
    if (printBill) {
      final ReceiptItemTwos = cart.entries.map((entry) {
        final product = products.firstWhere(
              (p) => p['name'] == entry.key,
        );

        final price = product['price'] is int
            ? (product['price'] as int).toDouble()
            : (product['price'] ?? 0.0) as double;

        final isServiceCharge = product['unit_type'] == 'SC';

        final qty = entry.value;
        final itemTotal = price * qty;

        return ReceiptItemTwo(
          name: product['name'].toString(),
          qty: isServiceCharge ? 0 : qty,
          price: isServiceCharge ? 0 : price,
          amount: itemTotal,
        );
      }).toList();

 //     printed = await _receiptPrintService.printReceipt(
// print receipt format two
          printed = await _receiptPrintService.printReceiptFormatTwo(
        storeName: widget.storeName,
        storePlace: widget.storePlace,
        storeMobile: widget.storeMobile,
        billNo: saleId,
        date: DateFormat(
          'dd-MM-yyyy HH:mm',
        ).format(DateTime.now()),
        //items: ReceiptItems,
        items: ReceiptItemTwos,
        total: cartTotal,
        paymentMode: paymentMode,
      );

      if (!mounted) return;
    }

    // ---------------------------------------------------------
    // Close cart sheet.
    // ---------------------------------------------------------
    Navigator.pop(sheetContext);

    // ---------------------------------------------------------
    // Clear cart AFTER:
    // 1. Sale is saved
    // 2. WhatsApp bill is built
    // 3. Receipt is printed if requested
    // ---------------------------------------------------------
    setState(() {
      cart.clear();

      for (final controller in controllers.values) {
        controller.clear();
      }

      phoneController.clear();

      // Next bill starts with Cash selected.
      paymentMode = 'Cash';
    });

    // ---------------------------------------------------------
    // PRINTING RESULT
    // ---------------------------------------------------------
    if (printBill && !printed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Bill saved, but printing failed ❌",
          ),
        ),
      );
    }

    // ---------------------------------------------------------
    // SAVE SALE SUCCESS MESSAGE
    // ---------------------------------------------------------
    if (!printBill && !hasPhone && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Sale #$saleId saved successfully ✅",
          ),
        ),
      );
    }

    // ---------------------------------------------------------
    // PRINT SUCCESS MESSAGE
    // ---------------------------------------------------------
    if (printBill && !hasPhone && printed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Sale #$saleId printed successfully ✅",
          ),
        ),
      );
    }

    // ---------------------------------------------------------
    // Ask whether to send the already-created bill on WhatsApp.
    // ---------------------------------------------------------
    if (hasPhone) {
      await _askSendWhatsAppBill(
        billText: billText,
        saleId: saleId,
        phone: phone,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // WHATSAPP
  // ---------------------------------------------------------------------------

  String buildBillText(
      double total,
      String saleId,
      ) {
    final buffer = StringBuffer();

    buffer.writeln("🧾 ${widget.storeName}");
    buffer.writeln("Bill No: $saleId");
    buffer.writeln(
      "Date: ${DateFormat('dd-MMM-yyyy HH:mm').format(DateTime.now())}",
    );

    buffer.writeln("--------------------------");

    for (final entry in cart.entries) {
      final product = products.firstWhere(
            (p) => p['name'] == entry.key,
      );

      final price = product['price'] is int
          ? (product['price'] as int).toDouble()
          : product['price'];

      final unit = product['unit_type'] ?? '';

      final itemTotal = price * entry.value;

      if (unit == 'SC') {
        buffer.writeln(
          "${product['name']} "
              "₹${itemTotal.toStringAsFixed(2)}",
        );
      } else {
        buffer.writeln(
          "${product['name']} "
              "(${entry.value} $unit) "
              "₹${itemTotal.toStringAsFixed(2)}",
        );
      }
    }

    buffer.writeln("--------------------------");

    buffer.writeln(
      "Total: ₹${total.toStringAsFixed(2)}",
    );

    buffer.writeln("Payment: $paymentMode");

    buffer.writeln("");
    buffer.writeln("You choose a paperless bill!!");
    buffer.writeln("");
    buffer.writeln("Thank you! Visit again 😊");

    return buffer.toString();
  }

  Future<void> sendBillToWhatsApp(
      String billText,
      String phone,
      ) async {
    final cleanPhone = phone.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );

    if (cleanPhone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Please enter WhatsApp number",
            ),
          ),
        );
      }
      return;
    }

    final encodedText = Uri.encodeComponent(
      billText,
    );

    final uri = Uri.parse(
      'https://wa.me/91$cleanPhone?text=$encodedText',
    );

    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Unable to open WhatsApp",
          ),
        ),
      );
    }
  }

  //whtsapp dialogue box

  Future<void> _askSendWhatsAppBill({
    required String billText,
    required String saleId,
    required String phone,
  }) async {
    if (!mounted) return;

    final shouldSend = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const FaIcon(
                  FontAwesomeIcons.whatsapp,
                  color: Color(0xFF25D366),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  "Bill Saved",
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            "Bill #$saleId was saved successfully.\n\n"
                "Would you like to send this bill to the customer on WhatsApp?",
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade700,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: Text(
                "Not Now",
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              icon: const FaIcon(
                FontAwesomeIcons.whatsapp,
                size: 16,
              ),
              label: Text(
                "Send",
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                const Color(0xFF25D366),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldSend == true) {
      await sendBillToWhatsApp(
        billText,
        phone,
      );
    }
  }

  // clear whole cart

  Future<void> _clearCart() async {
    if (cart.isEmpty) return;

    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            "Clear current bill?",
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            "All ${cart.length} item${cart.length == 1 ? '' : 's'} "
                "will be removed from the current bill.",
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade700,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: Text(
                "Cancel",
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ),

            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                "Clear Cart",
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (shouldClear != true || !mounted) return;

    setState(() {
      cart.clear();

      for (final controller in controllers.values) {
        controller.clear();
      }

      phoneController.clear();

      // Start the next bill with Cash selected.
      paymentMode = 'Cash';
    });
  }
  // ---------------------------------------------------------------------------
  // CART
  // ---------------------------------------------------------------------------

  double get cartTotal {
    return cart.entries.fold<double>(
      0.0,
          (sum, entry) {
        final product = products.firstWhere(
              (p) => p['name'] == entry.key,
        );

        final price =
        product['price'] is int
            ? (product['price'] as int)
            .toDouble()
            : (product['price'] ?? 0.0)
        as double;

        return sum + price * entry.value;
      },
    );
  }

  void showCartSheet() {
    final total = cartTotal;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 700,
              ),
              child: Container(
                height:
                MediaQuery.of(ctx).size.height *
                    0.85,
                decoration:
                const BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: Column(
                  children: [
                    // Handle
                    const SizedBox(height: 10),

                    Container(
                      width: 42,
                      height: 4,
                      decoration:
                      BoxDecoration(
                        color:
                        Colors.grey.shade300,
                        borderRadius:
                        BorderRadius.circular(
                          10,
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Header
                    Padding(
                      padding:
                      const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration:
                            BoxDecoration(
                              color: lightTeal,
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                            ),
                            child: const Icon(
                              Icons
                                  .shopping_cart_rounded,
                              color: primaryTeal,
                            ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                              children: [
                                Text(
                                  "Current Bill",
                                  style:
                                  GoogleFonts.poppins(
                                    fontSize: 19,
                                    fontWeight:
                                    FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  "${cart.length} item${cart.length == 1 ? '' : 's'}",
                                  style:
                                  GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: Colors
                                        .grey
                                        .shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          IconButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Divider(height: 1),

                    // Cart items
                    Expanded(
                      child: cart.isEmpty
                          ? _buildEmptyCart()
                          : ListView.separated(
                        padding:
                        const EdgeInsets
                            .all(16),
                        itemCount:
                        cart.length,
                        separatorBuilder:
                            (_, __) =>
                        const SizedBox(
                          height: 10,
                        ),
                        itemBuilder:
                            (context, index) {
                          final entry =
                          cart.entries
                              .elementAt(
                            index,
                          );

                          final product =
                          products
                              .firstWhere(
                                (p) =>
                            p['name'] ==
                                entry.key,
                          );

                          final price =
                          product['price']
                          is int
                              ? (product[
                          'price']
                          as int)
                              .toDouble()
                              : (product[
                          'price'] ??
                              0.0)
                          as double;

                          final unitType =
                              product[
                              'unit_type'] ??
                                  '';

                          final itemTotal =
                              price *
                                  entry.value;

                          return Container(
                            padding:
                            const EdgeInsets
                                .all(14),
                            decoration:
                            BoxDecoration(
                              color: const Color(
                                0xFFF8FAFA,
                              ),
                              borderRadius:
                              BorderRadius
                                  .circular(
                                16,
                              ),
                              border:
                              Border.all(
                                color: Colors
                                    .grey
                                    .shade200,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration:
                                  BoxDecoration(
                                    color:
                                    lightTeal,
                                    borderRadius:
                                    BorderRadius
                                        .circular(
                                      12,
                                    ),
                                  ),
                                  child:
                                  const Icon(
                                    Icons
                                        .inventory_2_outlined,
                                    color:
                                    primaryTeal,
                                    size: 21,
                                  ),
                                ),

                                const SizedBox(
                                  width: 12,
                                ),

                                Expanded(
                                  child:
                                  Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,
                                    children: [
                                      Text(
                                        entry.key,
                                        maxLines:
                                        1,
                                        overflow:
                                        TextOverflow
                                            .ellipsis,
                                        style:
                                        GoogleFonts
                                            .poppins(
                                          fontSize:
                                          14,
                                          fontWeight:
                                          FontWeight
                                              .w600,
                                        ),
                                      ),
                                      const SizedBox(
                                        height: 3,
                                      ),
                                      Text(
                                        "₹${price.toStringAsFixed(2)} × ${entry.value} $unitType",
                                        style:
                                        GoogleFonts
                                            .poppins(
                                          fontSize:
                                          11,
                                          color: Colors
                                              .grey
                                              .shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                Text(
                                  "₹${itemTotal.toStringAsFixed(2)}",
                                  style:
                                  GoogleFonts
                                      .poppins(
                                    fontSize: 14,
                                    fontWeight:
                                    FontWeight
                                        .w700,
                                    color:
                                    darkTeal,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),

                    // Bottom section
                    Container(
                      padding:
                      const EdgeInsets.fromLTRB(
                        18,
                        14,
                        18,
                        18,
                      ),
                      decoration:
                      BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withOpacity(0.06),
                            blurRadius: 12,
                            offset:
                            const Offset(0, -4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                "Bill Total",
                                style:
                                GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors
                                      .grey
                                      .shade600,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                "₹${total.toStringAsFixed(2)}",
                                style:
                                GoogleFonts.poppins(
                                  fontSize: 24,
                                  fontWeight:
                                  FontWeight.w800,
                                  color: darkTeal,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          // ---------------------------------------------------
                          // PAYMENT MODE
                          // Cash is selected by default.
                          // ---------------------------------------------------
                          _buildPaymentModeSelector(),

                          const SizedBox(height: 14),

                          TextField(
                            controller:
                            phoneController,
                            keyboardType:
                            TextInputType.phone,
                            decoration:
                            InputDecoration(
                              prefixIcon:
                              const Icon(
                                Icons
                                    .phone_rounded,
                                color: primaryTeal,
                              ),
                              labelText:
                              "Customer WhatsApp Number",
                              hintText:
                              "91XXXXXXXXXX",
                              filled: true,
                              fillColor:
                              const Color(
                                0xFFF7F9F9,
                              ),
                              border:
                              OutlineInputBorder(
                                borderRadius:
                                BorderRadius
                                    .circular(
                                  14,
                                ),
                                borderSide:
                                BorderSide.none,
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),
                          Row(
                            children: [
                              // ---------------------------------------------------------
                              // PRINT BILL
                              // ---------------------------------------------------------
                              Expanded(
                                child: SizedBox(
                                  height: 50,
                                  child: ElevatedButton.icon(
                                    onPressed: cart.isEmpty
                                        ? null
                                        : () async {
                                      await _processSale(
                                        printBill: true,
                                        sheetContext: ctx,
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.print_rounded,
                                    ),
                                    label: Text(
                                      "Print Bill",
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryTeal,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(width: 10),

                              // ---------------------------------------------------------
                              // SAVE SALE
                              // ---------------------------------------------------------
                              Expanded(
                                child: SizedBox(
                                  height: 50,
                                  child: ElevatedButton.icon(
                                    onPressed: cart.isEmpty
                                        ? null
                                        : () async {
                                      await _processSale(
                                        printBill: false,
                                        sheetContext: ctx,
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.save_rounded,
                                    ),
                                    label: Text(
                                      "Save Sale",
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryTeal,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // PAYMENT MODE
  // ---------------------------------------------------------------------------

  Widget _buildPaymentModeSelector() {
    return StatefulBuilder(
      builder: (context, setPaymentState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 7),
              child: Text(
                "Payment Mode",
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF455A64),
                ),
              ),
            ),

            Container(
              height: 52,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F7F6),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.grey.shade200,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildPaymentModeOption(
                      mode: 'Cash',
                      icon: Icons.payments_outlined,
                      setPaymentState: setPaymentState,
                    ),
                  ),

                  const SizedBox(width: 4),

                  Expanded(
                    child: _buildPaymentModeOption(
                      mode: 'UPI',
                      icon: Icons.qr_code_2_rounded,
                      setPaymentState: setPaymentState,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPaymentModeOption({
    required String mode,
    required IconData icon,
    required StateSetter setPaymentState,
  }) {
    final selected = paymentMode == mode;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () {
          // Update the actual payment mode.
          setState(() {
            paymentMode = mode;
          });

          // IMPORTANT:
          // Rebuild the payment selector inside the bottom sheet.
          setPaymentState(() {});
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: selected
                ? primaryTeal
                : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? Colors.white
                    : const Color(0xFF607D8B),
              ),

              const SizedBox(width: 7),

              Text(
                mode,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? Colors.white
                      : const Color(0xFF455A64),
                ),
              ),

              if (selected) ...[
                const SizedBox(width: 6),

                const Icon(
                  Icons.check_circle_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // EMPTY CART
  // ---------------------------------------------------------------------------

  Widget _buildEmptyCart() {
    return Center(
      child: Column(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: lightTeal,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.shopping_cart_outlined,
              color: primaryTeal,
              size: 34,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            "Your cart is empty",
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Add products to create a bill",
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PRODUCT CONTROLLER
  // ---------------------------------------------------------------------------

  TextEditingController _getController(
      String productName,
      double qty,
      ) {
    if (!controllers.containsKey(
      productName,
    )) {
      final controller =
      TextEditingController(
        text: qty > 0
            ? qty
            .toString()
            .replaceAll(
          RegExp(r'\.?0+$'),
          '',
        )
            : '',
      );

      controller.addListener(() {
        final input = double.tryParse(
          controller.text.replaceAll(
            ',',
            '.',
          ),
        );

        if (!mounted) return;

        if (input != null && input > 0) {
          if (cart[productName] != input) {
            setState(() {
              cart[productName] = input;
            });
          }
        } else {
          if (cart.containsKey(productName)) {
            setState(() {
              cart.remove(productName);
            });
          }
        }
      });

      controllers[productName] =
          controller;
    }

    return controllers[productName]!;
  }

  // ---------------------------------------------------------------------------
  // PRODUCT CARD
  // ---------------------------------------------------------------------------
// ---------------------------------------------------------------------------
// PRODUCT CARD
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// PRODUCT CARD
// ---------------------------------------------------------------------------

  Widget _buildProductCard({
    required Map<String, dynamic> product,
    required int index,
    required bool isCompact,
  }) {
    final productName = product['name'].toString();

    final price = product['price'] is int
        ? (product['price'] as int).toDouble()
        : (product['price'] ?? 0.0) as double;

    final unitType = product['unit_type'] ?? '';

    final isPacked = product['is_packed'] == true;

    final qty = cart[productName] ?? 0.0;

    final controller = isPacked
        ? null
        : _getController(
      productName,
      qty,
    );

    final isHovered = hoveredIndex == index;

    return MouseRegion(
      onEnter: (_) {
        if (!mounted) return;

        setState(() {
          hoveredIndex = index;
        });
      },
      onExit: (_) {
        if (!mounted) return;

        setState(() {
          hoveredIndex = -1;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,

        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isHovered
                ? primaryTeal.withOpacity(0.35)
                : Colors.grey.shade200,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(
                isHovered ? 0.08 : 0.025,
              ),
              blurRadius: isHovered ? 12 : 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),

        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 13 : 16,
            vertical: isCompact ? 10 : 12,
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [

              // -------------------------------------------------------------
              // PRODUCT NAME
              // -------------------------------------------------------------

              Text(
                productName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: isCompact ? 13 : 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF263238),
                  height: 1.25,
                ),
              ),

              const SizedBox(height: 3),

              // -------------------------------------------------------------
              // PRICE / UNIT
              // -------------------------------------------------------------

              Text(
                "₹${price.toStringAsFixed(0)} / $unitType",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: isCompact ? 10.5 : 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade600,
                ),
              ),

              const SizedBox(height: 9),

              // -------------------------------------------------------------
              // QUANTITY + AMOUNT + DELETE
              // -------------------------------------------------------------

              Row(
                children: [

                  // Quantity / weight control
                  if (isPacked)
                    _buildPackedQuantityControl(
                      productName,
                      isCompact,
                    )
                  else
                    SizedBox(
                      width: isCompact ? 125 : 150,
                      child: _buildWeightQuantityControl(
                        controller!,
                        isCompact,
                      ),
                    ),

                  const Spacer(),

                  // Amount
                  Text(
                    "₹${(price * qty).toStringAsFixed(0)}",
                    style: GoogleFonts.poppins(
                      fontSize: isCompact ? 13 : 14,
                      fontWeight: FontWeight.w800,
                      color: darkTeal,
                    ),
                  ),

                  SizedBox(
                    width: isCompact ? 7 : 10,
                  ),

                  // Delete button
                  _buildDeleteButton(
                    productName,
                    isCompact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildPackedQuantityControl(
      String productName,
      bool isCompact,
      ) {
    final currentQty = (cart[productName] ?? 0).toInt();

    return Container(
      width: isCompact ? 125 : 145,
      height: isCompact ? 38 : 40,
      decoration: BoxDecoration(
        color: const Color(0xFFF8F7FF),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: primaryTeal.withOpacity(0.25),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [

          // MINUS
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              setState(() {
                final newQty = currentQty - 1;

                if (newQty <= 0) {
                  cart.remove(productName);
                } else {
                  cart[productName] =
                      newQty.toDouble();
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
              ),
              child: Icon(
                Icons.remove_rounded,
                size: 19,
                color: currentQty > 0
                    ? primaryTeal
                    : Colors.grey.shade400,
              ),
            ),
          ),

          // VALUE
          Text(
            "$currentQty",
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),

          // PLUS
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              setState(() {
                cart[productName] =
                    (currentQty + 1).toDouble();
              });
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 10,
              ),
              child: Icon(
                Icons.add_rounded,
                size: 19,
                color: primaryTeal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeightQuantityControl(
      TextEditingController controller,
      bool isCompact,
      ) {
    return SizedBox(
      height: isCompact ? 38 : 40,
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
        ),
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF263238),
        ),
        decoration: InputDecoration(
          labelText: "Qty (Kg or SC)",
          labelStyle: GoogleFonts.poppins(
            fontSize: 9,
            color: Colors.grey.shade600,
          ),
          filled: true,
          fillColor: const Color(0xFFF8FAFA),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 4,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(
              color: Colors.grey.shade200,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(
              color: Colors.grey.shade200,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: const BorderSide(
              color: primaryTeal,
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }
  Widget _buildDeleteButton(
      String productName,
      bool isCompact,
      ) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        setState(() {
          cart.remove(productName);
          controllers[productName]?.clear();
        });
      },
      child: Container(
        width: isCompact ? 38 : 40,
        height: isCompact ? 38 : 40,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Colors.grey.shade200,
          ),
        ),
        child: Icon(
          Icons.delete_outline_rounded,
          size: isCompact ? 18 : 19,
          color: Colors.grey.shade600,
        ),
      ),
    );
  }
  // ---------------------------------------------------------------------------
  // SEARCH
  // ---------------------------------------------------------------------------

  Widget _buildSearchBar(
      bool isMobile,
      ) {
    return TextField(
      controller: searchController, // 1. ADD THIS LINE
      onChanged: (value) {
        searchQuery =
            value.trim();

        filterProducts();
      },
      style: GoogleFonts.poppins(
        fontSize: 13,
      ),
      decoration:
      InputDecoration(
        hintText:
        "Search products...",
        hintStyle:
        GoogleFonts.poppins(
          fontSize: 13,
          color:
          Colors.grey.shade500,
        ),
        prefixIcon:
        const Icon(
          Icons.search_rounded,
          color: primaryTeal,
        ),
        suffixIcon:
        searchQuery.isNotEmpty
            ? IconButton(
          onPressed: () {
            setState(() {
              searchQuery =
              "";
            });

            searchController.clear(); // 2. CLEAR THE TEXTFIELD VISUALLY
            FocusScope.of(context).unfocus(); // 3. HIDE THE KEYBOARD (Optional UX bonus)

            filterProducts();
          },
          icon: const Icon(
            Icons
                .close_rounded,
          ),
        )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
        const EdgeInsets
            .symmetric(
          vertical: 14,
        ),
        // ... Keep the rest of your border styling exactly the same ...
        border:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(
            16,
          ),
          borderSide:
          BorderSide(
            color:
            Colors.grey.shade200,
          ),
        ),
        enabledBorder:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(
            16,
          ),
          borderSide:
          BorderSide(
            color:
            Colors.grey.shade200,
          ),
        ),
        focusedBorder:
        OutlineInputBorder(
          borderRadius:
          BorderRadius.circular(
            16,
          ),
          borderSide:
          const BorderSide(
            color: primaryTeal,
            width: 1.4,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CATEGORY CHIPS
  // ---------------------------------------------------------------------------

  Widget _buildCategoryBar() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection:
        Axis.horizontal,
        itemCount:
        categories.length,
        separatorBuilder:
            (_, __) =>
        const SizedBox(
          width: 8,
        ),
        itemBuilder:
            (context, index) {
          final category =
          categories[index];

          final selected =
              selectedCategory ==
                  category;

          return ChoiceChip(
            label: Text(
              category,
              style:
              GoogleFonts.poppins(
                fontSize: 11,
                fontWeight:
                selected
                    ? FontWeight.w600
                    : FontWeight.w500,
                color: selected
                    ? Colors.white
                    : const Color(
                  0xFF455A64,
                ),
              ),
            ),
            selected: selected,
            onSelected: (_) {
              setState(() {
                selectedCategory =
                    category;
              });

              filterProducts();
            },
            selectedColor:
            primaryTeal,
            backgroundColor:
            Colors.white,
            side: BorderSide(
              color: selected
                  ? primaryTeal
                  : Colors.grey.shade200,
            ),
            shape:
            RoundedRectangleBorder(
              borderRadius:
              BorderRadius.circular(
                12,
              ),
            ),
            padding:
            const EdgeInsets
                .symmetric(
              horizontal: 5,
            ),
            showCheckmark: false,
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // VOICE STATUS
  // ---------------------------------------------------------------------------

  Widget _buildVoiceStatus() {
    if (!isListening &&
        recognizedText.isEmpty) {
      return const SizedBox.shrink();
    }

    return AnimatedContainer(
      duration:
      const Duration(milliseconds: 200),
      margin:
      const EdgeInsets.only(
        top: 10,
      ),
      padding:
      const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: isListening
            ? const Color(0xFFFFEBEE)
            : lightTeal,
        borderRadius:
        BorderRadius.circular(14),
        border: Border.all(
          color: isListening
              ? Colors.red.shade100
              : Colors.teal.shade100,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isListening
                ? Icons.mic_rounded
                : Icons
                .check_circle_outline,
            color: isListening
                ? Colors.red
                : primaryTeal,
            size: 20,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              isListening
                  ? recognizedText.isEmpty
                  ? "Listening... Say a product and quantity"
                  : recognizedText
                  : recognizedText,
              maxLines: 2,
              overflow:
              TextOverflow.ellipsis,
              style:
              GoogleFonts.poppins(
                fontSize: 11,
                fontWeight:
                FontWeight.w600,
                color:
                const Color(
                  0xFF37474F,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      pageBackground,

      appBar: AppBar(
        elevation: 0,
        backgroundColor:
        Colors.white,
        surfaceTintColor:
        Colors.white,

        leading:
        IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: Color(0xFF263238),
          ),
          onPressed: () {
            Navigator.pop(context);
          },
        ),

        title: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Text(
              "Billing",
              style:
              GoogleFonts.poppins(
                fontSize: 18,
                fontWeight:
                FontWeight.w700,
                color:
                const Color(
                  0xFF263238,
                ),
              ),
            ),
            Text(
              widget.storeName,
              maxLines: 1,
              overflow:
              TextOverflow.ellipsis,
              style:
              GoogleFonts.poppins(
                fontSize: 10,
                color:
                Colors.grey.shade600,
              ),
            ),
          ],
        ),

        actions: [
          if (cart.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(
                right: 12,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _clearCart,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.red.shade100,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        //Icons.delete_outline_rounded,
                        Icons.delete_outline_outlined,
                        color: Colors.red.shade600,
                        size: 19,
                      ),

                      const SizedBox(width: 6),

                      Text(
                        "Clear all",
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),

      body: isLoading
          ? const Center(
        child:
        CircularProgressIndicator(
          color: primaryTeal,
        ),
      )
          : LayoutBuilder(
        builder:
            (context, constraints) {
          final width =
              constraints.maxWidth;

          final isMobile =
              width < 600;

          final isTablet =
              width >= 600 &&
                  width < 1000;

          final horizontalPadding =
          isMobile
              ? 12.0
              : 22.0;

          return Column(
            children: [
              // ---------------------------------------------------------
              // TOP CONTROLS
              // ---------------------------------------------------------

              Container(
                color:
                Colors.white,
                padding:
                EdgeInsets.fromLTRB(
                  horizontalPadding,
                  12,
                  horizontalPadding,
                  12,
                ),
                child:
                ConstrainedBox(
                  constraints:
                  const BoxConstraints(
                    maxWidth: 1400,
                  ),
                  child:
                  Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child:
                            _buildSearchBar(
                              isMobile,
                            ),
                          ),

                          const SizedBox(
                            width: 10,
                          ),

                          // Voice button
                          Material(
                            color:
                            isListening
                                ? Colors
                                .red
                                .shade50
                                : lightTeal,
                            borderRadius:
                            BorderRadius
                                .circular(
                              16,
                            ),
                            child:
                            InkWell(
                              borderRadius:
                              BorderRadius
                                  .circular(
                                16,
                              ),
                              onTap:
                              toggleListening,
                              child:
                              Container(
                                width:
                                isMobile
                                    ? 50
                                    : 54,
                                height:
                                isMobile
                                    ? 50
                                    : 54,
                                decoration:
                                BoxDecoration(
                                  borderRadius:
                                  BorderRadius
                                      .circular(
                                    16,
                                  ),
                                ),
                                child:
                                Icon(
                                  isListening
                                      ? Icons
                                      .mic_rounded
                                      : Icons
                                      .mic_none_rounded,
                                  color:
                                  isListening
                                      ? Colors.red
                                      : primaryTeal,
                                  size:
                                  24,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      _buildVoiceStatus(),

                      const SizedBox(
                        height: 10,
                      ),

                      _buildCategoryBar(),
                    ],
                  ),
                ),
              ),

              // ---------------------------------------------------------
              // PRODUCTS
              // ---------------------------------------------------------

              Expanded(
                child:
                filteredProducts
                    .isEmpty
                    ? _buildNoProducts()
                    : LayoutBuilder(
                  builder:
                      (
                      context,
                      gridConstraints,
                      ) {
                    final gridWidth =
                        gridConstraints
                            .maxWidth;

                    int
                    crossAxisCount;

                    if (gridWidth < 600) {
                      // Phone
                      crossAxisCount = 1;
                    } else if (gridWidth < 900) {
                      // Small tablet
                      crossAxisCount = 2;
                    } else if (gridWidth < 1200) {
                      crossAxisCount = 2;
                    } else {
                      crossAxisCount = (gridWidth / 190).floor();

                      if (crossAxisCount <=5) {
                        crossAxisCount = 3;
                      }

                      if (crossAxisCount > 5) {
                        crossAxisCount = 4;
                      }
                    }

                    final isCompact =
                        gridWidth <
                            500;

                    return GridView.builder(
                      padding:
                      EdgeInsets.fromLTRB(
                        horizontalPadding,
                        14,
                        horizontalPadding,
                        100,
                      ),
                      gridDelegate:
                      SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount:
                        crossAxisCount,
                        crossAxisSpacing:
                        isMobile
                            ? 10
                            : 14,
                        mainAxisSpacing:
                        isMobile
                            ? 10
                            : 14,
                        mainAxisExtent: gridWidth < 500
                            ? 120
                            : gridWidth < 800
                            ? 130
                            : 150,
                      ),
                      itemCount:
                      filteredProducts
                          .length,
                      itemBuilder:
                          (
                          context,
                          index,
                          ) {
                        return _buildProductCard(
                          product:
                          filteredProducts[
                          index],
                          index:
                          index,
                          isCompact:
                          isCompact,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),

      // -----------------------------------------------------------------------
      // FLOATING ACTIONS
      // -----------------------------------------------------------------------
      floatingActionButton: cart.isNotEmpty
          ? SafeArea(
        child: FloatingActionButton.extended(
          heroTag: "cart",
          backgroundColor: darkTeal,
          foregroundColor: Colors.white,
          elevation: 5,
          onPressed: showCartSheet,
          icon: const Icon(
            Icons.shopping_cart_rounded,
          ),
          label: Text(
            "Cart ${cart.length}",
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      )
          : null,
    );
  }

  // ---------------------------------------------------------------------------
  // NO PRODUCTS
  // ---------------------------------------------------------------------------

  Widget _buildNoProducts() {
    return Center(
      child: Column(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration:
            const BoxDecoration(
              color: lightTeal,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons
                  .search_off_rounded,
              color: primaryTeal,
              size: 32,
            ),
          ),

          const SizedBox(height: 14),

          Text(
            "No products found",
            style:
            GoogleFonts.poppins(
              fontSize: 16,
              fontWeight:
              FontWeight.w600,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            "Try another search or category",
            style:
            GoogleFonts.poppins(
              fontSize: 12,
              color:
              Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}

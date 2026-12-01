import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class CustomerDetailPage extends StatefulWidget {
  final String storeId;
  final String storeTmZn;
  final String storeName;
  final String custId;
  final String custName;
  final String custPhone;
  final num outstanding;
  final String status;

  const CustomerDetailPage({
    super.key,
    required this.storeId,
    required this.storeTmZn,
    required this.storeName,
    required this.custId,
    required this.custName,
    required this.custPhone,
    required this.outstanding,
    required this.status,
  });

  @override
  State<CustomerDetailPage> createState() =>
      _CustomerDetailPageState();
}

class _CustomerDetailPageState
    extends State<CustomerDetailPage> {

  bool loading = true;

  bool saving = false;
  bool refreshParent = false;

  late num outstanding;

  late String status;
  late String custName;
  late String custPhone;

  List<Map<String, dynamic>> transactions = [];

  String get customerTransTable =>
      "${widget.storeId}_customer_trans";

  String get customerTable =>
      "${widget.storeId}_customers";

  @override
  void initState() {

    super.initState();

    outstanding = widget.outstanding;

    status = widget.status;
    custName = widget.custName;
    custPhone = widget.custPhone;

    loadTransactions();
  }

  //////////////////////////////////////////////////////
  /// LOAD TRANSACTIONS
  //////////////////////////////////////////////////////

  Future<void> loadTransactions() async {

    try {

      final response =
      await Supabase.instance.client

          .from(customerTransTable)

          .select()

          .eq("cust_id", widget.custId)

          .order(
        "trans_date",
        ascending: false,
      );

      setState(() {

        transactions =
        List<Map<String, dynamic>>.from(response);

        loading = false;
      });

    } catch (e) {

      loading = false;

      if (mounted) {

        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(
            content: Text(e.toString()),
          ),
        );
      }
    }
  }

  //////////////////////////////////////////////////////
  /// LOAD CUSTOMER
//////////////////////////////////////////////////////

  Future<void> loadCustomer() async {

    final response =
    await Supabase.instance.client

        .from(customerTable)

        .select()

        .eq(
      "cust_id",
      widget.custId,
    )

        .single();

    setState(() {

      outstanding =
          response["total_outstanding"] ?? 0;

      status =
          response["status"] ?? "Pending";
      custName=
          response["cust_name"] ?? "empty";
      custPhone=
          response["cust_phn"].toString();
    });
  }

  //////////////////////////////////////////////////////
  /// ADD CREDIT / PAYMENT
//////////////////////////////////////////////////////

  Future<void> showTransactionDialog(
      String type,
      ) async {

    final amountController =
    TextEditingController();

    await showDialog(

      context: context,

      builder: (context) {

        return AlertDialog(

          title: Text(

            type == "C"

                ? "Add Credit"

                : "Add Payment",
          ),

          content: TextField(

            controller: amountController,

            keyboardType:
            const TextInputType.numberWithOptions(
              decimal: true,
            ),

            decoration: const InputDecoration(

              labelText: "Amount",

              border: OutlineInputBorder(),
            ),
          ),

          actions: [

            TextButton(

              onPressed: () {

                Navigator.pop(context);

              },

              child: const Text("Cancel"),
            ),

            ElevatedButton(

              onPressed: saving
                  ? null
                  : () async {

                if (amountController.text
                    .trim()
                    .isEmpty) {

                  ScaffoldMessenger.of(context)
                      .showSnackBar(

                    const SnackBar(

                      content: Text(
                        "Enter Amount",
                      ),
                    ),
                  );

                  return;
                }

                final amount =

                    num.tryParse(
                      amountController.text,
                    ) ??
                        0;

                if (amount <= 0) {

                  ScaffoldMessenger.of(context)
                      .showSnackBar(

                    const SnackBar(

                      content: Text(
                        "Invalid Amount",
                      ),
                    ),
                  );

                  return;
                }

                try {

                  setState(() {

                    saving = true;

                  });

                  await Supabase.instance.client.rpc(

                    "update_customer_transaction",

                    params: {

                      "p_store_id":
                      widget.storeId,

                      "p_cust_id":
                      widget.custId,

                      "p_amount":
                      amount,

                      "p_type":
                      type,

                      "p_tz":
                      widget.storeTmZn,
                    },
                  );

                  if (!mounted) return;

                  Navigator.pop(context);
                  refreshParent = true;

                  await loadTransactions();

                  await loadCustomer();

                  ScaffoldMessenger.of(context)
                      .showSnackBar(

                    SnackBar(

                      content: Text(

                        type == "C"

                            ? "Credit Added"

                            : "Payment Added",
                      ),
                    ),
                  );

                } catch (e) {

                  ScaffoldMessenger.of(context)
                      .showSnackBar(

                    SnackBar(

                      content: Text(
                        e.toString(),
                      ),
                    ),
                  );

                } finally {

                  if (mounted) {

                    setState(() {

                      saving = false;

                    });
                  }
                }
              },

              child: saving

                  ? const SizedBox(

                height: 18,

                width: 18,

                child:
                CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )

                  : const Text("Save"),
            ),
          ],
        );
      },
    );
  }

  Future<void> showEditCustomerDialog() async {

    final nameController =
    TextEditingController(text: custName);

    final phoneController =
    TextEditingController(text: custPhone);

    await showDialog(

      context: context,

      builder: (context) {

        return AlertDialog(

          title: const Text("Edit Customer"),

          content: Column(

            mainAxisSize: MainAxisSize.min,

            children: [

              TextField(

                controller: nameController,

                decoration: const InputDecoration(

                  labelText: "Customer Name",

                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 15),

              TextField(

                controller: phoneController,

                keyboardType: TextInputType.phone,

                decoration: const InputDecoration(

                  labelText: "Phone Number",

                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),

          actions: [

            TextButton(

              onPressed: () {

                Navigator.pop(context);

              },

              child: const Text("Cancel"),
            ),

            ElevatedButton(

              child: const Text("Save"),

              onPressed: () async {

                ////////////////////////////////////////////
                /// Validation
                ////////////////////////////////////////////

                if (nameController.text.trim().isEmpty ||
                    phoneController.text.trim().isEmpty) {

                  ScaffoldMessenger.of(context).showSnackBar(

                    const SnackBar(

                      content:
                      Text("Fill all fields"),
                    ),
                  );

                  return;
                }

                try {

                  await Supabase.instance.client.rpc(

                    "edit_customer",

                    params: {
                      "p_store_id":
                      widget.storeId,
                      "p_cust_id":
                      widget.custId,
                      "p_name":
                      nameController.text.trim(),
                      "p_phno":
                      num.parse(
                        phoneController.text.trim(),
                      ),
                    },
                  );

                  if (!mounted) return;

                  Navigator.pop(context);
                  refreshParent = true;

                  await loadCustomer();

                  ScaffoldMessenger.of(context).showSnackBar(

                    const SnackBar(

                      content: Text(
                        "Customer Updated",
                      ),
                    ),
                  );

                } catch (e) {

                  ScaffoldMessenger.of(context).showSnackBar(

                    SnackBar(

                      content:
                      Text(e.toString()),
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> showDeleteCustomerDialog() async {

    final confirm = await showDialog<bool>(

      context: context,

      builder: (context) {

        return AlertDialog(

          title: const Text("Delete Customer"),

          content: Text(

            "Delete $custName?\n\n"

                "This will permanently delete the customer and all transaction history.",

          ),

          actions: [

            TextButton(

              onPressed: () {

                Navigator.pop(context, false);

              },

              child: const Text("Cancel"),
            ),

            ElevatedButton(

              style: ElevatedButton.styleFrom(

                backgroundColor: Colors.red,
              ),

              onPressed: () {

                Navigator.pop(context, true);

              },

              child: const Text("Delete"),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {

      setState(() {

        saving = true;

      });

      await Supabase.instance.client.rpc(

        "delete_customer",

        params: {

          "p_store_id": widget.storeId,

          "p_cust_id": widget.custId,
        },
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(

        const SnackBar(

          content: Text("Customer deleted successfully"),
        ),
      );

      Navigator.pop(context, true);

    } catch (e) {

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(

        SnackBar(

          content: Text(e.toString()),
        ),
      );

    } finally {

      if (mounted) {

        setState(() {

          saving = false;

        });
      }
    }
  }

  //whatsapp

  Future<void> sendWhatsAppReminder() async {
    final phone = custPhone.replaceAll(RegExp(r'[^0-9]'), '');

    if (phone.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Customer phone number is not available"),
        ),
      );

      return;
    }

    final message =
        "Hi $custName,\n\n"
        "This is a friendly reminder regarding your outstanding amount "
        "of ₹${outstanding.toStringAsFixed(2)}.\n\n"
        "Please make the payment at your convenience.\n\n"
        "Thank you!\n"
        "${widget.storeName}";

    final encodedMessage = Uri.encodeComponent(message);

    final uri = Uri.parse(
      "https://wa.me/91$phone?text=$encodedMessage",
    );

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Unable to open WhatsApp"),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Unable to open WhatsApp"),
        ),
      );
    }
  }

  //////////////////////////////////////////////////////
  /// UI
  //////////////////////////////////////////////////////

  @override
  Widget build(BuildContext context) {

    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          Navigator.pop(context, refreshParent);
        },
        child: Scaffold(

          appBar: AppBar(
            title: const Text("Customer Details",

            style: TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          backgroundColor: Colors.teal,
          iconTheme: const IconThemeData(
            color: Colors.white,
          ),
          ),

      body: loading

          ? const Center(
        child: CircularProgressIndicator(),
      )

          : ListView(

        padding: const EdgeInsets.all(16),

        children: [

          /////////////////////////////////////////////
          /// CUSTOMER CARD
          /////////////////////////////////////////////

          Card(

            elevation: 2,

            child: Padding(

              padding: const EdgeInsets.all(16),

              child: Column(

                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [

                  Text(

                    custName,

                    style: const TextStyle(

                      fontSize: 24,

                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Row(

                    children: [

                      const Icon(Icons.phone),

                      const SizedBox(width: 8),

                      Text(custPhone),
                    ],
                  ),

                  const SizedBox(height: 20),

                  const Text(

                    "Outstanding",

                    style: TextStyle(

                      fontWeight: FontWeight.bold,

                      fontSize: 16,
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(

                    "₹${outstanding.toStringAsFixed(2)}",

                    style: const TextStyle(

                      fontSize: 30,

                      fontWeight: FontWeight.bold,

                      color: Colors.red,
                    ),
                  ),

                  const SizedBox(height: 15),

                  Row(
                    children: [
                      // STATUS
                      Chip(
                        label: Text(
                          status,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        backgroundColor:
                        status == "Pending"
                            ? Colors.orange.shade200
                            : Colors.green.shade200,
                      ),

                      const SizedBox(width: 10),

                      // WHATSAPP REMINDER
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: outstanding > 0
                              ? sendWhatsAppReminder
                              : null,
                          icon: const Icon(
                            Icons.chat_rounded,
                            size: 19,
                          ),
                          label: const Text(
                            "WhatsApp Reminder",
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(

                              fontWeight: FontWeight.w700,

                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            //backgroundColor: const Color(0xFF25D366),
                            //foregroundColor: Colors.white,
                            backgroundColor: Colors.white70,
                            foregroundColor: Colors.teal,
                            disabledBackgroundColor: Colors.grey.shade200,
                            disabledForegroundColor: Colors.grey.shade500,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),


                  const SizedBox(height: 20),

                  Row(

                    children: [

                      Expanded(

                        child: ElevatedButton.icon(

                          icon: const Icon(Icons.edit),

                          label: const Text("Edit Customer"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            foregroundColor: Colors.white,),

                          onPressed: showEditCustomerDialog,
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(

                        child: ElevatedButton.icon(

                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            foregroundColor: Colors.white,),

                          icon: const Icon(Icons.delete),

                          label: const Text("Delete"),


                          onPressed: showDeleteCustomerDialog,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          /////////////////////////////////////////////
          /// TRANSACTIONS TITLE
          /////////////////////////////////////////////

          const Text(

            "Transaction History",

            style: TextStyle(

              fontSize: 18,

              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          /////////////////////////////////////////////
          /// TRANSACTION LIST
          /////////////////////////////////////////////

          ...transactions.map((transaction) {

            final type =
            transaction["type"].toString();

            final amount =
            (transaction["amount"] as num);

            final date = DateFormat(
              "dd-MMM-yyyy hh:mm a",
            ).format(

              DateTime.parse(
                transaction["trans_date"].toString(),
              ),
            );

            return Card(

              child: ListTile(

                leading: CircleAvatar(

                  backgroundColor:

                  type == "Credit"

                      ? Colors.red.shade100

                      : Colors.green.shade100,

                  child: Icon(

                    type == "Credit"

                        ? Icons.arrow_upward

                        : Icons.arrow_downward,

                    color:

                    type == "Credit"

                        ? Colors.red

                        : Colors.green,
                  ),
                ),

                title: Text(type),

                subtitle: Text(date),

                trailing: Text(

                  "₹${amount.toStringAsFixed(2)}",

                  style: TextStyle(

                    color:

                    type == "Credit"

                        ? Colors.red

                        : Colors.green,

                    fontWeight: FontWeight.bold,

                    fontSize: 16,
                  ),
                ),
              ),
            );

          }),

          const SizedBox(height: 30),

          /////////////////////////////////////////////
          /// ACTION BUTTONS
          /////////////////////////////////////////////

          Row(

            children: [

              Expanded(

                child: ElevatedButton.icon(

                  icon: const Icon(Icons.add),

                  label: const Text("Add Credit"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade100,
                    foregroundColor: Colors.red,),

                  onPressed: () {
                    // Next step
                    showTransactionDialog("C");
                  },
                ),
              ),

              const SizedBox(width: 15),

              Expanded(

                child: ElevatedButton.icon(

                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade100,
                    foregroundColor: Colors.green,),

                  icon: const Icon(Icons.payments),

                  label: const Text("Add Payment"),

                  onPressed: () {
                    // Next step
                    showTransactionDialog("P");
                  },
                ),
              ),
            ],
          ),
        ],
      ),
        ),
    );
  }
}
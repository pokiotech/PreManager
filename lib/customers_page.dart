import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'customer_detail_page.dart';

class CustomersPage extends StatefulWidget {
  final String storeId;
  final String storeTmZn;
  final String storeName;

  const CustomersPage({
    super.key,
    required this.storeId,
    required this.storeTmZn,
    required this.storeName,
  });

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  bool loading = true;

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> filteredCustomers = [];

  double totalOutstanding = 0;

  String get customersTable =>
      "${widget.storeId}_customers";

  @override
  void initState() {
    super.initState();
    loadCustomers();
  }

  //////////////////////////////////////////////////////
  /// LOAD CUSTOMERS
  //////////////////////////////////////////////////////

  Future<void> loadCustomers() async {
    setState(() {
      loading = true;
    });

    try {
      final response = await Supabase.instance.client
          .from(customersTable)
          .select()
          .order('cust_name');

      double outstanding = 0;

      for (final customer in response) {
        outstanding +=
            ((customer['total_outstanding'] ?? 0) as num)
                .toDouble();
      }

      setState(() {
        customers = List<Map<String, dynamic>>.from(response);
        filteredCustomers = customers;
        totalOutstanding = outstanding;
        loading = false;
      });
    } catch (e) {
      setState(() {
        loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
        ),
      );
    }
  }

  //////////////////////////////////////////////////////
  /// SEARCH
  //////////////////////////////////////////////////////

  void searchCustomer(String value) {
    value = value.toLowerCase();

    setState(() {
      filteredCustomers = customers.where((customer) {
        return customer["cust_name"]
            .toString()
            .toLowerCase()
            .contains(value) ||
            customer["cust_phn"]
                .toString()
                .contains(value);
      }).toList();
    });
  }

  //////////////////////////////////////////////////////
  /// UI
  //////////////////////////////////////////////////////

  @override
  Widget build(BuildContext context) {
    //general screen size differentiation for
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmall = screenWidth < 420;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const  Text(
          "Customers",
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
      body: loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : RefreshIndicator(
        onRefresh: loadCustomers,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [

            ////////////////////////////////////////////////////
            /// SUMMARY CARD
            ////////////////////////////////////////////////////

            Card(
              elevation: 4,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isSmall ? 10 : 18,
                  vertical: 18,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [

                    // --------------------------------------------------
                    // LEFT - OUTSTANDING AMOUNT
                    // --------------------------------------------------

                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [

                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.account_balance_wallet_rounded,
                                color: Colors.teal,
                                size: isSmall ? 18 : 21,
                              ),

                              SizedBox(
                                width: isSmall ? 5 : 7,
                              ),

                              Flexible(
                                child: Text(
                                  "Outstanding Amount",
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  softWrap: true,
                                  style: TextStyle(
                                    fontSize: isSmall ? 13 : 16,
                                    color: Colors.black,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              "₹${totalOutstanding.toStringAsFixed(2)}",
                              style: TextStyle(
                                fontSize: isSmall ? 22 : 26,
                                color: Colors.teal,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // --------------------------------------------------
                    // DIVIDER
                    // --------------------------------------------------

                    SizedBox(
                      height: isSmall ? 65 : 70,
                      child: const VerticalDivider(
                        thickness: 1,
                        width: 24,
                      ),
                    ),

                    // --------------------------------------------------
                    // RIGHT - CUSTOMERS WITH DEBT
                    // --------------------------------------------------

                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [

                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.people_alt_rounded,
                                color: Colors.orange,
                                size: isSmall ? 18 : 21,
                              ),

                              SizedBox(
                                width: isSmall ? 5 : 7,
                              ),

                              Flexible(
                                child: Text(
                                  "Customers with Debt",
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  softWrap: true,
                                  style: TextStyle(
                                    fontSize: isSmall ? 13 : 16,
                                    color: Colors.black,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          Text(
                            filteredCustomers.length.toString(),
                            style: TextStyle(
                              fontSize: isSmall ? 22 : 26,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            ////////////////////////////////////////////////////
            /// SEARCH
            ////////////////////////////////////////////////////

            TextField(
              onChanged: searchCustomer,
              decoration: InputDecoration(
                hintText: "Search customer by name or phone",
                prefixIcon: const Icon(Icons.search,color: Colors.teal,),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Colors.teal.shade300,
                    width: 1.2,
                  ),
                ),

                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Colors.teal,
                    width: 2,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 15),

            ////////////////////////////////////////////////////
            /// ADD CUSTOMER BUTTON
            ////////////////////////////////////////////////////

            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                onPressed: () async{

                  final nameController = TextEditingController();
                  final phoneController = TextEditingController();
                  final amountController = TextEditingController();

                  await showDialog(

                    context: context,

                    builder: (context) {

                      return AlertDialog(

                        title: const Text("Add Customer"),

                        content: SingleChildScrollView(

                          child: Column(

                            mainAxisSize: MainAxisSize.min,

                            children: [

                              TextField(
                                controller: nameController,
                                decoration: const InputDecoration(
                                  labelText: "Customer Name",
                                ),
                              ),

                              const SizedBox(height: 15),

                              TextField(
                                controller: phoneController,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: "Mobile Number",
                                ),
                              ),

                              const SizedBox(height: 15),

                              TextField(
                                controller: amountController,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: "Outstanding Amount",
                                ),
                              ),
                            ],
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

                            child: const Text("Save"),

                            onPressed: () async {

                              if (!RegExp(r'^[0-9]{10}$').hasMatch(phoneController.text.trim())) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Mobile number must be exactly 10 digits')),
                                );
                                return;
                              }

                              if (nameController.text.trim().isEmpty ||
                                  phoneController.text.trim().isEmpty ||
                                  amountController.text.trim().isEmpty) {

                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text("Please fill all fields"),
                                  ),
                                );

                                return;
                              }

                              try {
                                final now = DateTime.now();
                                //final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(now);

                                final yyyymm = DateFormat('yyMM').format(DateTime.now());

                                await Supabase.instance.client.rpc(
                                  'add_customer',
                                  params: {
                                    'p_store_id': widget.storeId,
                                    'p_name': nameController.text.trim(),
                                    'p_phno': num.parse(phoneController.text.trim()),
                                    'p_amount': num.parse(amountController.text.trim()),
                                    'p_tz': widget.storeTmZn,
                                    'p_yyyymm': yyyymm,
                                  },
                                );

                                if (!mounted) return;

                                Navigator.pop(context);

                                await loadCustomers();

                                ScaffoldMessenger.of(context).showSnackBar(

                                  const SnackBar(

                                    content: Text(
                                      "Customer Added Successfully",
                                    ),
                                  ),
                                );

                              } catch (e) {

                                ScaffoldMessenger.of(context)
                                    .showSnackBar(

                                  SnackBar(
                                    content: Text(e.toString()),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      );
                    },
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text("Add Customer",
                  style: TextStyle(
                    color: Colors.white,
                  ),),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,)
              ),
            ),

            const SizedBox(height: 20),

            ////////////////////////////////////////////////////
            /// CUSTOMER LIST
            ////////////////////////////////////////////////////

            ...filteredCustomers.map(
                  (customer) {
                final outstanding =
                ((customer['total_outstanding'] ?? 0)
                as num)
                    .toDouble();

                Color statusColor;

                if (outstanding == 0) {
                  statusColor = Colors.green;
                } else if (outstanding < 5000) {
                  statusColor = Colors.orange;
                } else {
                  statusColor = Colors.red;
                }

                return Card(
                  margin:
                  const EdgeInsets.only(bottom: 15),
                  child: Padding(
                    padding:
                    const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [

                        //////////////////////////////////////////////////
                        /// NAME
                        //////////////////////////////////////////////////

                        Row(
                          children: [
                            CircleAvatar(
                              radius: 7,
                              backgroundColor:
                              statusColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                customer["cust_name"]?.toString() ?? "",
                                style:
                                const TextStyle(
                                  fontSize: 20,
                                  fontWeight:
                                  FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 10),

                        //////////////////////////////////////////////////
                        /// PHONE
                        //////////////////////////////////////////////////

                        Row(
                          children: [
                            const Icon(
                              Icons.phone,
                              size: 18,
                              color: Colors.teal,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              customer["cust_phn"]?.toString() ?? "",
                              style:
                              const TextStyle(
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 15),

                        //////////////////////////////////////////////////
                        /// OUTSTANDING
                        //////////////////////////////////////////////////

                        const Text(
                          "Outstanding",
                          style: TextStyle(
                            color: Colors.grey,
                          ),
                        ),

                        Text(
                          "₹${outstanding.toStringAsFixed(2)}",
                          style:  TextStyle(
                            fontSize: 24,
                            //color: Colors.red,
                            color: Colors.red.shade400,
                            fontWeight:
                            FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 10),

                        Row(
                          children: [
                            const Text(
                              "Status : ",
                              style: TextStyle(
                                //fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                customer["status"]?.toString() ?? "",
                                style: TextStyle(
                                  fontSize: isSmall ? 14 : 15,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 15),

                        Align(
                          alignment:
                          Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: () async{

                              final result =  await Navigator.push(

                                context,

                                MaterialPageRoute(

                                  builder: (_) => CustomerDetailPage(

                                    storeId: widget.storeId,
                                    storeTmZn: widget.storeTmZn,
                                      storeName: widget.storeName,
                                    custId: customer["cust_id"].toString(),
                                    custName: customer["cust_name"].toString(),
                                    custPhone: customer["cust_phn"].toString(),
                                    outstanding: customer["total_outstanding"] as num,
                                    status: customer["status"].toString(),
                                  ),
                                ),
                              );
                              if (result == true) {

                                await loadCustomers();

                              }
                            },
                            child: const Text(
                              "View Details",
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.teal,
                              side: const BorderSide(
                                color: Colors.teal,
                                width: 1.4,
                              ),
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(24),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
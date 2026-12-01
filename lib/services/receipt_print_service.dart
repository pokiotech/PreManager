
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'printer_service.dart';

class ReceiptItem {
final String name;
final double qty;
final double amount;


ReceiptItem({
required this.name,
required this.qty,
required this.amount,
});
}
// added for receipt format two
class ReceiptItemTwo {
  final String name;
  final double qty;
  final double amount;
// added for receipt format two
  final double price;


  ReceiptItemTwo({
    required this.name,
    required this.qty,
    required this.amount,
// added for receipt format two
    required this.price,
  });
}
// end receipt format two

class ReceiptPrintService {
final PrinterService _printerService = PrinterService();


Future<bool> printReceipt({
required String storeName,
required String storePlace,
required String storeMobile,
required String billNo,
required String date,
required List<ReceiptItem> items,
required double total,
required String paymentMode,
}) async {
try {
final profile = await CapabilityProfile.load();

final generator = Generator(
PaperSize.mm58,
profile,
);

List<int> bytes = [];

bytes += generator.reset();

// Store name
bytes += generator.text(
storeName,
styles: const PosStyles(
align: PosAlign.center,
bold: true,
),
);

bytes += generator.text(
storePlace,
styles: const PosStyles(
align: PosAlign.center,
),
);

bytes += generator.hr();


// Bill information
bytes += generator.text('Bill No: $billNo');
bytes += generator.text('Date: $date');

bytes += generator.hr();

// Header
bytes += generator.row([
PosColumn(
text: 'Item',
width: 6,
styles: const PosStyles(
bold: true,
),
),
PosColumn(
text: 'Qty',
width: 2,
styles: const PosStyles(
align: PosAlign.right,
bold: true,
),
),
PosColumn(
text: 'Amount',
width: 4,
styles: const PosStyles(
align: PosAlign.right,
bold: true,
),
),
]);

// Items
for (final item in items) {
bytes += generator.row([
PosColumn(
text: item.name,
width: 6,
),
PosColumn(
text: _formatQty(item.qty),
width: 2,
styles: const PosStyles(
align: PosAlign.right,
),
),
PosColumn(
text: item.amount.toStringAsFixed(2),
width: 4,
styles: const PosStyles(
align: PosAlign.right,
),
),
]);
}

bytes += generator.hr();

// Total
bytes += generator.row([
PosColumn(
text: 'TOTAL',
width: 7,
styles: const PosStyles(
bold: true,
),
),
PosColumn(
text: total.toStringAsFixed(2),
width: 5,
styles: const PosStyles(
align: PosAlign.right,
bold: true,
),
),
]);

// Payment mode
bytes += generator.text(
'Payment: ${paymentMode.toUpperCase()}',
styles: const PosStyles(
align: PosAlign.right,
),
);

bytes += generator.hr();

// Footer
bytes += generator.text(
'Thank You!',
styles: const PosStyles(
align: PosAlign.center,
bold: true,
),
);

bytes += generator.text(
'Ph: $storeMobile',
styles: const PosStyles(
align: PosAlign.center,
),
);

bytes += generator.feed(3);

return await _printerService.printBytes(bytes);
} catch (e) {
return false;
}
}

// receipt format two
  Future<bool> printReceiptFormatTwo({
    required String storeName,
    required String storePlace,
    required String storeMobile,
    required String billNo,
    required String date,
    required List<ReceiptItemTwo> items,
    required double total,
    required String paymentMode,
  }) async {
    try {
      final profile = await CapabilityProfile.load();

      final generator = Generator(
        PaperSize.mm58,
        profile,
      );

      List<int> bytes = [];

      bytes += generator.reset();

// Store name
      bytes += generator.text(
        storeName,
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
        ),
      );

      bytes += generator.text(
        storePlace,
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
        ),
      );

      bytes += generator.hr();

// Bill information
      bytes += generator.text('Bill No: $billNo');
      bytes += generator.text('Date: $date');

      bytes += generator.hr();

      bytes += generator.text(
        'Product',
        styles: const PosStyles(
          align: PosAlign.left,
          bold: true,
        ),
      );
      bytes += generator.hr();

// Header
      bytes += generator.row([
        PosColumn(
          text: 'QTY',
          width: 4,
          styles: const PosStyles(
            align: PosAlign.center,
            bold: true,
          ),
        ),
        PosColumn(
          text: '| RATE |',
          width: 4,
          styles: const PosStyles(
            align: PosAlign.center,
            bold: true,
          ),
        ),
        PosColumn(
          text: 'Amount',
          width: 4,
          styles: const PosStyles(
            align: PosAlign.center,
            bold: true,
          ),
        ),
      ]);

// Items
      for (final item in items) {
        bytes += generator.row([
          PosColumn(
            text: item.name,
            width: 12,
          ),
        ]);
    bytes += generator.row([
    PosColumn(
    text: _formatQty(item.qty),
    width: 4,
    ),
    PosColumn(
    text: item.price.toStringAsFixed(2),
    width: 4,
    styles: const PosStyles(
    align: PosAlign.right,
    ),
    ),
    PosColumn(
    text: item.amount.toStringAsFixed(2),
    width: 4,
    styles: const PosStyles(
    align: PosAlign.right,
    ),
    ),
    ]);
    }

    bytes += generator.hr();

// Total
    bytes += generator.row([
    PosColumn(
    text: 'TOTAL',
    width: 7,
    styles: const PosStyles(
    bold: true,
    ),
    ),
    PosColumn(
    text: total.toStringAsFixed(2),
    width: 5,
    styles: const PosStyles(
    align: PosAlign.right,
    bold: true,
    ),
    ),
    ]);

// Payment mode
    bytes += generator.text(
    'Payment: ${paymentMode.toUpperCase()}',
    styles: const PosStyles(
    align: PosAlign.right,
    ),
    );

    bytes += generator.hr();

// Footer
    bytes += generator.text(
    'Thank You!',
    styles: const PosStyles(
    align: PosAlign.center,
    bold: true,
    ),
    );

    bytes += generator.text(
      'Ph: $storeMobile',
    styles: const PosStyles(
    align: PosAlign.center,
    ),
    );

    bytes += generator.feed(3);

    return await _printerService.printBytes(bytes);
    } catch (e) {
    return false;
    }
  }

// Receipt format two end

String _formatQty(double qty) {
if (qty == qty.roundToDouble()) {
return qty.toInt().toString();
}

return qty.toString();
}

// Temporary test method.
// We will remove this after the reusable receipt is verified.
Future<bool> printSampleReceipt() async {
return printReceiptFormatTwo(
storeName: 'Sample Fresh Food Centre',
storePlace: 'Ernakulam',
billNo: '260917001',
date: '17-09-2026',
items: [
ReceiptItemTwo(
name: 'Chicken Masala Kitchen Treasure',
qty: 2,
price:250.00,
amount: 500.00,
),
ReceiptItemTwo(
name: 'Tea',
qty: 2,
price:15.00,
amount: 30.00,
),
],
total: 530.00,
paymentMode: 'cash',
storeMobile:'9287654321'
);
}
}


import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'services/printer_service.dart';
import 'services/receipt_print_service.dart';

class PrinterTestPage extends StatefulWidget {
  const PrinterTestPage({super.key});

  @override
  State<PrinterTestPage> createState() => _PrinterTestPageState();
}

class _PrinterTestPageState extends State<PrinterTestPage> {
  final PrinterService _printerService = PrinterService();
  final ReceiptPrintService _receiptPrintService = ReceiptPrintService();

  List<BluetoothInfo> _printers = [];
  BluetoothInfo? _selectedPrinter;

  bool _bluetoothEnabled = false;
  bool _permissionGranted = false;
  bool _connected = false;
  bool _loading = false;

  String _status = 'Checking Bluetooth...';

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final bluetoothEnabled =
    await _printerService.isBluetoothEnabled();

    final permissionGranted =
    await _printerService.isBluetoothPermissionGranted();

    if (!mounted) return;

    setState(() {
      _bluetoothEnabled = bluetoothEnabled;
      _permissionGranted = permissionGranted;

      if (!bluetoothEnabled) {
        _status = 'Bluetooth is OFF';
      } else if (!permissionGranted) {
        _status = 'Bluetooth permission not granted';
      } else {
        _status = 'Bluetooth ready';
      }
    });

    if (bluetoothEnabled && permissionGranted) {
      await _loadPrinters();
      await _autoReconnect();
    }
  }

  Future<void> _loadPrinters() async {
    setState(() {
      _loading = true;
      _status = 'Loading paired printers...';
    });

    try {
      final printers = await _printerService.getPairedPrinters();

      if (!mounted) return;

      setState(() {
        _printers = printers;
        _loading = false;

        if (printers.isEmpty) {
          _status = 'No paired Bluetooth printers found';
        } else {
          _status = '${printers.length} paired device(s) found';
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _status = 'Failed to load printers';
      });
    }
  }

  Future<void> _autoReconnect() async {
    final hasSavedPrinter = await _printerService.hasSavedPrinter();

    if (!hasSavedPrinter) {
      return;
    }

    if (!mounted) return;

    setState(() {
      _loading = true;
      _status = 'Connecting to saved printer...';
    });

    final result = await _printerService.reconnectSavedPrinter();

    if (!mounted) return;

    if (result) {
      final printerName =
          await _printerService.getSavedPrinterName() ?? 'Saved Printer';

      if (!mounted) return;

      setState(() {
        _connected = true;
        _loading = false;
        _status = 'Connected to $printerName';
      });
    } else {
      setState(() {
        _connected = false;
        _loading = false;
        _status = 'Saved printer not available';
      });
    }
  }

  Future<void> _connectPrinter(BluetoothInfo printer) async {
    setState(() {
      _loading = true;
      _status = 'Connecting to ${printer.name}...';
    });

    try {
      final result = await _printerService.connect(
        printer.macAdress,
      );

      if (!mounted) return;

      if (result) {
        await _printerService.savePrinter(printer);

        if (!mounted) return;

        setState(() {
          _selectedPrinter = printer;
          _connected = true;
          _loading = false;
          _status = 'Connected to ${printer.name}';
        });
      }else {
        setState(() {
          _connected = false;
          _loading = false;
          _status = 'Could not connect to printer';
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _connected = false;
        _loading = false;
        _status = 'Connection failed';
      });
    }
  }



  Future<void> _disconnect() async {
    await _printerService.disconnect();

    if (!mounted) return;

    setState(() {
      _connected = false;
      _selectedPrinter = null;
      _status = 'Printer disconnected';
    });
  }

  Future<void> _printSampleBill() async {
    if (!_connected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please connect a printer first'),
        ),
      );
      return;
    }

    setState(() {
      _loading = true;
      _status = 'Printing sample bill...';
    });

    final result = await _receiptPrintService.printSampleReceipt();

    if (!mounted) return;

    setState(() {
      _loading = false;
      _status = result
          ? 'Sample bill printed successfully'
          : 'Failed to print sample bill';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result
              ? 'Sample bill printed successfully'
              : 'Failed to print sample bill',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Printer Setup'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bluetooth Status',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Bluetooth: ${_bluetoothEnabled ? "ON" : "OFF"}',
                    ),
                    Text(
                      'Permission: ${_permissionGranted ? "Granted" : "Not Granted"}',
                    ),
                    Text(
                      'Printer: ${_connected ? "Connected" : "Not Connected"}',
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _status,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            ElevatedButton.icon(
              onPressed: _loading ? null : _loadPrinters,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh Paired Printers'),
            ),

            const SizedBox(height: 12),

            Expanded(
              child: _printers.isEmpty
                  ? const Center(
                child: Text(
                  'No paired Bluetooth devices found.\n\n'
                      'First pair your thermal printer from Android Bluetooth settings.',
                  textAlign: TextAlign.center,
                ),
              )
                  : ListView.builder(
                itemCount: _printers.length,
                itemBuilder: (context, index) {
                  final printer = _printers[index];

                  final isSelected =
                      _selectedPrinter?.macAdress ==
                          printer.macAdress;

                  return Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.print,
                        size: 32,
                      ),
                      title: Text(
                        printer.name.isEmpty
                            ? 'Unknown Printer'
                            : printer.name,
                      ),
                      subtitle: Text(
                        printer.macAdress,
                      ),
                      trailing: isSelected
                          ? const Icon(
                        Icons.check_circle,
                        color: Colors.green,
                      )
                          : const Icon(
                        Icons.bluetooth,
                      ),
                      onTap: _loading
                          ? null
                          : () => _connectPrinter(printer),
                    ),
                  );
                },
              ),
            ),

            if (_connected) ...[

              ElevatedButton.icon(
                onPressed: _connected ? _printSampleBill : null,
                icon: const Icon(Icons.receipt_long),
                label: const Text('Print Sample Bill'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _loading ? null : _disconnect,
                child: const Text('Disconnect'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrinterService {
static const String _printerNameKey = 'saved_printer_name';
static const String _printerMacKey = 'saved_printer_mac';

/// Check whether Bluetooth is enabled on the phone.
Future<bool> isBluetoothEnabled() async {
return await PrintBluetoothThermal.bluetoothEnabled;
}

/// Check whether the required Bluetooth permissions are granted.
Future<bool> isBluetoothPermissionGranted() async {
return await PrintBluetoothThermal.isPermissionBluetoothGranted;
}

/// Get Bluetooth printers that are already paired with the phone.
Future<List<BluetoothInfo>> getPairedPrinters() async {
return await PrintBluetoothThermal.pairedBluetooths;
}

/// Connect to a paired printer using its MAC address.
Future<bool> connect(String macAddress) async {
return await PrintBluetoothThermal.connect(
macPrinterAddress: macAddress,
);
}

/// Check whether the printer is currently connected.
Future<bool> isConnected() async {
return await PrintBluetoothThermal.connectionStatus;
}

/// Send ESC/POS bytes to the connected printer.
Future<bool> printBytes(List<int> bytes) async {
return await PrintBluetoothThermal.writeBytes(bytes);
}

/// Disconnect from the current printer.
Future<void> disconnect() async {
await PrintBluetoothThermal.disconnect;
}

// ============================================================
// SAVED PRINTER
// ============================================================

/// Save the printer selected by the user.
Future<void> savePrinter(BluetoothInfo printer) async {
final prefs = await SharedPreferences.getInstance();

await prefs.setString(
_printerNameKey,
printer.name,
);

await prefs.setString(
_printerMacKey,
printer.macAdress,
);
}

/// Get the saved printer name.
Future<String?> getSavedPrinterName() async {
final prefs = await SharedPreferences.getInstance();

return prefs.getString(_printerNameKey);
}

/// Get the saved printer MAC address.
Future<String?> getSavedPrinterMac() async {
final prefs = await SharedPreferences.getInstance();

return prefs.getString(_printerMacKey);
}

/// Check whether a printer has been saved.
Future<bool> hasSavedPrinter() async {
final macAddress = await getSavedPrinterMac();

return macAddress != null && macAddress.isNotEmpty;
}

/// Forget the saved printer.
Future<void> clearSavedPrinter() async {
final prefs = await SharedPreferences.getInstance();

await prefs.remove(_printerNameKey);
await prefs.remove(_printerMacKey);
}
  /// Automatically reconnect to the previously saved printer.
  Future<bool> reconnectSavedPrinter() async {
    final macAddress = await getSavedPrinterMac();

    if (macAddress == null || macAddress.isEmpty) {
      return false;
    }

    try {
      return await connect(macAddress);
    } catch (e) {
      return false;
    }
  }
}

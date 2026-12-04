
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SignUpPage extends StatefulWidget {
  @override
  _SignUpPageState createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _storeNameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  // Sales Report access key
  final _salesReportKeyController = TextEditingController();
  final _confirmSalesReportKeyController = TextEditingController();

  Future<void> signUp() async {
    final storeName = _storeNameController.text.trim();
    final mobile = _mobileController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final salesReportKey = _salesReportKeyController.text.trim();
    final confirmSalesReportKey =
    _confirmSalesReportKeyController.text.trim();

    if (!RegExp(r'^[0-9]{10}$').hasMatch(mobile)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mobile number must be exactly 10 digits'),
        ),
      );
      return;
    }

    if (password.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password must be at least 5 characters'),
        ),
      );
      return;
    }

    // Validate Sales Report access key
    if (!RegExp(r'^[0-9]{4}$').hasMatch(salesReportKey)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sales Report key must be exactly 4 digits'),
        ),
      );
      return;
    }

    if (salesReportKey != confirmSalesReportKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sales Report keys do not match'),
        ),
      );
      return;
    }

    try {
      await Supabase.instance.client.from('profiles').insert({
        'email': email,
        'store_name': storeName,
        'mobile': mobile,
        'password': password,
        'sales_report_key': salesReportKey,
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Signup successful! Please login !'),
          duration: Duration(seconds: 5),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Signup failed: check internet connection'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _salesReportKeyController.dispose();
    _confirmSalesReportKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.teal,
        title: Text(
          'Sign Up',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            _buildTextField(
              _storeNameController,
              'Store Name',
              Icons.store,
            ),
            _buildTextField(
              _mobileController,
              'Mobile Number',
              Icons.phone,
              keyboard: TextInputType.phone,
            ),
            _buildTextField(
              _emailController,
              'Email',
              Icons.email,
              keyboard: TextInputType.emailAddress,
            ),
            _buildTextField(
              _passwordController,
              'Password',
              Icons.lock,
              obscure: true,
            ),

            const SizedBox(height: 12),

            // Sales Report access key
            _buildTextField(
              _salesReportKeyController,
              'Sales Report Access Key (4 digits)',
              Icons.lock_outline,
              keyboard: TextInputType.number,
              obscure: true,
              maxLength: 4,
              digitsOnly: true,
            ),

            // Confirm access key
            _buildTextField(
              _confirmSalesReportKeyController,
              'Confirm Sales Report Access Key',
              Icons.lock_outline,
              keyboard: TextInputType.number,
              obscure: true,
              maxLength: 4,
              digitsOnly: true,
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: signUp,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Sign Up',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(
      TextEditingController controller,
      String label,
      IconData icon, {
        bool obscure = false,
        TextInputType keyboard = TextInputType.text,
        int? maxLength,
        bool digitsOnly = false,
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        maxLength: maxLength,
        inputFormatters: digitsOnly
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: Colors.teal),
          labelText: label,
          labelStyle: GoogleFonts.poppins(),
          counterText: '',
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Import your signup page
import 'sign_up.dart';
// Import the HomePage
import 'home_page.dart';

class LoginPage extends StatefulWidget {
  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();

  Future<void> login() async {
    final mobile = _mobileController.text.trim();
    final password = _passwordController.text;

    try {
      // Fetch store_name and store_id together
      final response = await Supabase.instance.client
          .from('profiles')
          .select('store_name, store_id,TIME_ZONE,mobile,store_place,sales_report_key')
          .eq('mobile', mobile)
          .eq('password', password)
          .maybeSingle();

      if (response != null) {
        final storeName = response['store_name'] ?? 'My Store';
        final storeId = response['store_id'] ?? '';
        final storeTmZn = response['TIME_ZONE'] ?? '';
        final String storeMobile = response['mobile']?.toString() ?? 'Store Num';
        final storePlace = response['store_place'] ?? 'Store Place';
        final String salesReportKey =
            response['sales_report_key']?.toString() ?? '';

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Login successful!'),
            duration: Duration(seconds: 3),
          ),
        );

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomePage(
              storeName: storeName,
              storeId: storeId,
              storeMobile: storeMobile,
              storePlace: storePlace,
                storeTmZn: storeTmZn,// Pass storeId here
              salesReportKey: salesReportKey,

            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid mobile number or password')),
        );
      }

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Login failed: please check the internet connection')),
      );
    }

  }

  void navigateToSignUp() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => SignUpPage()),
    );
  }

  @override
  Widget build(BuildContext context) {

    final size = MediaQuery.of(context).size;

    final double logoSize;

    if (size.width > 1400) {
      logoSize = 260;//120;
    } else if (size.width > 900) {
      logoSize = 220;//100;
    } else if (size.width > 600) {
      logoSize = 180;//80;
    } else {
      logoSize = 140;//65;
    }
    return Scaffold(
      backgroundColor: Colors.white,// Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.teal,
        title: Text(
          'pre manager',
          style: GoogleFonts.audiowide(
              fontWeight: FontWeight.bold,
               color: Colors.white,
          ),

        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            _buildTextField(
              _mobileController,
              'Mobile Number',
              Icons.phone,
              keyboard: TextInputType.number,
            ),
            _buildTextField(
              _passwordController,
              'Password',
              Icons.lock,
              obscure: true,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: login,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Login',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: navigateToSignUp,
              child: Text(
                "Don't have an account? Sign Up",
                style: GoogleFonts.poppins(
                  color: Colors.teal,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 40),

            Center(
              child: Image.asset(
                "assets/images/product_logo.jpeg",
                width: logoSize,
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
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        /*decoration: InputDecoration(
          prefixIcon: Icon(icon, color: Colors.teal),
          labelText: label,
          labelStyle: GoogleFonts.poppins(),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),*/
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: Colors.teal),
          labelText: label,
          labelStyle: GoogleFonts.poppins(),
          filled: true,
          fillColor: Colors.grey.shade100,

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Colors.grey.shade300,
              width: 1,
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
    );
  }
}

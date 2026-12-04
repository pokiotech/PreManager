import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'admin_panel.dart';
import 'billing_page.dart';
import 'sales_report_page.dart';
import 'customers_page.dart';
import 'billhistory_page.dart';
import 'printer_test_page.dart';

class HomePage extends StatelessWidget {
final String storeName;
final String storeId;
final String storeMobile;
final String storePlace;
final String storeTmZn;
final String salesReportKey;

const HomePage({
super.key,
required this.storeName,
required this.storeId,
required this.storeMobile,
required this.storePlace,
required this.storeTmZn,
required this.salesReportKey,
});

static const Color primaryTeal = Color(0xFF00897B);
static const Color lightTeal = Color(0xFFE0F2F1);
static const Color background = Color(0xFFF7F9FA);

@override
Widget build(BuildContext context) {
final size = MediaQuery.of(context).size;

final bool isMobile = size.width < 600;
final bool isTablet = size.width >= 600 && size.width < 1000;

return Scaffold(
backgroundColor: background,
body: SafeArea(
child: LayoutBuilder(
builder: (context, constraints) {
final double horizontalPadding = isMobile
? 20
    : isTablet
? 32
    : 48;

return SingleChildScrollView(
child: Center(
child: ConstrainedBox(
constraints: const BoxConstraints(
maxWidth: 1200,
),
child: Padding(
padding: EdgeInsets.symmetric(
horizontal: horizontalPadding,
vertical: isMobile ? 20 : 32,
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
// ---------------------------------------------------
// HEADER
// ---------------------------------------------------
_buildHeader(
context,
isMobile: isMobile,
),

SizedBox(
height: isMobile ? 24 : 32,
),

// ---------------------------------------------------
// WELCOME SECTION
// ---------------------------------------------------
_buildWelcomeSection(
isMobile: isMobile,
),

SizedBox(
height: isMobile ? 20 : 28,
),

// ---------------------------------------------------
// MAIN BILLING BUTTON
// ---------------------------------------------------
_buildBillingCard(
context,
isMobile: isMobile,
),

SizedBox(
height: isMobile ? 28 : 36,
),

// ---------------------------------------------------
// QUICK ACCESS TITLE
// ---------------------------------------------------
Text(
'Quick Access',
style: GoogleFonts.poppins(
fontSize: isMobile ? 18 : 21,
fontWeight: FontWeight.w700,
color: const Color(0xFF263238),
),
),

const SizedBox(height: 14),

// ---------------------------------------------------
// DASHBOARD CARDS
// ---------------------------------------------------
_buildDashboardGrid(
context,
isMobile: isMobile,
isTablet: isTablet,
),

SizedBox(
height: isMobile ? 24 : 32,
),

// ---------------------------------------------------
// FOOTER
// ---------------------------------------------------
Center(
child: Text(
'Pre Manager',
style: GoogleFonts.poppins(
fontSize: 12,
fontWeight: FontWeight.w500,
color: Colors.grey.shade500,
),
),
),
],
),
),
),
),
);
},
),
),
);
}

void _showContactUsDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2F1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.support_agent_rounded,
                color: Color(0xFF00897B),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Need help getting started?',
                style: GoogleFonts.poppins(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF263238),
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Your account is ready. Contact us if you need help setting up your store or getting your backend tables configured.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey.shade600,
                height: 1.5,
              ),
            ),

            const SizedBox(height: 20),

            _buildContactOption(
              icon: Icons.phone_rounded,
              title: 'Phone',
              value: '+91 8848368449',
              color: const Color(0xFF2E7D32),
              onTap: () {
                // Add phone launch here
              },
            ),

            const SizedBox(height: 10),

            _buildContactOption(
              icon: Icons.chat_rounded,
              title: 'WhatsApp',
              value: '+91 8848368449',
              color: const Color(0xFF00897B),
              onTap: () {
                // Add WhatsApp launch here
              },
            ),

            const SizedBox(height: 10),

            _buildContactOption(
              icon: Icons.email_rounded,
              title: 'Email',
              value: 'pokiotech@gmail.com',
              color: const Color(0xFF1565C0),
              onTap: () {
                // Add email launch here
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: Text(
              'Close',
              style: GoogleFonts.poppins(
                color: const Color(0xFF00897B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    },
  );
}

Widget _buildContactOption({
  required IconData icon,
  required String title,
  required String value,
  required Color color,
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: color,
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF263238),
                  ),
                ),
              ],
            ),
          ),

          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: Colors.grey.shade400,
          ),
        ],
      ),
    ),
  );
}
// ============================================================
// HEADER
// ============================================================

Widget _buildHeader(
BuildContext context, {
required bool isMobile,
}) {
return Row(
children: [
// Product logo / app icon
Container(
width: isMobile ? 48 : 56,
height: isMobile ? 48 : 56,
decoration: BoxDecoration(
color: primaryTeal,
borderRadius: BorderRadius.circular(
isMobile ? 14 : 16,
),
boxShadow: [
BoxShadow(
color: primaryTeal.withOpacity(0.18),
blurRadius: 12,
offset: const Offset(0, 5),
),
],
),
child: Icon(
Icons.storefront_rounded,
color: Colors.white,
size: isMobile ? 26 : 30,
),
),

const SizedBox(width: 14),

Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'Pre Manager',
style: GoogleFonts.poppins(
fontSize: isMobile ? 13 : 14,
fontWeight: FontWeight.w500,
color: Colors.grey.shade600,
),
),
const SizedBox(height: 2),
Text(
storeName,
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: GoogleFonts.poppins(
fontSize: isMobile ? 19 : 23,
fontWeight: FontWeight.w700,
color: const Color(0xFF263238),
),
),
],
),
),

// Store icon
Container(
width: isMobile ? 42 : 46,
height: isMobile ? 42 : 46,
decoration: BoxDecoration(
color: Colors.white,
shape: BoxShape.circle,
border: Border.all(
color: Colors.grey.shade200,
),
),
child: const Icon(
Icons.person_outline_rounded,
color: Color(0xFF546E7A),
),
),
],
);
}

// ============================================================
// WELCOME SECTION
// ============================================================

Widget _buildWelcomeSection({
required bool isMobile,
}) {
return Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'Good day 👋',
style: GoogleFonts.poppins(
fontSize: isMobile ? 25 : 30,
fontWeight: FontWeight.w700,
color: const Color(0xFF263238),
),
),
const SizedBox(height: 5),
Text(
'Manage your store quickly and easily.',
style: GoogleFonts.poppins(
fontSize: isMobile ? 13 : 15,
fontWeight: FontWeight.w400,
color: Colors.grey.shade600,
),
),
],
);
}

// ============================================================
// BILLING CARD
// ============================================================

Widget _buildBillingCard(
BuildContext context, {
required bool isMobile,
}) {
return Material(
color: Colors.transparent,
child: InkWell(
borderRadius: BorderRadius.circular(24),
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (context) => BillingPage(
storeId: storeId,
storeName: storeName,
  storeMobile: storeMobile,
  storePlace: storePlace,
storeTmZn: storeTmZn,
),
),
);
},
child: Container(
width: double.infinity,
padding: EdgeInsets.symmetric(
horizontal: isMobile ? 22 : 32,
vertical: isMobile ? 22 : 28,
),
decoration: BoxDecoration(
gradient: const LinearGradient(
colors: [
Color(0xFF00897B),
Color(0xFF00A99D),
],
begin: Alignment.topLeft,
end: Alignment.bottomRight,
),
borderRadius: BorderRadius.circular(24),
boxShadow: [
BoxShadow(
color: primaryTeal.withOpacity(0.22),
blurRadius: 20,
offset: const Offset(0, 10),
),
],
),
child: Row(
children: [
Container(
width: isMobile ? 58 : 68,
height: isMobile ? 58 : 68,
decoration: BoxDecoration(
color: Colors.white.withOpacity(0.18),
borderRadius: BorderRadius.circular(18),
),
child: Icon(
Icons.receipt_long_rounded,
color: Colors.white,
size: isMobile ? 31 : 36,
),
),

const SizedBox(width: 16),

Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'Create New Bill',
style: GoogleFonts.poppins(
fontSize: isMobile ? 19 : 23,
fontWeight: FontWeight.w700,
color: Colors.white,
),
),
const SizedBox(height: 3),
Text(
'Start a new customer transaction',
style: GoogleFonts.poppins(
fontSize: isMobile ? 12 : 14,
color: Colors.white.withOpacity(0.85),
),
),
],
),
),

Container(
width: isMobile ? 42 : 48,
height: isMobile ? 42 : 48,
decoration: const BoxDecoration(
color: Colors.white,
shape: BoxShape.circle,
),
child: const Icon(
Icons.arrow_forward_rounded,
color: primaryTeal,
),
),
],
),
),
),
);
}

// ============================================================
// DASHBOARD GRID
// ============================================================

Widget _buildDashboardGrid(
BuildContext context, {
required bool isMobile,
required bool isTablet,
}) {
int crossAxisCount;

if (isMobile) {
crossAxisCount = 2;
} else if (isTablet) {
crossAxisCount = 2;
} else {
crossAxisCount = 3;//4;
}

final double aspectRatio = isMobile
? 1.65
: isTablet
    ? 2.5
    : 2.8;

return GridView.count(
crossAxisCount: crossAxisCount,
shrinkWrap: true,
physics: const NeverScrollableScrollPhysics(),
crossAxisSpacing: isMobile ? 12 : 18,
mainAxisSpacing: isMobile ? 12 : 18,
childAspectRatio: aspectRatio,
children: [
_buildMenuCard(
context: context,
icon: Icons.analytics_outlined,
title: 'Sales',
subtitle: 'Reports & insights',
iconColor: const Color(0xFF2E7D32),
backgroundColor: const Color(0xFFE8F5E9),
isMobile: isMobile,
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (context) => SalesReportPage(
storeId: storeId,
storeName: storeName,
storePlace:storePlace,
storeTmZn: storeTmZn,
salesReportKey: salesReportKey,
),
),
);
},
),

_buildMenuCard(
context: context,
icon: Icons.people_alt_outlined,
title: 'Customers',
subtitle: 'Customer accounts',
iconColor: const Color(0xFF7B1FA2),
backgroundColor: const Color(0xFFF3E5F5),
isMobile: isMobile,
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (context) => CustomersPage(
storeId: storeId,
storeTmZn: storeTmZn,
  storeName: storeName,
),
),
);
},
),

_buildMenuCard(
context: context,
icon: Icons.receipt_long_outlined,
title: 'Bills',
subtitle: 'View previous bills',
iconColor: const Color(0xFF1565C0),
backgroundColor: const Color(0xFFE3F2FD),
isMobile: isMobile,
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (context) => BillhistoryPage(
storeId: storeId,
storeTmZn: storeTmZn,
  storeName: storeName,
  storePlace:storePlace,
  storeMobile:storeMobile,
),
),
);
},
),

_buildMenuCard(
context: context,
icon: Icons.admin_panel_settings_outlined,
title: 'Admin',
subtitle: 'Manage your store',
iconColor: const Color(0xFFE65100),
backgroundColor: const Color(0xFFFBE9E7),
isMobile: isMobile,
onTap: () {
Navigator.push(
context,
MaterialPageRoute(
builder: (context) => AdminPanel(
storeId: storeId,
storeTmZn: storeTmZn,
),
),
);
},
),

  _buildMenuCard(
    context: context,
    icon: Icons.support_agent_outlined,
    title: 'Contact Us',
    subtitle: 'Get help & support',
    iconColor: const Color(0xFF00897B),
    backgroundColor: const Color(0xFFE0F2F1),
    isMobile: isMobile,
    onTap: () {
      _showContactUsDialog(context);
    },
  ),
  _buildMenuCard(
    context: context,
    icon: Icons.print_outlined,
    title: 'Printer Test',
    subtitle: 'Test Bluetooth printer',
    iconColor: const Color(0xFF6A1B9A),
    backgroundColor: const Color(0xFFF3E5F5),
    isMobile: isMobile,
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const PrinterTestPage(),
        ),
      );
    },
  ),
],
);
}

// ============================================================
// MENU CARD
// ============================================================

  Widget _buildMenuCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required Color backgroundColor,
    required bool isMobile,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        splashColor: iconColor.withOpacity(0.08),
        highlightColor: iconColor.withOpacity(0.04),
        child: Container(
          padding: EdgeInsets.all(
            isMobile ? 16 : 20,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.grey.shade200,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.035),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),

          // 👇 THIS is what we changed
          child: Row(
            children: [
              Container(
                width: isMobile ? 44 : 50,
                height: isMobile ? 44 : 50,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: isMobile ? 24 : 27,
                ),
              ),

              SizedBox(width: isMobile ? 12 : 16),

              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: isMobile ? 14 : 16,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF263238),
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: isMobile ? 9.5 : 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                Icons.arrow_forward_ios_rounded,
                size: isMobile ? 14 : 16,
                color: Colors.grey.shade400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

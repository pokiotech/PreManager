import 'package:flutter/material.dart';

class AnalyticsPage extends StatelessWidget {
  final String storeId;
  final String storeName;

  const AnalyticsPage({
    super.key,
    required this.storeId,
    required this.storeName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PreManager'),
        centerTitle: true,
      ),
      body: const Center(
        child: Text(
          'PreManager',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
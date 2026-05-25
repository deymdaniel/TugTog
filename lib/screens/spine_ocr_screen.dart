import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'premium_paywall_screen.dart';

class SpineOcrScreen extends StatefulWidget {
  const SpineOcrScreen({super.key});

  @override
  State<SpineOcrScreen> createState() => _SpineOcrScreenState();
}

class _SpineOcrScreenState extends State<SpineOcrScreen> {
  bool _isLoading = false;
  String? _errorMessage;
  List<OcrSpineItem> _detectedItems = [];

  // Simulate CD Spines visual mock stack in the camera view
  final List<String> _simulatedSpinesText = [
    'Pink Floyd - Dark Side of the Moon',
    'Radiohead - OK Computer',
    'Nirvana - Nevermind',
    'Daft Punk - Discovery',
    'The Beatles - Abbey Road',
  ];

  Future<void> _captureAndAnalyze() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _detectedItems = [];
    });

    try {
      final client = SupabaseService.instance.client;

      // Ensure logged in for RLS
      if (client.auth.currentUser == null) {
        try {
          await client.auth.signUp(
            email: 'dev_test@tugtog.com',
            password: 'password123',
            data: {'username': 'dev_seller'},
          );
        } catch (_) {
          await client.auth.signInWithPassword(
            email: 'dev_test@tugtog.com',
            password: 'password123',
          );
        }
      }

      // Convert a tiny dummy 1x1 PNG to base64 to pass function payload requirements
      const dummyPngBase64 =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

      // Call Deno Edge Function with mock headers
      final response = await client.functions.invoke(
        'spine-ocr',
        body: {'imageBase64': dummyPngBase64},
        headers: {
          'x-mock-vision': 'true', // Triggers mock OCR response inside function Deno code
        },
      );

      // Handle successful detection
      if (response.status == 200) {
        final Map<String, dynamic> body = json.decode(utf8.decode(response.data as List<int>));
        final List<dynamic> spines = body['spines'] ?? [];

        setState(() {
          _isLoading = false;
          _detectedItems = spines.map((title) {
            return OcrSpineItem(
              title: title.toString(),
              isSelected: true,
              priceController: TextEditingController(text: '350.00'), // Default 350 PHP
            );
          }).toList();
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      // Handle limit exceeded (402 Payment Required)
      if (e.toString().contains('402') || e.toString().contains('limit_exceeded')) {
        _showPaywall();
      } else {
        setState(() {
          _errorMessage = 'OCR Analysis Error: ${e.toString()}';
        });
      }
    }
  }

  void _showPaywall() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PremiumPaywallScreen()),
    );

    if (result == true) {
      // User upgraded, retry scan
      _captureAndAnalyze();
    }
  }

  Future<void> _bulkPublish() async {
    final selectedItems = _detectedItems.where((item) => item.isSelected).toList();
    if (selectedItems.isEmpty) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final client = SupabaseService.instance.client;
      final sellerId = client.auth.currentUser!.id;

      // Loop and insert each listing into the listings table
      for (final item in selectedItems) {
        final parts = item.title.split(' - ');
        final artist = parts.isNotEmpty ? parts[0].trim() : 'Unknown Artist';
        final title = parts.length > 1 ? parts[1].trim() : item.title.trim();
        final priceCents = (double.parse(item.priceController.text) * 100).toInt();

        await client.from('listings').insert({
          'seller_id': sellerId,
          'title': title,
          'artist': artist,
          'media_type': 'CD',
          'condition_grade': 'VG+', // Default Goldmine
          'grading_method': 'Visual Grade Only',
          'price_cents': priceCents,
          'quantity': 1,
          'is_sold': false,
        });
      }

      setState(() {
        _isLoading = false;
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Successfully listed ${selectedItems.length} albums!'),
          backgroundColor: Colors.green.shade600,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Bulk list failed: ${e.toString()}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI SPINE OCR SCAN'),
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Display Camera Simulator OR Results List
                Expanded(
                  child: _detectedItems.isEmpty
                      ? _buildCameraSimulator(theme)
                      : _buildResultsList(theme),
                ),
                const SizedBox(height: 16),

                // Button Actions
                if (_detectedItems.isEmpty)
                  ElevatedButton(
                    onPressed: _isLoading ? null : _captureAndAnalyze,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('CAPTURE & ANALYZE SPINES'),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() => _detectedItems = []),
                          child: const Text('RESCAN'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _bulkPublish,
                          child: _isLoading
                              ? const CircularProgressIndicator(color: Colors.white)
                              : const Text('BULK LIST SELECTED'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Error Overlay Banner
          if (_errorMessage != null)
            Positioned(
              left: 16,
              right: 16,
              top: 16,
              child: Card(
                color: AppColors.primary,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.white),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => setState(() => _errorMessage = null),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCameraSimulator(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(AppTheme.borderRadius),
        border: Border.all(color: AppColors.border, width: 3),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Simulated Spine stack visual drawing
          Center(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _simulatedSpinesText.map((text) {
                  return Container(
                    width: 280,
                    height: 24,
                    margin: const EdgeInsets.only(bottom: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.primaries[text.hashCode % Colors.primaries.length].shade800,
                      border: Border.all(color: Colors.black, width: 1),
                    ),
                    child: Text(
                      text.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // Shutter Overlay Guides
          Positioned(
            left: 20,
            right: 20,
            top: 60,
            bottom: 60,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.accent, width: 2),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),

          const Positioned(
            bottom: 12,
            right: 12,
            child: ContainerLabel(text: 'SIMULATOR ACTIVE'),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsList(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'SPINES DETECTED (${_detectedItems.length})',
          style: theme.textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            itemCount: _detectedItems.length,
            itemBuilder: (context, index) {
              final item = _detectedItems[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  child: Row(
                    children: [
                      // Checkbox selection
                      Checkbox(
                        value: item.isSelected,
                        activeColor: AppColors.primary,
                        onChanged: (val) {
                          setState(() {
                            item.isSelected = val ?? false;
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                      // CD title details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const Text(
                              'Condition: VG+ (Goldmine)',
                              style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Editable Price field for bulk list
                      SizedBox(
                        width: 80,
                        child: TextField(
                          controller: item.priceController,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          decoration: const InputDecoration(
                            prefixText: '₱',
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class OcrSpineItem {
  final String title;
  bool isSelected;
  final TextEditingController priceController;

  OcrSpineItem({
    required this.title,
    required this.isSelected,
    required this.priceController,
  });
}

class ContainerLabel extends StatelessWidget {
  final String text;
  const ContainerLabel({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.white, width: 1),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

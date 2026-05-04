import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'ble_screen.dart';
import 'crash_alert_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // All profile fields
  String _riderName      = 'Rider';
  String _bloodGroup     = '--';
  String _allergies      = 'None';
  String _conditions     = 'None';
  String _emergencyName  = '';
  String _emergencyNumber= '';
  bool _profileLoaded    = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final doc = await FirebaseFirestore.instance
          .collection('patients')
          .doc(uid)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _riderName       = data['name']            ?? 'Rider';
          _bloodGroup      = data['bloodGroup']      ?? '--';
          _allergies       = data['allergies']       ?? 'None';
          _conditions      = data['conditions']      ?? 'None';
          _emergencyName   = data['emergencyName']   ?? '';
          _emergencyNumber = data['emergencyNumber'] ?? '';
          _profileLoaded   = true;
        });
      }
    } catch (e) {
      setState(() => _profileLoaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text(
          'Smart Helmet',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (context.mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LoginScreen(),
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey[900],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.red.withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.sports_motorsports,
                    size: 48,
                    color: Colors.red,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hello, $_riderName',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Blood Group: $_bloodGroup',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.white54,
                          ),
                        ),
                        if (_emergencyName.isNotEmpty)
                          Text(
                            'Emergency: $_emergencyName',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white38,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Profile incomplete warning
            if (_profileLoaded && _emergencyNumber.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.orange.withOpacity(0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber,
                      color: Colors.orange, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Emergency contact not set! '
                        'Please complete your health profile.',
                        style: TextStyle(
                          color: Colors.orange,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ProfileScreen(),
                        ),
                      ),
                      child: const Text('Fix',
                        style: TextStyle(color: Colors.orange)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),

            // Status card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.green.withOpacity(0.3),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield, color: Colors.green, size: 32),
                  SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Helmet Status',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        'Protected',
                        style: TextStyle(
                          color: Colors.green,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'Settings',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white54,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            // Health profile button
            _buildMenuButton(
              icon: Icons.medical_information,
              label: 'Health Profile',
              subtitle: 'Blood group, allergies, conditions',
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ProfileScreen(),
                  ),
                );
                // Reload profile when returning from profile screen
                _loadProfile();
              },
            ),
            const SizedBox(height: 12),

            // BLE connect button — now passes ALL profile fields
            _buildMenuButton(
              icon: Icons.bluetooth,
              label: 'Connect Helmet',
              subtitle: 'Pair with your ESP32 via Bluetooth',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BleScreen(
                    riderName: _riderName,
                    bloodGroup: _bloodGroup,
                    allergies: _allergies,
                    conditions: _conditions,
                    emergencyNumber: _emergencyNumber,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Test crash button — also uses real profile data
            _buildMenuButton(
              icon: Icons.warning_amber,
              label: 'TEST Crash Alert',
              subtitle: 'Simulate a CRITICAL crash event',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CrashAlertScreen(
                    tier: 'CRITICAL',
                    hic: 1823.0,
                    riderName: _riderName,
                    bloodGroup: _bloodGroup,
                    allergies: _allergies,
                    conditions: _conditions,
                    emergencyNumber: _emergencyNumber.isNotEmpty
                        ? _emergencyNumber
                        : '+919999999999',
                    onCancel: () {},
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuButton({
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.red, size: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white38),
          ],
        ),
      ),
    );
  }
}
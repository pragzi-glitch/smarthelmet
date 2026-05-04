import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

class CrashAlertScreen extends StatefulWidget {
  final String tier;
  final double hic;
  final String riderName;
  final String bloodGroup;
  final String allergies;
  final String conditions;
  final String emergencyNumber;
  final VoidCallback onCancel;

  const CrashAlertScreen({
    super.key,
    required this.tier,
    required this.hic,
    required this.riderName,
    required this.bloodGroup,
    required this.allergies,
    required this.conditions,
    required this.emergencyNumber,
    required this.onCancel,
  });

  @override
  State<CrashAlertScreen> createState() => _CrashAlertScreenState();
}

class _CrashAlertScreenState extends State<CrashAlertScreen> {
  late int _remaining;
  Timer? _timer;
  bool _dispatched = false;
  bool _cancelled = false;
  double? _latitude;
  double? _longitude;
  String _gpsStatus = 'Getting location...';

  @override
  void initState() {
    super.initState();
    _remaining = widget.tier == 'CRITICAL' ? 10 : 30;
    _getLocation();
    _startCountdown();
  }

  void _startCountdown() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remaining <= 1) {
        t.cancel();
        _dispatch();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  Future<void> _getLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _gpsStatus = 'Location unavailable');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _latitude  = position.latitude;
        _longitude = position.longitude;
        _gpsStatus = '${position.latitude.toStringAsFixed(5)}, '
                     '${position.longitude.toStringAsFixed(5)}';
      });
    } catch (e) {
      setState(() => _gpsStatus = 'Location unavailable');
    }
  }

  // Opens Google Maps showing hospitals near crash location
  Future<void> _openNearbyHospitals() async {
    if (_latitude == null || _longitude == null) {
      // If no GPS, just search for hospitals generally
      final Uri uri = Uri.parse(
        'https://www.google.com/maps/search/hospitals+near+me'
      );
      if (await canLaunchUrl(uri)) await launchUrl(uri);
      return;
    }

    // Opens Google Maps with hospitals near exact crash coordinates
    final Uri uri = Uri.parse(
      'https://www.google.com/maps/search/hospital/'
      '@$_latitude,$_longitude,15z'
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // Send SMS to emergency contact
  Future<void> _sendSMS() async {
    final String gpsLink = _latitude != null
        ? 'https://maps.google.com/?q=$_latitude,$_longitude'
        : 'Location unavailable';

    final String message =
        'CRASH ALERT: ${widget.riderName} has been in an accident!\n'
        'Severity: ${widget.tier} (HIC: ${widget.hic.toStringAsFixed(0)})\n'
        'Blood Group: ${widget.bloodGroup}\n'
        'Allergies: ${widget.allergies.isEmpty ? "None" : widget.allergies}\n'
        'Conditions: ${widget.conditions.isEmpty ? "None" : widget.conditions}\n'
        'Location: $gpsLink\n'
        'Please respond immediately!';

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: widget.emergencyNumber,
      queryParameters: {'body': message},
    );

    try {
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
      }
    } catch (e) {
      debugPrint('SMS failed: $e');
    }
  }

  // Call emergency contact directly
  Future<void> _callEmergency() async {
    final Uri callUri = Uri(
      scheme: 'tel',
      path: widget.emergencyNumber,
    );
    try {
      if (await canLaunchUrl(callUri)) {
        await launchUrl(callUri);
      }
    } catch (e) {
      debugPrint('Call failed: $e');
    }
  }

  void _cancel() {
    if (_dispatched) return;
    _timer?.cancel();
    setState(() => _cancelled = true);
    widget.onCancel();
    Navigator.pop(context);
  }

  Future<void> _dispatch() async {
    if (_dispatched || _cancelled) return;
    _dispatched = true;
    await _sendSMS();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCritical = widget.tier == 'CRITICAL';

    // Dispatched screen
    if (_dispatched) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle,
                  color: Colors.green, size: 80),
                const SizedBox(height: 24),
                const Text('Alert Sent!',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  )),
                const SizedBox(height: 12),
                const Text(
                  'Emergency contact notified via SMS.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16, color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Text(
                  'Location: $_gpsStatus',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12, color: Colors.white38),
                ),
                const SizedBox(height: 40),

                // Call emergency contact button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.call),
                    label: const Text('Call Emergency Contact',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      )),
                    onPressed: _callEmergency,
                  ),
                ),
                const SizedBox(height: 12),

                // Find nearest hospitals button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[700],
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.local_hospital),
                    label: const Text('Find Nearest Hospitals',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      )),
                    onPressed: _openNearbyHospitals,
                  ),
                ),
                const SizedBox(height: 12),

                // Done button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('I Am Safe Now',
                      style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Countdown screen
    return WillPopScope(
      onWillPop: () async => false,
      child: Scaffold(
        backgroundColor:
          isCritical ? Colors.red[900] : Colors.orange[800],
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isCritical
                    ? Icons.emergency
                    : Icons.warning_amber_rounded,
                  size: 64,
                  color: Colors.white,
                ),
                const SizedBox(height: 16),

                const Text('CRASH DETECTED',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 2,
                  )),
                const SizedBox(height: 12),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${widget.tier}  •  '
                    'HIC: ${widget.hic.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 16, color: Colors.white70)),
                ),
                const SizedBox(height: 8),

                Text(_gpsStatus,
                  style: const TextStyle(
                    fontSize: 11, color: Colors.white54)),
                const SizedBox(height: 48),

                // Big countdown
                Text('$_remaining',
                  style: const TextStyle(
                    fontSize: 96,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  )),
                const Text('seconds until dispatch',
                  style: TextStyle(
                    fontSize: 16, color: Colors.white70)),
                const SizedBox(height: 48),

                // Cancel button
                SizedBox(
                  width: double.infinity,
                  height: 80,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: isCritical
                          ? Colors.red[900]
                          : Colors.orange[800],
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                      elevation: 8,
                    ),
                    onPressed: _cancel,
                    child: const Text('I AM SAFE — CANCEL',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      )),
                  ),
                ),
                const SizedBox(height: 16),

                Text(
                  'Rider: ${widget.riderName}  •  '
                  'Blood: ${widget.bloodGroup}',
                  style: const TextStyle(
                    fontSize: 12, color: Colors.white54)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
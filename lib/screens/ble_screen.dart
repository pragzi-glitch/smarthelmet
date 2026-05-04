import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';
import 'crash_alert_screen.dart';

const String SERVICE_UUID     = "12345678-1234-1234-1234-123456789abc";
const String CHAR_IMU_UUID    = "12345678-1234-1234-1234-123456789ab1";
const String CHAR_CRASH_UUID  = "12345678-1234-1234-1234-123456789ab2";
const String CHAR_CANCEL_UUID = "12345678-1234-1234-1234-123456789ab3";

class BleScreen extends StatefulWidget {
  final String riderName;
  final String bloodGroup;
  final String allergies;
  final String conditions;
  final String emergencyNumber;

  const BleScreen({
    super.key,
    required this.riderName,
    required this.bloodGroup,
    required this.allergies,
    required this.conditions,
    required this.emergencyNumber,
  });

  @override
  State<BleScreen> createState() => _BleScreenState();
}

class _BleScreenState extends State<BleScreen> {
  final _ble = FlutterReactiveBle();

  String _status = 'Disconnected';
  String _deviceId = '';
  bool _isScanning = false;
  bool _isConnected = false;

  double _accelX = 0, _accelY = 0, _accelZ = 0;
  double _gyroX = 0, _gyroY = 0, _gyroZ = 0;
  double _resultant = 0;

  StreamSubscription? _scanSubscription;
  StreamSubscription? _connectionSubscription;
  StreamSubscription? _crashSubscription;
  StreamSubscription? _imuSubscription;

  QualifiedCharacteristic? _cancelChar;

  @override
  void dispose() {
    _scanSubscription?.cancel();
    _connectionSubscription?.cancel();
    _crashSubscription?.cancel();
    _imuSubscription?.cancel();
    super.dispose();
  }

  Future<bool> _requestPermissions() async {
    final statuses = await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    return statuses.values.every((s) => s == PermissionStatus.granted);
  }

  Future<void> _startScan() async {
    final granted = await _requestPermissions();
    if (!granted) {
      setState(() => _status = 'Permissions denied.');
      return;
    }

    setState(() {
      _isScanning = true;
      _status = 'Scanning for SmartHelmet...';
    });

    _scanSubscription = _ble.scanForDevices(
      withServices: [],
      scanMode: ScanMode.lowLatency,
    ).listen((device) {
      if (device.name == 'SmartHelmet') {
        _scanSubscription?.cancel();
        setState(() {
          _status = 'Found SmartHelmet! Connecting...';
          _deviceId = device.id;
          _isScanning = false;
        });
        _connectToDevice(device.id);
      }
    }, onError: (e) {
      setState(() {
        _status = 'Scan error: $e';
        _isScanning = false;
      });
    });

    Future.delayed(const Duration(seconds: 15), () {
      if (_isScanning) {
        _scanSubscription?.cancel();
        setState(() {
          _isScanning = false;
          _status = 'Helmet not found. Make sure it is powered on.';
        });
      }
    });
  }

  void _connectToDevice(String deviceId) {
    _connectionSubscription = _ble.connectToDevice(
      id: deviceId,
      connectionTimeout: const Duration(seconds: 10),
    ).listen((update) {
      switch (update.connectionState) {
        case DeviceConnectionState.connected:
          setState(() {
            _isConnected = true;
            _status = 'Connected to SmartHelmet';
          });
          _subscribeToCharacteristics(deviceId);
          break;
        case DeviceConnectionState.disconnected:
          setState(() {
            _isConnected = false;
            _status = 'Disconnected. Tap Connect to retry.';
          });
          break;
        default:
          setState(() => _status = 'Connecting...');
      }
    }, onError: (e) {
      setState(() {
        _isConnected = false;
        _status = 'Connection failed: $e';
      });
    });
  }

  void _subscribeToCharacteristics(String deviceId) {
    _cancelChar = QualifiedCharacteristic(
      serviceId: Uuid.parse(SERVICE_UUID),
      characteristicId: Uuid.parse(CHAR_CANCEL_UUID),
      deviceId: deviceId,
    );

    final crashChar = QualifiedCharacteristic(
      serviceId: Uuid.parse(SERVICE_UUID),
      characteristicId: Uuid.parse(CHAR_CRASH_UUID),
      deviceId: deviceId,
    );

    _crashSubscription = _ble
        .subscribeToCharacteristic(crashChar)
        .listen((bytes) {
      _handleCrashEvent(utf8.decode(bytes));
    });

    final imuChar = QualifiedCharacteristic(
      serviceId: Uuid.parse(SERVICE_UUID),
      characteristicId: Uuid.parse(CHAR_IMU_UUID),
      deviceId: deviceId,
    );

    _imuSubscription = _ble
        .subscribeToCharacteristic(imuChar)
        .listen((bytes) {
      _parseImuData(utf8.decode(bytes));
    });
  }

  void _parseImuData(String raw) {
    try {
      final parts = raw.split(',');
      if (parts.length >= 8 && parts[0] == 'IMU') {
        setState(() {
          _accelX    = double.parse(parts[1]);
          _accelY    = double.parse(parts[2]);
          _accelZ    = double.parse(parts[3]);
          _gyroX     = double.parse(parts[4]);
          _gyroY     = double.parse(parts[5]);
          _gyroZ     = double.parse(parts[6]);
          _resultant = double.parse(parts[7]);
        });
      }
    } catch (_) {}
  }

  void _handleCrashEvent(String message) {
    if (message == 'BUTTON_CANCEL') return;

    final parts = message.split(',');
    if (parts.length >= 3 && parts[0] == 'CRASH') {
      final tier = parts[1];
      final hic  = double.tryParse(parts[2]) ?? 0.0;
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CrashAlertScreen(
              tier: tier,
              hic: hic,
              riderName: widget.riderName,
              bloodGroup: widget.bloodGroup,
              allergies: widget.allergies,
              conditions: widget.conditions,
              emergencyNumber: widget.emergencyNumber,
              onCancel: _sendCancelToBle,
            ),
          ),
        );
      }
    }
  }

  Future<void> _sendCancelToBle() async {
    if (_cancelChar == null) return;
    try {
      await _ble.writeCharacteristicWithResponse(
        _cancelChar!,
        value: utf8.encode('CANCEL'),
      );
    } catch (e) {
      debugPrint('Cancel write failed: $e');
    }
  }

  void _stopScan() {
    _scanSubscription?.cancel();
    setState(() {
      _isScanning = false;
      _status = 'Scan stopped.';
    });
  }

  Widget _buildImuTile(String label, double value, String unit) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 11)),
          const SizedBox(height: 4),
          Text(value.toStringAsFixed(2),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold)),
          Text(unit,
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text('Connect Helmet',
          style: TextStyle(
            color: Colors.white, fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _isConnected
                    ? Colors.green.withOpacity(0.1)
                    : Colors.grey[900],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _isConnected
                      ? Colors.green.withOpacity(0.4)
                      : Colors.white12),
              ),
              child: Column(
                children: [
                  Icon(
                    _isConnected
                        ? Icons.bluetooth_connected
                        : Icons.bluetooth_disabled,
                    size: 48,
                    color: _isConnected ? Colors.green : Colors.white38,
                  ),
                  const SizedBox(height: 12),
                  Text(_status,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _isConnected ? Colors.green : Colors.white70,
                    )),
                ],
              ),
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isScanning ? Colors.grey : Colors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                ),
                icon: Icon(_isScanning
                    ? Icons.stop
                    : _isConnected
                        ? Icons.bluetooth_connected
                        : Icons.bluetooth_searching),
                label: Text(
                  _isScanning
                      ? 'Stop Scanning'
                      : _isConnected
                          ? 'Connected'
                          : 'Scan for Helmet',
                  style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold)),
                onPressed: _isConnected
                    ? null
                    : _isScanning
                        ? _stopScan
                        : _startScan,
              ),
            ),
            const SizedBox(height: 32),

            if (_isConnected) ...[
              const Text('Live IMU Data',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.red)),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[900],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    const Text('Resultant Acceleration',
                      style: TextStyle(color: Colors.white54, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text('${_resultant.toStringAsFixed(3)} g',
                      style: TextStyle(
                        color: _resultant > 3 ? Colors.red : Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      )),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _buildImuTile('Accel X', _accelX, 'g')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildImuTile('Accel Y', _accelY, 'g')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildImuTile('Accel Z', _accelZ, 'g')),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _buildImuTile('Gyro X', _gyroX, 'deg/s')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildImuTile('Gyro Y', _gyroY, 'deg/s')),
                  const SizedBox(width: 8),
                  Expanded(child: _buildImuTile('Gyro Z', _gyroZ, 'deg/s')),
                ],
              ),
            ],

            if (!_isConnected && !_isScanning) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[900],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('How to connect:',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14)),
                    SizedBox(height: 8),
                    Text('1. Power on your Smart Helmet',
                      style: TextStyle(color: Colors.white54, fontSize: 13)),
                    Text('2. Make sure Bluetooth is ON on your phone',
                      style: TextStyle(color: Colors.white54, fontSize: 13)),
                    Text('3. Tap Scan for Helmet above',
                      style: TextStyle(color: Colors.white54, fontSize: 13)),
                    Text('4. Wait for automatic connection',
                      style: TextStyle(color: Colors.white54, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
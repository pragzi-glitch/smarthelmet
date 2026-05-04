import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'home_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Text controllers for each field
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _conditionsController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyNumberController = TextEditingController();

  // Blood group dropdown
  String _selectedBloodGroup = 'A+';
  final List<String> _bloodGroups = [
    'A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-'
  ];

  bool _isLoading = false;
  bool _isFetching = true;  // loading existing data
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadExistingProfile();  // load saved data when screen opens
  }

  // Load existing profile from Firestore if it exists
  Future<void> _loadExistingProfile() async {
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final doc = await FirebaseFirestore.instance
          .collection('patients')
          .doc(uid)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _nameController.text = data['name'] ?? '';
          _ageController.text = data['age'] ?? '';
          _selectedBloodGroup = data['bloodGroup'] ?? 'A+';
          _allergiesController.text = data['allergies'] ?? '';
          _conditionsController.text = data['conditions'] ?? '';
          _emergencyNameController.text = data['emergencyName'] ?? '';
          _emergencyNumberController.text = data['emergencyNumber'] ?? '';
        });
      }
    } catch (e) {
      // No existing profile — that's fine, fields stay empty
    } finally {
      setState(() => _isFetching = false);
    }
  }

  // Save profile to Firestore
  Future<void> _saveProfile() async {
    // Basic validation
    if (_nameController.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Please enter your full name.');
      return;
    }
    if (_emergencyNumberController.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Please enter an emergency contact number.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final email = FirebaseAuth.instance.currentUser!.email;

      // Save to Firestore under patients/{userId}
      await FirebaseFirestore.instance
          .collection('patients')
          .doc(uid)
          .set({
        'name': _nameController.text.trim(),
        'age': _ageController.text.trim(),
        'bloodGroup': _selectedBloodGroup,
        'allergies': _allergiesController.text.trim(),
        'conditions': _conditionsController.text.trim(),
        'emergencyName': _emergencyNameController.text.trim(),
        'emergencyNumber': _emergencyNumberController.text.trim(),
        'email': email,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Go to home screen after saving
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } catch (e) {
      setState(() => _errorMessage = 'Failed to save profile. Try again.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _allergiesController.dispose();
    _conditionsController.dispose();
    _emergencyNameController.dispose();
    _emergencyNumberController.dispose();
    super.dispose();
  }

  // Helper to build consistent text fields
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54),
        prefixIcon: Icon(icon, color: Colors.red),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white24),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isFetching) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Colors.red),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.red,
        title: const Text('Health Profile',
          style: TextStyle(
            color: Colors.white, fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            const Text('Personal Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              )),
            const SizedBox(height: 16),

            // Full name
            _buildTextField(
              controller: _nameController,
              label: 'Full Name',
              icon: Icons.person,
            ),
            const SizedBox(height: 16),

            // Age
            _buildTextField(
              controller: _ageController,
              label: 'Age',
              icon: Icons.cake,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),

            // Blood group dropdown
            DropdownButtonFormField<String>(
              value: _selectedBloodGroup,
              dropdownColor: Colors.grey[900],
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Blood Group',
                labelStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.bloodtype, color: Colors.red),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white24),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.red),
                ),
              ),
              items: _bloodGroups.map((bg) => DropdownMenuItem(
                value: bg,
                child: Text(bg,
                  style: const TextStyle(color: Colors.white)),
              )).toList(),
              onChanged: (val) => setState(() => _selectedBloodGroup = val!),
            ),
            const SizedBox(height: 24),

            // Medical info header
            const Text('Medical Information',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              )),
            const SizedBox(height: 16),

            // Allergies
            _buildTextField(
              controller: _allergiesController,
              label: 'Allergies (e.g. Penicillin, Peanuts)',
              icon: Icons.warning_amber,
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // Medical conditions
            _buildTextField(
              controller: _conditionsController,
              label: 'Medical Conditions (e.g. Diabetes, Asthma)',
              icon: Icons.medical_information,
              maxLines: 2,
            ),
            const SizedBox(height: 24),

            // Emergency contact header
            const Text('Emergency Contact',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              )),
            const SizedBox(height: 16),

            // Emergency contact name
            _buildTextField(
              controller: _emergencyNameController,
              label: 'Contact Name',
              icon: Icons.contact_phone,
            ),
            const SizedBox(height: 16),

            // Emergency contact number
            _buildTextField(
              controller: _emergencyNumberController,
              label: 'Contact Number (with country code, e.g. +919876543210)',
              icon: Icons.phone,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 24),

            // Error message
            if (_errorMessage.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: Text(_errorMessage,
                  style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 16),

            // Save button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isLoading ? null : _saveProfile,
                child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Save Profile',
                      style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
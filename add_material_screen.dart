import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddMaterialScreen extends StatefulWidget {
  final String projectId;
  const AddMaterialScreen({super.key, required this.projectId});

  @override
  State<AddMaterialScreen> createState() => _AddMaterialScreenState();
}

class _AddMaterialScreenState extends State<AddMaterialScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _unitController = TextEditingController();
  final TextEditingController _initialStockController = TextEditingController();
  final TextEditingController _minStockLevelController = TextEditingController();
  final TextEditingController _supplierNameController = TextEditingController();
  final TextEditingController _supplierContactController = TextEditingController();
  bool _isLoading = false; // Your loading state

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _initialStockController.dispose();
    _minStockLevelController.dispose();
    _supplierNameController.dispose();
    _supplierContactController.dispose();
    super.dispose();
  }

  // Renamed from _addMaterial to _submitForm for consistency, but functionality is largely the same
  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      User? currentUser = _auth.currentUser; // Using _auth instance
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to add a material.');
          // Do not pop here, let the user see the snackbar and decide.
          // Navigator.of(context).pop();
        }
        return;
      }

      setState(() {
        _isLoading = true;
      });

      try {
        double initialStock = double.tryParse(_initialStockController.text.trim()) ?? 0.0;
        double minStockLevel = double.tryParse(_minStockLevelController.text.trim()) ?? 0.0;

        await _firestore // Using _firestore instance
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects')
            .doc(widget.projectId)
            .collection('materials')
            .add({
          'name': _nameController.text.trim(),
          'unit': _unitController.text.trim(),
          'currentStock': initialStock, // Initial stock also becomes current stock
          'minStockLevel': minStockLevel,
          'supplierName': _supplierNameController.text.trim(),
          'supplierContact': _supplierContactController.text.trim(),
          'createdAt': FieldValue.serverTimestamp(), // Use FieldValue.serverTimestamp()
          'updatedAt': FieldValue.serverTimestamp(), // Also add updatedAt for consistency
        });

        if (mounted) {
          _showSnackBar('Material added successfully!');
          Navigator.of(context).pop();
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to add material: ${e.message}');
        }
      } catch (e) {
        if (mounted) {
          _showSnackBar('An unexpected error occurred: ${e.toString()}');
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add New Material'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor, // Added for theme consistency
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Text(
                'Enter Material Details',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColorDark,
                ),
              ),
              const SizedBox(height: 30),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Material Name (e.g., Cement, Sand)',
                  prefixIcon: Icon(Icons.category),
                  border: OutlineInputBorder(), // Added border for better visual
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter material name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _unitController,
                decoration: const InputDecoration(
                  labelText: 'Unit (e.g., Bags, Ton, Cubic Feet)',
                  prefixIcon: Icon(Icons.straighten),
                  border: OutlineInputBorder(), // Added border
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter unit';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _initialStockController,
                decoration: const InputDecoration(
                  labelText: 'Initial Stock Quantity',
                  prefixIcon: Icon(Icons.numbers),
                  border: OutlineInputBorder(), // Added border
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter initial stock';
                  }
                  if (double.tryParse(value) == null) {
                    return 'Please enter a valid number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _minStockLevelController,
                decoration: const InputDecoration(
                  labelText: 'Minimum Stock Level (Optional)',
                  prefixIcon: Icon(Icons.low_priority),
                  border: OutlineInputBorder(), // Added border
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value != null && value.isNotEmpty && double.tryParse(value) == null) {
                    return 'Please enter a valid number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _supplierNameController,
                decoration: const InputDecoration(
                  labelText: 'Supplier Name (Optional)',
                  prefixIcon: Icon(Icons.people),
                  border: OutlineInputBorder(), // Added border
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _supplierContactController,
                decoration: const InputDecoration(
                  labelText: 'Supplier Contact (Optional)',
                  prefixIcon: Icon(Icons.contact_phone),
                  border: OutlineInputBorder(), // Added border
                ),
                keyboardType: TextInputType.phone, // Changed to phone for contact
              ),
              const SizedBox(height: 40),
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon( // Changed to ElevatedButton.icon for better aesthetics
                      onPressed: _submitForm, // Changed to _submitForm
                      icon: const Icon(Icons.add),
                      label: const Text('Add Material'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        textStyle: const TextStyle(fontSize: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

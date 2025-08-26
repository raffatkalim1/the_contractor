import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EditMaterialScreen extends StatefulWidget {
  final String projectId;
  final String materialId;
  final Map<String, dynamic> initialData;

  const EditMaterialScreen({
    super.key,
    required this.projectId,
    required this.materialId,
    required this.initialData,
  });

  @override
  State<EditMaterialScreen> createState() => _EditMaterialScreenState();
}

class _EditMaterialScreenState extends State<EditMaterialScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _unitController;
  late TextEditingController _minStockLevelController;
  late TextEditingController _supplierNameController;
  late TextEditingController _supplierContactController;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false; // Added loading state

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialData['name'] ?? '');
    _unitController = TextEditingController(text: widget.initialData['unit'] ?? '');
    // Ensure minStockLevel is always treated as a double for consistency
    _minStockLevelController = TextEditingController(
        text: (widget.initialData['minStockLevel']?.toDouble() ?? 0.0).toStringAsFixed(2));
    _supplierNameController = TextEditingController(text: widget.initialData['supplierName'] ?? '');
    _supplierContactController = TextEditingController(text: widget.initialData['supplierContact'] ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _minStockLevelController.dispose();
    _supplierNameController.dispose();
    _supplierContactController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      User? currentUser = _auth.currentUser;
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to update material.');
        }
        return;
      }

      setState(() {
        _isLoading = true; // Show loading indicator
      });

      try {
        await _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects')
            .doc(widget.projectId)
            .collection('materials')
            .doc(widget.materialId)
            .update({
          'name': _nameController.text.trim(),
          'unit': _unitController.text.trim(),
          'minStockLevel': double.parse(_minStockLevelController.text.trim()),
          'supplierName': _supplierNameController.text.trim(),
          'supplierContact': _supplierContactController.text.trim(),
          'updatedAt': FieldValue.serverTimestamp(), // Update timestamp
        });

        if (mounted) {
          _showSnackBar('Material updated successfully!');
          Navigator.of(context).pop();
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to update material: ${e.message}');
        }
      } catch (e) {
        if (mounted) {
          _showSnackBar('An unexpected error occurred: ${e.toString()}');
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false; // Hide loading indicator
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
        title: const Text('Edit Material'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0), // Consistent padding
        child: Form(
          key: _formKey,
          child: ListView( // Changed to ListView for scrollability and consistency
            children: [
              Text(
                'Update Material Details',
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
                  labelText: 'Material Name',
                  hintText: 'e.g., Cement, Bricks',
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
                  labelText: 'Unit',
                  hintText: 'e.g., Bags, Ton, Sq. Ft.',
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
                controller: _minStockLevelController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Minimum Stock Level',
                  hintText: 'e.g., 20.00 (for low stock alert)',
                  prefixIcon: Icon(Icons.low_priority),
                  border: OutlineInputBorder(), // Added border
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter minimum stock level';
                  }
                  if (double.tryParse(value) == null) {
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
                  hintText: 'e.g., ABC Suppliers',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(), // Added border
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _supplierContactController,
                keyboardType: TextInputType.phone, // Changed to phone
                decoration: const InputDecoration(
                  labelText: 'Supplier Contact (Optional)',
                  hintText: 'e.g., +91 9876543210',
                  prefixIcon: Icon(Icons.phone),
                  border: OutlineInputBorder(), // Added border
                ),
              ),
              const SizedBox(height: 40),
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon(
                      onPressed: _submitForm,
                      icon: const Icon(Icons.save),
                      label: const Text('Save Changes'),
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

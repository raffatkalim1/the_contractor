import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class RecordMaterialPurchaseScreen extends StatefulWidget {
  final String projectId;
  final String materialId;
  final String materialName;
  final String materialUnit; // Unit of the material

  const RecordMaterialPurchaseScreen({
    super.key,
    required this.projectId,
    required this.materialId,
    required this.materialName,
    required this.materialUnit,
  });

  @override
  State<RecordMaterialPurchaseScreen> createState() => _RecordMaterialPurchaseScreenState();
}

class _RecordMaterialPurchaseScreenState extends State<RecordMaterialPurchaseScreen> {
  // Firebase Firestore instance
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance; // Added FirebaseAuth instance

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _costController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _supplierNameController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  DateTime? _selectedDate;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _dateController.text = DateFormat('yyyy-MM-dd').format(_selectedDate!);
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    _dateController.dispose();
    _supplierNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
              onPrimary: Colors.white,
              surface: Theme.of(context).cardColor,
              onSurface: Colors.black,
            ),
            dialogBackgroundColor: Colors.white,
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _dateController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _recordPurchase() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      User? currentUser = _auth.currentUser; // Use the class's FirebaseAuth instance
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to record a purchase.');
          // Navigator.of(context).pop(); // Don't pop immediately, let the user see the snackbar
        }
        setState(() { _isLoading = false; });
        return;
      }

      if (_selectedDate == null) {
        if (mounted) {
          _showSnackBar('Please select a date for the purchase.');
        }
        setState(() { _isLoading = false; });
        return;
      }

      try {
        double quantity = double.parse(_quantityController.text.trim());
        double cost = double.parse(_costController.text.trim());
        double pricePerUnit = quantity > 0 ? cost / quantity : 0.0; // Calculate price per unit

        // 1. Add purchase record to sub-collection
        await _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects')
            .doc(widget.projectId)
            .collection('materials')
            .doc(widget.materialId)
            .collection('purchase_history') // New sub-collection
            .add({
          'quantity': quantity,
          'unit': widget.materialUnit,
          'totalPrice': cost, // Storing total cost
          'pricePerUnit': pricePerUnit, // Storing calculated price per unit
          'date': _selectedDate,
          'supplierName': _supplierNameController.text.trim(),
          'notes': _notesController.text.trim(),
          'recordedAt': Timestamp.now(),
        });

        // 2. Update current stock in the main material document
        await _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects')
            .doc(widget.projectId)
            .collection('materials')
            .doc(widget.materialId)
            .update({
          'currentStock': FieldValue.increment(quantity), // Increase stock
          'lastPurchasedAt': Timestamp.now(), // Update last purchase date
        });

        if (mounted) {
          _showSnackBar('Material purchase recorded and stock updated!');
          Navigator.of(context).pop();
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to record purchase: ${e.message}');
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
        title: Text('Record Purchase for ${widget.materialName}'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Text(
                'Record Purchase for ${widget.materialName}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColorDark,
                ),
              ),
              const SizedBox(height: 30),
              TextFormField(
                controller: _quantityController,
                decoration: InputDecoration(
                  labelText: 'Quantity (${widget.materialUnit})',
                  prefixIcon: const Icon(Icons.numbers),
                  border: const OutlineInputBorder(), // Added border
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter quantity';
                  }
                  if (double.tryParse(value) == null || double.parse(value)! <= 0) {
                    return 'Please enter a valid positive number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _costController,
                decoration: const InputDecoration(
                  labelText: 'Total Cost (₹)',
                  prefixIcon: Icon(Icons.currency_rupee),
                  border: OutlineInputBorder(), // Added border
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter total cost';
                  }
                  if (double.tryParse(value) == null || double.parse(value)! <= 0) {
                    return 'Please enter a valid positive cost';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _dateController,
                readOnly: true,
                onTap: () => _selectDate(context),
                decoration: InputDecoration(
                  labelText: 'Purchase Date',
                  border: const OutlineInputBorder(), // Added border
                  prefixIcon: const Icon(Icons.calendar_today),
                  suffixIcon: Icon(Icons.arrow_drop_down, color: Theme.of(context).primaryColor),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a date';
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
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                  prefixIcon: Icon(Icons.notes),
                  border: OutlineInputBorder(), // Added border
                ),
                maxLines: 3,
                keyboardType: TextInputType.multiline,
              ),
              const SizedBox(height: 40),
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon(
                      onPressed: _recordPurchase,
                      icon: const Icon(Icons.add_shopping_cart, color: Colors.white), // Changed icon
                      label: const Text('Record Purchase'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).primaryColor, // Consistent button color
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        textStyle: const TextStyle(fontSize: 18, color: Colors.white),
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

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class EditMaterialPurchaseScreen extends StatefulWidget {
  final String projectId;
  final String materialId;
  final String purchaseId;
  final String materialUnit;
  final Map<String, dynamic> initialData;

  const EditMaterialPurchaseScreen({
    super.key,
    required this.projectId,
    required this.materialId,
    required this.purchaseId,
    required this.materialUnit,
    required this.initialData,
  });

  @override
  State<EditMaterialPurchaseScreen> createState() => _EditMaterialPurchaseScreenState();
}

class _EditMaterialPurchaseScreenState extends State<EditMaterialPurchaseScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _quantityController;
  late TextEditingController _costController;
  late TextEditingController _dateController;
  late TextEditingController _supplierNameController;
  late TextEditingController _notesController;
  DateTime? _selectedDate;
  bool _isLoading = false;

  // Store the original quantity to calculate the stock difference correctly
  late double _originalQuantity;

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(text: widget.initialData['quantity']?.toString() ?? '0');
    _costController = TextEditingController(text: widget.initialData['cost']?.toString() ?? '0');
    _supplierNameController = TextEditingController(text: widget.initialData['supplierName'] ?? '');
    _notesController = TextEditingController(text: widget.initialData['notes'] ?? '');

    _originalQuantity = widget.initialData['quantity']?.toDouble() ?? 0.0;

    if (widget.initialData['date'] != null) {
      if (widget.initialData['date'] is Timestamp) {
        _selectedDate = widget.initialData['date'].toDate();
      } else if (widget.initialData['date'] is String) {
        try {
          _selectedDate = DateTime.parse(widget.initialData['date']);
        } catch (e) {
          _selectedDate = null;
        }
      }
    }
    _dateController = TextEditingController(
      text: _selectedDate != null
          ? DateFormat('yyyy-MM-dd').format(_selectedDate!)
          : '',
    );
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

  Future<void> _updatePurchase() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to update a purchase.');
          Navigator.of(context).pop();
        }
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
        double newQuantity = double.parse(_quantityController.text.trim());
        double cost = double.parse(_costController.text.trim());

        // Calculate the difference in quantity to update stock correctly
        double quantityDifference = newQuantity - _originalQuantity;

        // 1. Update purchase record in sub-collection
        await _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects')
            .doc(widget.projectId)
            .collection('materials')
            .doc(widget.materialId)
            .collection('purchase_history')
            .doc(widget.purchaseId)
            .update({
          'quantity': newQuantity,
          'unit': widget.materialUnit, // Unit should generally not change on edit
          'cost': cost,
          'date': _selectedDate,
          'supplierName': _supplierNameController.text.trim(),
          'notes': _notesController.text.trim(),
          'updatedAt': Timestamp.now(), // Add update timestamp
        });

        // 2. Update current stock in the main material document based on quantity difference
        if (quantityDifference != 0) {
          await _firestore
              .collection('users')
              .doc(currentUser.uid)
              .collection('projects')
              .doc(widget.projectId)
              .collection('materials')
              .doc(widget.materialId)
              .update({
            'currentStock': FieldValue.increment(quantityDifference),
          });
        }


        if (mounted) {
          _showSnackBar('Material purchase updated and stock adjusted!');
          Navigator.of(context).pop();
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to update purchase: ${e.message}');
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
        title: Text('Edit Purchase for ${widget.initialData['name'] ?? 'Material'}'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Text(
                'Edit Purchase for ${widget.initialData['name'] ?? 'Material'} (${widget.materialUnit})',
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
                  border: Theme.of(context).inputDecorationTheme.border,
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
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                  prefixIcon: Icon(Icons.notes),
                ),
                maxLines: 3,
                keyboardType: TextInputType.multiline,
              ),
              const SizedBox(height: 40),
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton(
                      onPressed: _updatePurchase,
                      child: const Text('Update Purchase'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

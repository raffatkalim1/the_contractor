import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class RecordMaterialConsumptionScreen extends StatefulWidget {
  final String projectId;
  final String materialId;
  final String materialName;
  final String materialUnit; // Unit of the material
  final double currentStock; // Current stock to prevent over-consumption

  const RecordMaterialConsumptionScreen({
    super.key,
    required this.projectId,
    required this.materialId,
    required this.materialName,
    required this.materialUnit,
    required this.currentStock,
  });

  @override
  State<RecordMaterialConsumptionScreen> createState() => _RecordMaterialConsumptionScreenState();
}

class _RecordMaterialConsumptionScreenState extends State<RecordMaterialConsumptionScreen> {
  // Firebase Firestore instance
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _usedByController = TextEditingController(); // Controller for 'Used By'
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
    _dateController.dispose();
    _usedByController.dispose();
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

  Future<void> _recordConsumption() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      User? currentUser = _auth.currentUser;
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to record consumption.');
        }
        setState(() { _isLoading = false; });
        return;
      }

      if (_selectedDate == null) {
        if (mounted) {
          _showSnackBar('Please select a date for the consumption.');
        }
        setState(() { _isLoading = false; });
        return;
      }

      try {
        double quantity = double.parse(_quantityController.text.trim());

        // Prevent over-consumption
        if (quantity > widget.currentStock) {
          if (mounted) {
            _showSnackBar(
                'Consumption quantity (${quantity.toStringAsFixed(2)} ${widget.materialUnit}) cannot exceed current stock (${widget.currentStock.toStringAsFixed(2)} ${widget.materialUnit}).');
          }
          setState(() { _isLoading = false; });
          return;
        }

        // 1. Add consumption record to sub-collection
        await _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects')
            .doc(widget.projectId)
            .collection('materials')
            .doc(widget.materialId)
            .collection('consumption_history') // New sub-collection
            .add({
          'quantity': quantity,
          'unit': widget.materialUnit,
          'date': _selectedDate,
          'usedBy': _usedByController.text.trim(), // Added 'Used By' field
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
          'currentStock': FieldValue.increment(-quantity), // Decrease stock
          'lastConsumedAt': Timestamp.now(), // Update last consumption date
        });

        if (mounted) {
          _showSnackBar('Material consumption recorded and stock updated!');
          Navigator.of(context).pop();
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to record consumption: ${e.message}');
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
        title: Text('Record Consumption for ${widget.materialName}'),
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
                'Record Consumption for ${widget.materialName}',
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
                  labelText: 'Quantity Consumed (${widget.materialUnit})',
                  prefixIcon: const Icon(Icons.arrow_downward),
                  border: const OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter quantity consumed';
                  }
                  if (double.tryParse(value) == null || double.parse(value)! <= 0) {
                    return 'Please enter a valid positive number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              Text(
                'Current Stock Available: ${widget.currentStock.toStringAsFixed(2)} ${widget.materialUnit}',
                style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _dateController,
                readOnly: true,
                onTap: () => _selectDate(context),
                decoration: InputDecoration(
                  labelText: 'Consumption Date',
                  border: const OutlineInputBorder(),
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
                controller: _usedByController,
                decoration: const InputDecoration(
                  labelText: 'Consumed By (Optional)', // Label for new field
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                  prefixIcon: Icon(Icons.notes),
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                keyboardType: TextInputType.multiline,
              ),
              const SizedBox(height: 40),
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton.icon(
                      onPressed: _recordConsumption,
                      icon: const Icon(Icons.local_fire_department, color: Colors.white), // Consistent icon
                      label: const Text('Record Consumption'),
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

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class EditPaymentExpenseScreen extends StatefulWidget {
  final String entryId;
  final Map<String, dynamic> initialData;
  final String projectId; // Current project ID
  const EditPaymentExpenseScreen({
    super.key,
    required this.entryId,
    required this.initialData,
    required this.projectId,
  });

  @override
  State<EditPaymentExpenseScreen> createState() => _EditPaymentExpenseScreenState();
}

class _EditPaymentExpenseScreenState extends State<EditPaymentExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _amountController;
  late TextEditingController _descriptionController;
  late TextEditingController _notesController;
  late TextEditingController _dateController;
  late String _transactionType;
  DateTime? _selectedDate;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: widget.initialData['amount']?.toString() ?? '');
    _descriptionController = TextEditingController(text: widget.initialData['description'] ?? '');
    _notesController = TextEditingController(text: widget.initialData['notes'] ?? '');
    _transactionType = widget.initialData['type'] ?? 'Income';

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
    _amountController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    _dateController.dispose();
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

  Future<void> _updateTransaction() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to update a transaction.');
          Navigator.of(context).pop();
        }
        return;
      }

      if (_selectedDate == null) {
        if (mounted) {
          _showSnackBar('Please select a date for the transaction.');
        }
        setState(() { _isLoading = false; });
        return;
      }

      try {
        double amount = double.parse(_amountController.text.trim());

        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects')
            .doc(widget.projectId) // Use projectId
            .collection('payments_expenses')
            .doc(widget.entryId)
            .update({
          'type': _transactionType,
          'amount': amount,
          'description': _descriptionController.text.trim(),
          'notes': _notesController.text.trim(),
          'date': _selectedDate,
          'updatedAt': Timestamp.now(),
        });

        if (mounted) {
          _showSnackBar('Transaction updated successfully!');
          Navigator.of(context).pop();
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to update transaction: ${e.message}');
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
        title: const Text('Edit Transaction'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Text(
                'Edit Transaction Details',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColorDark,
                ),
              ),
              const SizedBox(height: 30),
              DropdownButtonFormField<String>(
                value: _transactionType,
                decoration: InputDecoration(
                  labelText: 'Transaction Type',
                  border: Theme.of(context).inputDecorationTheme.border,
                  prefixIcon: const Icon(Icons.category),
                ),
                items: <String>['Income', 'Worker Payment', 'Other Expense']
                    .map<DropdownMenuItem<String>>((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  setState(() {
                    _transactionType = newValue!;
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a transaction type';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description (e.g., Cement Purchase, Daily Wage)',
                  prefixIcon: Icon(Icons.description),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a description';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _amountController,
                decoration: const InputDecoration(
                  labelText: 'Amount (₹)',
                  prefixIcon: Icon(Icons.currency_rupee),
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter the amount';
                  }
                  if (double.tryParse(value) == null) {
                    return 'Please enter a valid number';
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
                  labelText: 'Date',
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
                      onPressed: _updateTransaction,
                      child: const Text('Update Transaction'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

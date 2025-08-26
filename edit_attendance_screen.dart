import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class EditAttendanceScreen extends StatefulWidget {
  final String workerId;
  final String attendanceDateId; // YYYY-MM-dd format
  final String projectId; // Add projectId here
  final Map<String, dynamic> initialData;

  const EditAttendanceScreen({
    super.key,
    required this.workerId,
    required this.attendanceDateId,
    required this.initialData,
    required this.projectId, // Make it required
  });

  @override
  State<EditAttendanceScreen> createState() => _EditAttendanceScreenState();
}

class _EditAttendanceScreenState extends State<EditAttendanceScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _dateController;
  late TextEditingController _notesController;
  late String _selectedStatus; // Default status
  DateTime? _selectedDate;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.initialData['notes'] ?? '');
    _selectedStatus = widget.initialData['status'] ?? 'Present';

    // Initialize selectedDate and _dateController
    if (widget.initialData['date'] is Timestamp) {
      _selectedDate = (widget.initialData['date'] as Timestamp).toDate();
    } else {
      _selectedDate = DateTime.now(); // Fallback
    }
    _dateController = TextEditingController(text: DateFormat('yyyy-MM-dd').format(_selectedDate!));
  }

  @override
  void dispose() {
    _dateController.dispose();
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

  Future<void> _updateAttendance() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to update attendance.');
          Navigator.of(context).pop();
        }
        return;
      }

      if (_selectedDate == null) {
        if (mounted) {
          _showSnackBar('Please select a date for attendance.');
        }
        setState(() { _isLoading = false; });
        return;
      }

      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects') // projects subcollection
            .doc(widget.projectId) // Specific project document
            .collection('workers')
            .doc(widget.workerId)
            .collection('attendance')
            .doc(widget.attendanceDateId) // Use the existing document ID
            .update({
          'date': _selectedDate,
          'status': _selectedStatus, // 'Present', 'Absent', 'Half Day', 'Overtime'
          'notes': _notesController.text.trim(),
          'updatedAt': Timestamp.now(), // Jab attendance update ki gayi
        });

        if (mounted) {
          _showSnackBar('Attendance updated successfully!');
          Navigator.of(context).pop(); // Go back to worker detail
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to update attendance: ${e.message}');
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
        title: const Text('Edit Attendance'),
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
                'Edit Attendance Details',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColorDark,
                ),
              ),
              const SizedBox(height: 30),
              // Date Field (for attendance date)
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
              // Status Selection (Present/Absent/Half Day/Overtime)
              DropdownButtonFormField<String>(
                value: _selectedStatus,
                decoration: InputDecoration(
                  labelText: 'Status',
                  border: Theme.of(context).inputDecorationTheme.border,
                  prefixIcon: const Icon(Icons.how_to_reg),
                ),
                items: <String>['Present', 'Absent', 'Half Day', 'Overtime']
                    .map<DropdownMenuItem<String>>((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  setState(() {
                    _selectedStatus = newValue!;
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a status';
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
                      onPressed: _updateAttendance,
                      child: const Text('Update Attendance'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

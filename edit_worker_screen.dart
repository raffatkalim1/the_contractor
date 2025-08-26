import 'package:flutter/material.dart'; // Corrected from .h to .dart
import 'package:cloud_firestore/cloud_firestore.dart'; // Corrected from .h to .dart
import 'package:firebase_auth/firebase_auth.dart'; // Corrected from .h to .dart
import 'package:intl/intl.dart'; // Corrected from .h to .dart

class EditWorkerScreen extends StatefulWidget {
  final String workerId;
  final Map<String, dynamic> initialData;
  final String projectId; // Add projectId here

  const EditWorkerScreen({
    super.key,
    required this.workerId,
    required this.initialData,
    required this.projectId, // Make it required
  });

  @override
  State<EditWorkerScreen> createState() => _EditWorkerScreenState();
}

class _EditWorkerScreenState extends State<EditWorkerScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _roleController;
  late TextEditingController _contactController;
  late TextEditingController _joiningDateController;
  late TextEditingController _dailyWageController; // Daily Wage controller
  late TextEditingController _weeklySalaryAmountController; // Weekly Salary controller
  late TextEditingController _halfDayMultiplierController; // Half Day Multiplier controller
  late TextEditingController _overtimeRateController; // Overtime Rate controller

  DateTime? _selectedJoiningDate;
  bool _isLoading = false;
  bool _isWeeklySalary = false; // Add this state variable for the toggle
  String _weeklyStartDay = 'Monday'; // Default weekly start day

  @override
  void initState() {
    super.initState();
    // Initial data se controllers ko populate karein
    _nameController = TextEditingController(text: widget.initialData['name'] ?? '');
    _roleController = TextEditingController(text: widget.initialData['role'] ?? '');
    _contactController = TextEditingController(text: widget.initialData['contact'] ?? '');

    // Joining Date ko handle karein (Timestamp ya String se)
    if (widget.initialData['joiningDate'] != null) {
      if (widget.initialData['joiningDate'] is Timestamp) {
        _selectedJoiningDate = widget.initialData['joiningDate'].toDate();
      } else if (widget.initialData['joiningDate'] is String) {
        try {
          _selectedJoiningDate = DateTime.parse(widget.initialData['joiningDate']);
        } catch (e) {
          _selectedJoiningDate = null; // Agar parse na ho to null rakhein
        }
      }
    }
    _joiningDateController = TextEditingController(
      text: _selectedJoiningDate != null
          ? DateFormat('yyyy-MM-dd').format(_selectedJoiningDate!)
          : '',
    );

    // Wage structure fields
    _dailyWageController = TextEditingController(text: (widget.initialData['dailyWage'] ?? 0.0).toString());
    _isWeeklySalary = widget.initialData['isWeeklySalary'] ?? false;
    _weeklySalaryAmountController = TextEditingController(text: (widget.initialData['weeklySalaryAmount'] ?? 0.0).toString());
    _halfDayMultiplierController = TextEditingController(text: (widget.initialData['halfDayMultiplier'] ?? 0.5).toString());
    _overtimeRateController = TextEditingController(text: (widget.initialData['overtimeRate'] ?? 1.5).toString());
    _weeklyStartDay = widget.initialData['weeklyStartDay'] ?? 'Monday';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _roleController.dispose();
    _contactController.dispose();
    _joiningDateController.dispose();
    _dailyWageController.dispose();
    _weeklySalaryAmountController.dispose();
    _halfDayMultiplierController.dispose();
    _overtimeRateController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedJoiningDate ?? DateTime.now(),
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
    if (picked != null && picked != _selectedJoiningDate) {
      setState(() {
        _selectedJoiningDate = picked;
        _joiningDateController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _updateWorker() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to update a worker.');
          Navigator.of(context).pop();
        }
        return;
      }

      if (_selectedJoiningDate == null) {
        if (mounted) {
          _showSnackBar('Please select a joining date.');
        }
        setState(() { _isLoading = false; });
        return;
      }

      try {
        // Prepare wage data based on _isWeeklySalary
        Map<String, dynamic> wageData;
        if (_isWeeklySalary) {
          wageData = {
            'isWeeklySalary': true,
            'weeklySalaryAmount': double.tryParse(_weeklySalaryAmountController.text.trim()) ?? 0.0,
            'dailyWage': 0.0, // Reset daily wage if weekly salary is chosen
            'halfDayMultiplier': 0.0, // Reset these too
            'overtimeRate': 0.0,
            'weeklyStartDay': _weeklyStartDay,
          };
        } else {
          wageData = {
            'isWeeklySalary': false,
            'dailyWage': double.tryParse(_dailyWageController.text.trim()) ?? 0.0,
            'halfDayMultiplier': double.tryParse(_halfDayMultiplierController.text.trim()) ?? 0.5,
            'overtimeRate': double.tryParse(_overtimeRateController.text.trim()) ?? 1.5,
            'weeklySalaryAmount': 0.0, // Reset weekly salary if daily wage is chosen
            'weeklyStartDay': _weeklyStartDay,
          };
        }


        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects')
            .doc(widget.projectId) // Use projectId here
            .collection('workers')
            .doc(widget.workerId) // Specific worker document ko update karein
            .update({
          'name': _nameController.text.trim(),
          'role': _roleController.text.trim(),
          'contact': _contactController.text.trim(),
          'joiningDate': _selectedJoiningDate,
          ...wageData, // Merge wage data
          'updatedAt': Timestamp.now(), // Update timestamp
        });

        if (mounted) {
          _showSnackBar('Worker updated successfully!');
          Navigator.of(context).pop(); // Worker list par wapas jayein
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to update worker: ${e.message}');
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
        title: const Text('Edit Worker'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Text(
                'Edit Worker Details',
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
                  labelText: 'Worker Name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter worker\'s name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _roleController,
                decoration: const InputDecoration(
                  labelText: 'Role (e.g., Mason, Carpenter)',
                  prefixIcon: Icon(Icons.engineering),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter worker\'s role';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _contactController,
                decoration: const InputDecoration(
                  labelText: 'Contact (Phone/Email)',
                  prefixIcon: Icon(Icons.phone),
                ),
                keyboardType: TextInputType.text,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter worker\'s contact details';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              // Joining Date field
              TextFormField(
                controller: _joiningDateController,
                readOnly: true,
                onTap: () => _selectDate(context),
                decoration: InputDecoration(
                  labelText: 'Joining Date',
                  border: Theme.of(context).inputDecorationTheme.border,
                  prefixIcon: const Icon(Icons.calendar_today),
                  suffixIcon: Icon(Icons.arrow_drop_down, color: Theme.of(context).primaryColor),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select a joining date';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 30),
              Text(
                'Wage Structure',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColorDark,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Is Weekly Salary?',
                    style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                  ),
                  Switch(
                    value: _isWeeklySalary,
                    onChanged: (value) {
                      setState(() {
                        _isWeeklySalary = value;
                      });
                    },
                    activeColor: Theme.of(context).primaryColor,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (_isWeeklySalary) // Only show if weekly salary is enabled
                TextFormField(
                  controller: _weeklySalaryAmountController,
                  decoration: const InputDecoration(
                    labelText: 'Weekly Salary Amount (₹)',
                    prefixIcon: Icon(Icons.money),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (_isWeeklySalary && (value == null || value.isEmpty)) {
                      return 'Please enter weekly salary amount';
                    }
                    if (_isWeeklySalary && double.tryParse(value!) == null) {
                      return 'Please enter a valid number';
                    }
                    return null;
                  },
                )
              else // Only show if weekly salary is disabled (i.e., daily wage system)
                Column(
                  children: [
                    TextFormField(
                      controller: _dailyWageController,
                      decoration: const InputDecoration(
                        labelText: 'Daily Wage (₹)',
                        prefixIcon: Icon(Icons.money),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (!_isWeeklySalary && (value == null || value.isEmpty)) {
                          return 'Please enter daily wage';
                        }
                        if (!_isWeeklySalary && double.tryParse(value!) == null) {
                          return 'Please enter a valid number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _halfDayMultiplierController,
                      decoration: const InputDecoration(
                        labelText: 'Half Day Multiplier (e.g., 0.5)',
                        prefixIcon: Icon(Icons.timelapse),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (!_isWeeklySalary && (value == null || value.isEmpty)) {
                          return 'Please enter half day multiplier';
                        }
                        if (!_isWeeklySalary && double.tryParse(value!) == null) {
                          return 'Please enter a valid number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _overtimeRateController,
                      decoration: const InputDecoration(
                        labelText: 'Overtime Rate (e.g., 1.5)',
                        prefixIcon: Icon(Icons.schedule),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (!_isWeeklySalary && (value == null || value.isEmpty)) {
                          return 'Please enter overtime rate';
                        }
                        if (!_isWeeklySalary && double.tryParse(value!) == null) {
                          return 'Please enter a valid number';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                value: _weeklyStartDay,
                decoration: InputDecoration(
                  labelText: 'Week Starts On',
                  border: Theme.of(context).inputDecorationTheme.border,
                  prefixIcon: const Icon(Icons.calendar_view_week),
                ),
                items: <String>['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']
                    .map<DropdownMenuItem<String>>((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  setState(() {
                    _weeklyStartDay = newValue!;
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select the week start day';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 40),
              _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton(
                      onPressed: _updateWorker, // Yeh function worker ko update karega
                      child: const Text('Update Worker'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

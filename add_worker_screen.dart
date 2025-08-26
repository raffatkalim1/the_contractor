import 'package:flutter/material.dart'; // .h ki jagah .dart
import 'package:cloud_firestore/cloud_firestore.dart'; // .h ki jagah .dart
import 'package:firebase_auth/firebase_auth.dart'; // .h ki jagah .dart
import 'package:intl/intl.dart'; // .h ki jagah .dart

class AddWorkerScreen extends StatefulWidget {
  final String projectId; // Add projectId here
  const AddWorkerScreen({super.key, required this.projectId}); // Constructor update

  @override
  State<AddWorkerScreen> createState() => _AddWorkerScreenState();
}

class _AddWorkerScreenState extends State<AddWorkerScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _roleController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _joiningDateController = TextEditingController();
  DateTime? _selectedJoiningDate;
  bool _isLoading = false;

  // Wage structure fields (added here for completeness)
  final TextEditingController _dailyWageController = TextEditingController();
  final TextEditingController _weeklySalaryAmountController = TextEditingController();
  final TextEditingController _halfDayMultiplierController = TextEditingController();
  final TextEditingController _overtimeRateController = TextEditingController();
  bool _isWeeklySalary = false; // Add this state variable for the toggle
  String _weeklyStartDay = 'Monday'; // Default weekly start day


  @override
  void initState() {
    super.initState();
    // Default to today's date
    _selectedJoiningDate = DateTime.now();
    _joiningDateController.text = DateFormat('yyyy-MM-dd').format(_selectedJoiningDate!);

    // Initialize wage controllers with default values if not provided
    _dailyWageController.text = (0.0).toString();
    _weeklySalaryAmountController.text = (0.0).toString();
    _halfDayMultiplierController.text = (0.5).toString();
    _overtimeRateController.text = (1.5).toString();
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

  Future<void> _addWorker() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        if (mounted) {
          _showSnackBar('You must be logged in to add a worker.');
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
            .collection('projects') // projects collection use karein
            .doc(widget.projectId) // specific projectId use karein
            .collection('workers')
            .add({
          'name': _nameController.text.trim(),
          'role': _roleController.text.trim(),
          'contact': _contactController.text.trim(),
          'joiningDate': _selectedJoiningDate,
          ...wageData, // Merge wage data
          'addedAt': Timestamp.now(),
        });

        if (mounted) {
          _showSnackBar('Worker added successfully!');
          Navigator.of(context).pop();
        }
      } on FirebaseException catch (e) {
        if (mounted) {
          _showSnackBar('Failed to add worker: ${e.message}');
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
        title: const Text('Add New Worker'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Text(
                'Enter Worker Details',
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
                textAlign: TextAlign.center,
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
                      onPressed: _addWorker,
                      child: const Text('Add Worker'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

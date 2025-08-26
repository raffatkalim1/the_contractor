import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'edit_worker_screen.dart';
import 'record_worker_payment_screen.dart';
import 'edit_worker_payment_screen.dart';
import 'mark_attendance_screen.dart';
import 'edit_attendance_screen.dart';

class WorkerDetailScreen extends StatefulWidget {
  final String workerId;
  final String projectId; // Add projectId here
  final Map<String, dynamic> workerData;

  const WorkerDetailScreen({
    super.key,
    required this.workerId,
    required this.workerData,
    required this.projectId, // Make it required
  });

  @override
  State<WorkerDetailScreen> createState() => _WorkerDetailScreenState();
}

class _WorkerDetailScreenState extends State<WorkerDetailScreen> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late TabController _tabController;

  Map<String, double> _currentWeekSummary = {
    'earned': 0.0,
    'paid': 0.0,
    'advance': 0.0,
    'netBalance': 0.0,
  };
  DateTime? _currentWeekStartDate;
  DateTime? _currentWeekEndDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _calculateWeeklySummary(); // Call this to get initial weekly summary
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  String _getFormattedDateHeader(String dateString) {
    DateTime date = DateTime.parse(dateString);
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);
    DateTime yesterday = DateTime(now.year, now.month, now.day - 1);

    if (date.year == today.year && date.month == today.month && date.day == today.day) {
      return 'Today';
    } else if (date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day) {
      return 'Yesterday';
    } else {
      return DateFormat('MMM dd, yyyy').format(date);
    }
  }

  // Function to determine the start of the week based on worker's setting
  DateTime _getStartOfWeek(DateTime date, String startDay) {
    int weekday = date.weekday; // Monday is 1, Sunday is 7
    int startDayIndex; // Convert string day to int index (Monday is 1)

    switch (startDay) {
      case 'Monday': startDayIndex = 1; break;
      case 'Tuesday': startDayIndex = 2; break;
      case 'Wednesday': startDayIndex = 3; break;
      case 'Thursday': startDayIndex = 4; break;
      case 'Friday': startDayIndex = 5; break;
      case 'Saturday': startDayIndex = 6; break;
      case 'Sunday': startDayIndex = 7; break;
      default: startDayIndex = 1; // Default to Monday
    }

    int daysToSubtract = (weekday - startDayIndex + 7) % 7;
    return DateTime(date.year, date.month, date.day - daysToSubtract);
  }

  Future<void> _calculateWeeklySummary() async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) return;

    // Worker's Wage Structure Details
    double dailyWage = widget.workerData['dailyWage']?.toDouble() ?? 0.0;
    bool isWeeklySalary = widget.workerData['isWeeklySalary'] ?? false;
    double weeklySalaryAmount = widget.workerData['weeklySalaryAmount']?.toDouble() ?? 0.0;
    double halfDayMultiplier = widget.workerData['halfDayMultiplier']?.toDouble() ?? 0.5;
    double overtimeRate = widget.workerData['overtimeRate']?.toDouble() ?? 1.5;
    String weeklyStartDay = widget.workerData['weeklyStartDay'] ?? 'Monday';

    // Determine the current week's start and end dates
    DateTime now = DateTime.now();
    DateTime startOfWeek = _getStartOfWeek(now, weeklyStartDay);
    DateTime endOfWeek = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day + 6, 23, 59, 59); // End of the 7th day

    double earnedWage = 0.0;
    double weeklyPaid = 0.0;
    double weeklyAdvance = 0.0;

    // 1. Calculate Earned Wage based on attendance
    if (isWeeklySalary) {
      earnedWage = weeklySalaryAmount;
    } else {
      try {
        QuerySnapshot attendanceSnapshot = await _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects') // projects subcollection
            .doc(widget.projectId) // Specific project document
            .collection('workers')
            .doc(widget.workerId)
            .collection('attendance')
            .where('date', isGreaterThanOrEqualTo: startOfWeek)
            .where('date', isLessThanOrEqualTo: endOfWeek)
            .get();

        for (var doc in attendanceSnapshot.docs) {
          var attData = doc.data() as Map<String, dynamic>;
          String status = attData['status'] ?? '';
          switch (status) {
            case 'Present':
              earnedWage += dailyWage;
              break;
            case 'Half Day':
              earnedWage += (dailyWage * halfDayMultiplier);
              break;
            case 'Overtime':
              // Assuming overtime rate is a multiplier of daily wage.
              // If it's a fixed amount, adjust this logic.
              earnedWage += (dailyWage * overtimeRate);
              break;
            // Absent = 0.0, no change to earnedWage
          }
        }
      } catch (e) {
        print("Error fetching weekly attendance: $e");
      }
    }

    // 2. Fetch payments for the current week
    try {
      QuerySnapshot paymentSnapshot = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects') // projects subcollection
          .doc(widget.projectId) // Specific project document
          .collection('workers')
          .doc(widget.workerId)
          .collection('payments_history')
          .where('date', isGreaterThanOrEqualTo: startOfWeek)
          .where('date', isLessThanOrEqualTo: endOfWeek)
          .get();

      for (var doc in paymentSnapshot.docs) {
        var paymentData = doc.data() as Map<String, dynamic>;
        double amount = paymentData['amount']?.toDouble() ?? 0.0;
        String type = paymentData['type'] ?? '';

        if (type == 'Paid') {
          weeklyPaid += amount;
        } else if (type == 'Advance') {
          weeklyAdvance += amount;
        }
      }
    } catch (e) {
      print("Error fetching weekly payments: $e");
    }

    // Calculate net balance
    double netBalance = earnedWage - (weeklyPaid + weeklyAdvance);

    if (mounted) {
      setState(() {
        _currentWeekSummary = {
          'earned': earnedWage,
          'paid': weeklyPaid,
          'advance': weeklyAdvance,
          'netBalance': netBalance,
        };
        _currentWeekStartDate = startOfWeek;
        _currentWeekEndDate = endOfWeek;
      });
    }
  }

  Future<void> _deleteWorkerAttendance(String workerId, String attendanceDateId, String projectId) async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackBar('You must be logged in to delete this attendance.');
      return;
    }

    bool confirmDelete = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Attendance Deletion'),
          content: const Text('Are you sure you want to delete this specific attendance entry?'),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel', style: TextStyle(color: Colors.blueGrey)),
              onPressed: () {
                Navigator.of(context).pop(false);
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
              onPressed: () {
                Navigator.of(context).pop(true);
              },
            ),
          ],
        );
      },
    ) ?? false;

    if (!confirmDelete) return;

    try {
      await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects') // projects subcollection
          .doc(projectId) // Specific project document
          .collection('workers')
          .doc(workerId)
          .collection('attendance')
          .doc(attendanceDateId)
          .delete();
      if (mounted) {
        _showSnackBar('Attendance entry deleted successfully!');
        _calculateWeeklySummary(); // Recalculate after deletion
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showSnackBar('Failed to delete attendance: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('An unexpected error occurred: ${e.toString()}');
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    User? currentUser = _auth.currentUser;

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Worker Detail')),
        body: const Center(child: Text('Please log in to view worker details.')),
      );
    }

    String workerName = widget.workerData['name'] ?? 'Worker';
    String workerRole = widget.workerData['role'] ?? 'N/A';
    String workerContact = widget.workerData['contact'] ?? 'N/A';
    String joiningDate = 'N/A';
    if (widget.workerData['joiningDate'] != null) {
      if (widget.workerData['joiningDate'] is Timestamp) {
        joiningDate = DateFormat('MMM dd, yyyy').format(widget.workerData['joiningDate'].toDate());
      } else if (widget.workerData['joiningDate'] is String) {
        try {
          joiningDate = DateFormat('MMM dd, yyyy').format(DateTime.parse(widget.workerData['joiningDate']));
        } catch (e) {
          joiningDate = widget.workerData['joiningDate'];
        }
      }
    }

    double dailyWage = widget.workerData['dailyWage']?.toDouble() ?? 0.0;
    bool isWeeklySalary = widget.workerData['isWeeklySalary'] ?? false;
    double weeklySalaryAmount = widget.workerData['weeklySalaryAmount']?.toDouble() ?? 0.0;
    double halfDayMultiplier = widget.workerData['halfDayMultiplier']?.toDouble() ?? 0.5;
    double overtimeRate = widget.workerData['overtimeRate']?.toDouble() ?? 1.5;
    String weeklyStartDay = widget.workerData['weeklyStartDay'] ?? 'Monday';


    return Scaffold(
      appBar: AppBar(
        title: Text(workerName),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.lightBlueAccent,
          tabs: const [
            Tab(text: 'Financials', icon: Icon(Icons.currency_rupee)),
            Tab(text: 'Attendance', icon: Icon(Icons.calendar_today)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => EditWorkerScreen(
                    workerId: widget.workerId,
                    initialData: widget.workerData,
                    projectId: widget.projectId, // projectId पास करें
                  ),
                ),
              ).then((_) {
                // Refresh summary after worker data is edited (e.g., wage structure)
                _calculateWeeklySummary();
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.currency_rupee, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => RecordWorkerPaymentScreen(
                    workerId: widget.workerId,
                    workerName: workerName,
                    projectId: widget.projectId, // projectId पास करें
                  ),
                ),
              ).then((_) {
                // Refresh summary after payment is recorded
                _calculateWeeklySummary();
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.check_circle_outline, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => MarkAttendanceScreen(
                    workerId: widget.workerId,
                    workerName: workerName,
                    projectId: widget.projectId, // projectId पास करें
                  ),
                ),
              ).then((_) {
                // Refresh summary after attendance is marked
                _calculateWeeklySummary();
              });
            },
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          StreamBuilder<QuerySnapshot>(
            stream: _firestore
                .collection('users')
                .doc(currentUser.uid)
                .collection('projects') // projects subcollection
                .doc(widget.projectId) // Specific project document
                .collection('workers')
                .doc(widget.workerId)
                .collection('payments_history')
                .orderBy('date', descending: true)
                .snapshots(),
            builder: (context, paymentSnapshot) {
              if (paymentSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (paymentSnapshot.hasError) {
                return Center(child: Text('Error loading payments: ${paymentSnapshot.error}'));
              }

              double totalPaid = 0;
              double totalAdvance = 0;
              double totalDue = 0;

              Map<String, List<DocumentSnapshot>> groupedPayments = {};
              if (paymentSnapshot.hasData) {
                for (var doc in paymentSnapshot.data!.docs) {
                  var paymentData = doc.data() as Map<String, dynamic>;
                  double amount = paymentData['amount']?.toDouble() ?? 0.0;
                  String type = paymentData['type'] ?? '';

                  if (type == 'Paid') {
                    totalPaid += amount;
                  } else if (type == 'Advance') {
                    totalAdvance += amount;
                  } else if (type == 'Due') {
                    totalDue += amount;
                  }

                  DateTime entryDate = (paymentData['date'] as Timestamp).toDate();
                  String formattedDate = DateFormat('yyyy-MM-dd').format(entryDate);
                  if (!groupedPayments.containsKey(formattedDate)) {
                    groupedPayments[formattedDate] = [];
                  }
                  groupedPayments[formattedDate]!.add(doc);
                }
              }

              List<String> sortedDates = groupedPayments.keys.toList()
                ..sort((a, b) => b.compareTo(a));

              return ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  Card(
                    elevation: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Worker Details',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                          ),
                          const Divider(),
                          _buildDetailRow(Icons.person, 'Name', workerName),
                          _buildDetailRow(Icons.work, 'Role', workerRole),
                          _buildDetailRow(Icons.phone, 'Contact', workerContact),
                          _buildDetailRow(Icons.calendar_month, 'Joining Date', joiningDate),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Card(
                    elevation: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Wage Structure',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                          ),
                          const Divider(),
                          _buildDetailRow(Icons.money, 'Daily Wage', '₹${NumberFormat('#,##0.00').format(dailyWage)}'),
                          _buildDetailRow(Icons.date_range, 'Week Starts On', weeklyStartDay),
                          if (isWeeklySalary)
                            _buildDetailRow(Icons.money_off, 'Fixed Weekly Salary', '₹${NumberFormat('#,##0.00').format(weeklySalaryAmount)}')
                          else
                            Column(
                              children: [
                                _buildDetailRow(Icons.timer, 'Half Day Multiplier', halfDayMultiplier.toString()),
                                _buildDetailRow(Icons.hourglass_bottom, 'Overtime Rate', overtimeRate.toString()),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Card(
                    elevation: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Financial Overview',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                          ),
                          const Divider(),
                          _buildSummaryRow('Total Paid', totalPaid, Colors.green.shade700),
                          _buildSummaryRow('Total Advance', totalAdvance, Colors.orange.shade700),
                          _buildSummaryRow('Total Due', totalDue, Colors.red.shade700),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Weekly Balance Section
                  Card(
                    elevation: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Weekly Balance',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                          ),
                          const Divider(),
                          if (_currentWeekStartDate != null && _currentWeekEndDate != null)
                            Text(
                              'Week: ${DateFormat('MMM dd').format(_currentWeekStartDate!)} - ${DateFormat('MMM dd, yyyy').format(_currentWeekEndDate!)}',
                              style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor),
                            ),
                          const SizedBox(height: 8),
                          _buildSummaryRow('Earned Wage', _currentWeekSummary['earned'] ?? 0.0, Colors.black),
                          _buildSummaryRow('Paid this Week', _currentWeekSummary['paid'] ?? 0.0, Colors.green.shade700),
                          _buildSummaryRow('Advance this Week', _currentWeekSummary['advance'] ?? 0.0, Colors.orange.shade700),
                          const Divider(),
                          _buildSummaryRow(
                            'Net Weekly Balance',
                            _currentWeekSummary['netBalance'] ?? 0.0,
                            (_currentWeekSummary['netBalance'] ?? 0.0) >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Payment History',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                  ),
                  const SizedBox(height: 10),
                  if (!paymentSnapshot.hasData || paymentSnapshot.data!.docs.isEmpty)
                    const Center(child: Text('No payment history recorded yet.', style: TextStyle(fontStyle: FontStyle.italic))),
                  ...sortedDates.map((date) {
                    List<DocumentSnapshot> entriesForDate = groupedPayments[date]!;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8.0),
                          child: Text(
                            _getFormattedDateHeader(date),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).primaryColor,
                            ),
                          ),
                        ),
                        ...entriesForDate.map((doc) {
                          var payment = doc.data() as Map<String, dynamic>;
                          String paymentId = doc.id;
                          String amount = NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(payment['amount']?.toDouble() ?? 0.0);
                          String type = payment['type'] ?? 'N/A';
                          String notes = payment['notes'] ?? '';
                          String description = payment['description'] ?? '';
                          String time = DateFormat('hh:mm a').format((payment['date'] as Timestamp).toDate());

                          Color color;
                          IconData icon;
                          if (type == 'Paid') {
                            color = Colors.green.shade700;
                            icon = Icons.check_circle;
                          } else if (type == 'Advance') {
                            color = Colors.orange.shade700;
                            icon = Icons.fast_forward;
                          } else {
                            color = Colors.red.shade700;
                            icon = Icons.cancel;
                          }

                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4.0),
                            elevation: 2,
                            child: ListTile(
                              leading: Icon(icon, color: color),
                              title: Text(
                                '$type: $amount',
                                style: TextStyle(fontWeight: FontWeight.bold, color: color),
                              ),
                              subtitle: Text(
                                '${description.isNotEmpty ? '$description\n' : ''}Notes: ${notes.isNotEmpty ? notes : 'N/A'}\nTime: $time',
                                style: TextStyle(color: Theme.of(context).primaryColor.withOpacity(0.7)),
                              ),
                              isThreeLine: true,
                              trailing: PopupMenuButton<String>(
                                onSelected: (String result) async {
                                  if (result == 'edit_payment') {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) => EditWorkerPaymentScreen(
                                          workerId: widget.workerId,
                                          paymentId: paymentId,
                                          initialData: payment,
                                          projectId: widget.projectId, // projectId पास करें
                                        ),
                                      ),
                                    ).then((_) {
                                      _calculateWeeklySummary(); // Recalculate after payment edit
                                    });
                                  } else if (result == 'delete_payment') {
                                    await _deleteWorkerPayment(widget.workerId, paymentId, widget.projectId); // projectId पास करें
                                    _calculateWeeklySummary(); // Recalculate after payment delete
                                  }
                                },
                                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                  const PopupMenuItem<String>(
                                    value: 'edit_payment',
                                    child: ListTile(
                                      leading: Icon(Icons.edit),
                                      title: Text('Edit Payment'),
                                    ),
                                  ),
                                  const PopupMenuItem<String>(
                                    value: 'delete_payment',
                                    child: ListTile(
                                      leading: Icon(Icons.delete, color: Colors.redAccent),
                                      title: Text('Delete Payment', style: TextStyle(color: Colors.redAccent)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ],
                    );
                  }).toList(),
                ],
              );
            },
          ),
          StreamBuilder<QuerySnapshot>(
            stream: _firestore
                .collection('users')
                .doc(currentUser.uid)
                .collection('projects') // projects subcollection
                .doc(widget.projectId) // Specific project document
                .collection('workers')
                .doc(widget.workerId)
                .collection('attendance')
                .orderBy('date', descending: true)
                .snapshots(),
            builder: (context, attendanceSnapshot) {
              if (attendanceSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (attendanceSnapshot.hasError) {
                return Center(child: Text('Error loading attendance: ${attendanceSnapshot.error}'));
              }
              if (!attendanceSnapshot.hasData || attendanceSnapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.event_note,
                        size: 80,
                        color: Theme.of(context).primaryColor.withOpacity(0.4),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No attendance recorded yet.',
                        style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You can mark attendance from the "Mark Attendance" button above.',
                        style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor.withOpacity(0.6)),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              }

              Map<String, List<DocumentSnapshot>> groupedAttendance = {};
              for (var doc in attendanceSnapshot.data!.docs) {
                var attData = doc.data() as Map<String, dynamic>;
                DateTime attDate = (attData['date'] as Timestamp).toDate();
                String monthYear = DateFormat('MMMM yyyy').format(attDate);
                if (!groupedAttendance.containsKey(monthYear)) {
                  groupedAttendance[monthYear] = [];
                }
                groupedAttendance[monthYear]!.add(doc);
              }

              List<String> sortedMonthYears = groupedAttendance.keys.toList()
                ..sort((a, b) {
                  DateTime dateA = DateFormat('MMMM yyyy').parse(a);
                  DateTime dateB = DateFormat('MMMM yyyy').parse(b);
                  return dateB.compareTo(dateA);
                });

              return ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  Text(
                    'Attendance History for $workerName',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                  ),
                  const SizedBox(height: 10),
                  ...sortedMonthYears.map((monthYear) {
                    List<DocumentSnapshot> attendanceForMonth = groupedAttendance[monthYear]!;
                    attendanceForMonth.sort((a, b) => (b['date'] as Timestamp).toDate().compareTo((a['date'] as Timestamp).toDate()));

                    int presentCount = 0;
                    int absentCount = 0;
                    int halfDayCount = 0;
                    int overtimeCount = 0;

                    for (var attDoc in attendanceForMonth) {
                      String status = (attDoc.data() as Map<String, dynamic>)['status'] ?? '';
                      if (status == 'Present') presentCount++;
                      if (status == 'Absent') absentCount++;
                      if (status == 'Half Day') halfDayCount++;
                      if (status == 'Overtime') overtimeCount++;
                    }

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 8.0),
                      elevation: 4,
                      child: ExpansionTile(
                        title: Text(
                          monthYear,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Wrap(
                            spacing: 12.0,
                            runSpacing: 4.0,
                            children: [
                              Text('P: $presentCount', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w500)),
                              Text('A: $absentCount', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w500)),
                              Text('H: $halfDayCount', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.w500)),
                              Text('OT: $overtimeCount', style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                        children: attendanceForMonth.map((doc) {
                          var att = doc.data() as Map<String, dynamic>;
                          String attendanceDateId = DateFormat('yyyy-MM-dd').format((att['date'] as Timestamp).toDate());
                          String attDate = DateFormat('MMM dd, yyyy').format((att['date'] as Timestamp).toDate());
                          String status = att['status'] ?? 'N/A';
                          String notes = att['notes'] ?? '';

                          Color statusColor;
                          IconData statusIcon;
                          switch (status) {
                            case 'Present':
                              statusColor = Colors.green.shade600;
                              statusIcon = Icons.check_circle_outline;
                              break;
                            case 'Absent':
                              statusColor = Colors.red.shade600;
                              statusIcon = Icons.cancel_outlined;
                              break;
                            case 'Half Day':
                              statusColor = Colors.orange.shade600;
                              statusIcon = Icons.access_time;
                              break;
                            case 'Overtime':
                              statusColor = Colors.blue.shade600;
                              statusIcon = Icons.access_time_filled;
                              break;
                            default:
                              statusColor = Colors.grey;
                              statusIcon = Icons.help_outline;
                          }

                          return ListTile(
                            leading: Icon(statusIcon, color: statusColor),
                            title: Text('$attDate: $status', style: TextStyle(fontWeight: FontWeight.bold, color: statusColor)),
                            subtitle: notes.isNotEmpty ? Text('Notes: $notes') : null,
                            trailing: PopupMenuButton<String>(
                              onSelected: (String result) async {
                                if (result == 'edit_attendance') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => EditAttendanceScreen(
                                        workerId: widget.workerId,
                                        attendanceDateId: attendanceDateId,
                                        initialData: att,
                                        projectId: widget.projectId, // projectId पास करें
                                      ),
                                    ),
                                  ).then((_) {
                                    _calculateWeeklySummary(); // Recalculate after attendance edit
                                  });
                                } else if (result == 'delete_attendance') {
                                  await _deleteWorkerAttendance(widget.workerId, attendanceDateId, widget.projectId); // projectId पास करें
                                }
                              },
                              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                const PopupMenuItem<String>(
                                  value: 'edit_attendance',
                                  child: ListTile(
                                    leading: Icon(Icons.edit),
                                    title: Text('Edit Attendance'),
                                  ),
                                ),
                                const PopupMenuItem<String>(
                                  value: 'delete_attendance',
                                  child: ListTile(
                                    leading: Icon(Icons.delete, color: Colors.redAccent),
                                    title: Text('Delete Attendance', style: TextStyle(color: Colors.redAccent)),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  }).toList(),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).primaryColor),
          const SizedBox(width: 10),
          Text(
            '$label: ',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Theme.of(context).primaryColorDark),
          ),
          Flexible(
            child: Text(
              value,
              style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String title, double amount, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
          ),
          Text(
            NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(amount),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteWorkerPayment(String workerId, String paymentId, String projectId) async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackBar('You must be logged in to delete this payment.');
      return;
    }

    bool confirmDelete = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Payment Deletion'),
          content: const Text('Are you sure you want to delete this specific payment entry?'),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel', style: TextStyle(color: Colors.blueGrey)),
              onPressed: () {
                Navigator.of(context).pop(false);
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
              onPressed: () {
                Navigator.of(context).pop(true);
              },
            ),
          ],
        );
      },
    ) ?? false;

    if (!confirmDelete) return;

    try {
      await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects') // projects subcollection
          .doc(projectId) // Specific project document
          .collection('workers')
          .doc(workerId)
          .collection('payments_history')
          .doc(paymentId)
          .delete();
      if (mounted) {
        _showSnackBar('Worker payment entry deleted successfully!');
        _calculateWeeklySummary(); // Recalculate after deletion
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showSnackBar('Failed to delete worker payment: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('An unexpected error occurred: ${e.toString()}');
      }
    }
  }
}

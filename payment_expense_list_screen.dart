import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'add_payment_expense_screen.dart'; // Import the new add screen
import 'edit_payment_expense_screen.dart'; // Import the new edit screen

class PaymentExpenseListScreen extends StatefulWidget {
  final String projectId; // Add projectId here
  const PaymentExpenseListScreen({super.key, required this.projectId}); // Constructor update

  @override
  State<PaymentExpenseListScreen> createState() => _PaymentExpenseListScreenState();
}

class _PaymentExpenseListScreenState extends State<PaymentExpenseListScreen> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this); // Two tabs: Transactions and Summary
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Function to delete a payment/expense entry
  Future<void> _deleteEntry(String entryId) async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackBar('You must be logged in to delete an entry.');
      return;
    }

    bool confirmDelete = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Deletion'),
          content: const Text('Are you sure you want to delete this entry? This action cannot be undone.'),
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
          .collection('projects')
          .doc(widget.projectId) // Use projectId
          .collection('payments_expenses')
          .doc(entryId)
          .delete();
      if (mounted) {
        _showSnackBar('Entry deleted successfully!');
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showSnackBar('Failed to delete entry: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('An unexpected error occurred: ${e.toString()}');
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
    User? currentUser = _auth.currentUser;

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Payments & Expenses')),
        body: const Center(child: Text('Please log in to view transactions.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payments & Expenses'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.lightBlueAccent,
          tabs: const [
            Tab(text: 'Transactions', icon: Icon(Icons.list)),
            Tab(text: 'Summary', icon: Icon(Icons.analytics)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => AddPaymentExpenseScreen(projectId: widget.projectId), // Pass projectId
                ),
              );
            },
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: All Transactions List
          StreamBuilder<QuerySnapshot>(
            stream: _firestore
                .collection('users')
                .doc(currentUser.uid)
                .collection('projects')
                .doc(widget.projectId) // Use projectId
                .collection('payments_expenses')
                .orderBy('date', descending: true) // Sort by date for grouping
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 80,
                        color: Theme.of(context).primaryColor.withOpacity(0.4),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No transactions recorded yet.',
                        style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap the + button to add your first entry!',
                        style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor.withOpacity(0.6)),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              }

              // Group entries by date
              Map<String, List<DocumentSnapshot>> groupedEntries = {};
              for (var doc in snapshot.data!.docs) {
                DateTime entryDate = (doc['date'] as Timestamp).toDate();
                String formattedDate = DateFormat('yyyy-MM-dd').format(entryDate); // Group by YYYY-MM-DD
                if (!groupedEntries.containsKey(formattedDate)) {
                  groupedEntries[formattedDate] = [];
                }
                groupedEntries[formattedDate]!.add(doc);
              }

              // Sort dates in descending order (newest first)
              List<String> sortedDates = groupedEntries.keys.toList()
                ..sort((a, b) => b.compareTo(a));

              return ListView.builder(
                padding: const EdgeInsets.all(8.0),
                itemCount: sortedDates.length,
                itemBuilder: (context, dateIndex) {
                  String date = sortedDates[dateIndex];
                  List<DocumentSnapshot> entriesForDate = groupedEntries[date]!;

                  double dailyIncome = 0;
                  double dailyWorkerPayment = 0;
                  double dailyOtherExpense = 0;

                  for (var entryDoc in entriesForDate) {
                    var entryData = entryDoc.data() as Map<String, dynamic>;
                    double amount = entryData['amount']?.toDouble() ?? 0.0;
                    String type = entryData['type'] ?? '';

                    if (type == 'Income') {
                      dailyIncome += amount;
                    } else if (type == 'Worker Payment') {
                      dailyWorkerPayment += amount;
                    } else if (type == 'Other Expense') {
                      dailyOtherExpense += amount;
                    }
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 12.0),
                        child: Text(
                          _getFormattedDateHeader(date), // Custom date header (Today, Yesterday, Date)
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).primaryColorDark,
                          ),
                        ),
                      ),
                      // Daily Summary for the grouped date
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                        child: Wrap(
                          spacing: 12.0, // horizontal spacing
                          runSpacing: 4.0, // vertical spacing for wrapped items
                          children: [
                            Text(
                              'Income: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(dailyIncome)}',
                              style: TextStyle(fontSize: 14, color: Colors.green.shade700, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Worker Pay: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(dailyWorkerPayment)}',
                              style: TextStyle(fontSize: 14, color: Colors.orange.shade700, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Other Exp: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(dailyOtherExpense)}',
                              style: TextStyle(fontSize: 14, color: Colors.red.shade700, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      ...entriesForDate.map((doc) {
                        var entry = doc.data() as Map<String, dynamic>;
                        var entryId = doc.id;

                        String transactionTime = DateFormat('hh:mm a').format((entry['date'] as Timestamp).toDate()); // Time of transaction

                        Color amountColor = Colors.grey.shade700;
                        IconData typeIcon = Icons.info_outline;

                        if (entry['type'] == 'Income') {
                          amountColor = Colors.green.shade700;
                          typeIcon = Icons.arrow_circle_up;
                        } else if (entry['type'] == 'Worker Payment') {
                          amountColor = Colors.orange.shade700;
                          typeIcon = Icons.payments;
                        } else if (entry['type'] == 'Other Expense') {
                          amountColor = Colors.red.shade700;
                          typeIcon = Icons.arrow_circle_down;
                        }

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
                          elevation: 3.0,
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        entry['description'] ?? 'No Description',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context).primaryColorDark,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    // Popup menu for edit/delete actions
                                    PopupMenuButton<String>(
                                      onSelected: (String result) {
                                        if (result == 'edit') {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (context) => EditPaymentExpenseScreen(
                                                entryId: entryId,
                                                initialData: entry,
                                                projectId: widget.projectId, // Pass projectId
                                              ),
                                            ),
                                          );
                                        } else if (result == 'delete') {
                                          _deleteEntry(entryId);
                                        }
                                      },
                                      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                        const PopupMenuItem<String>(
                                          value: 'edit',
                                          child: ListTile(
                                            leading: Icon(Icons.edit),
                                            title: Text('Edit'),
                                          ),
                                        ),
                                        const PopupMenuItem<String>(
                                          value: 'delete',
                                          child: ListTile(
                                            leading: Icon(Icons.delete, color: Colors.redAccent),
                                            title: Text('Delete', style: TextStyle(color: Colors.redAccent)),
                                          ),
                                        ),
                                      ],
                                      icon: Icon(Icons.more_vert, color: Theme.of(context).primaryColor),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Icon(typeIcon, size: 18, color: amountColor),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${entry['type'] ?? 'N/A'}: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(entry['amount']?.toDouble() ?? 0.0)}',
                                      style: TextStyle(fontSize: 15, color: amountColor, fontWeight: FontWeight.bold),
                                    ),
                                    const Spacer(),
                                    Text(
                                      transactionTime,
                                      style: TextStyle(fontSize: 14, color: Theme.of(context).primaryColor.withOpacity(0.7)),
                                    ),
                                  ],
                                ),
                                if (entry['notes'] != null && entry['notes'].isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6.0),
                                    child: Text(
                                      'Notes: ${entry['notes']}',
                                      style: TextStyle(fontSize: 13, color: Theme.of(context).primaryColor.withOpacity(0.6)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                      const SizedBox(height: 16), // Spacing between date groups
                    ],
                  );
                },
              );
            },
          ),

          // Tab 2: Summary View (Overall, Monthly, Yearly)
          StreamBuilder<QuerySnapshot>(
            stream: _firestore
                .collection('users')
                .doc(currentUser.uid)
                .collection('projects')
                .doc(widget.projectId) // Use projectId
                .collection('payments_expenses')
                .snapshots(), // Get all entries for summary
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.analytics_outlined,
                        size: 80,
                        color: Theme.of(context).primaryColor.withOpacity(0.4),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No data to summarize yet.',
                        style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                      ),
                    ],
                  ),
                );
              }

              // Initialize summary variables
              double totalIncome = 0;
              double totalWorkerPayments = 0;
              double totalOtherExpenses = 0;

              Map<String, double> monthlyIncome = {};
              Map<String, double> monthlyWorkerPayments = {};
              Map<String, double> monthlyOtherExpenses = {};

              Map<String, double> yearlyIncome = {};
              Map<String, double> yearlyWorkerPayments = {};
              Map<String, double> yearlyOtherExpenses = {};

              for (var doc in snapshot.data!.docs) {
                var entry = doc.data() as Map<String, dynamic>;
                double amount = entry['amount']?.toDouble() ?? 0.0;
                String type = entry['type'] ?? '';
                DateTime entryDate = (entry['date'] as Timestamp).toDate();

                String monthKey = DateFormat('yyyy-MM').format(entryDate); // e.g., "2023-10"
                String yearKey = DateFormat('yyyy').format(entryDate); // e.g., "2023"

                // Aggregate for Overall Summary
                if (type == 'Income') {
                  totalIncome += amount;
                } else if (type == 'Worker Payment') {
                  totalWorkerPayments += amount;
                } else if (type == 'Other Expense') {
                  totalOtherExpenses += amount;
                }

                // Aggregate for Monthly Summary
                if (type == 'Income') {
                  monthlyIncome.update(monthKey, (value) => value + amount, ifAbsent: () => amount);
                } else if (type == 'Worker Payment') {
                  monthlyWorkerPayments.update(monthKey, (value) => value + amount, ifAbsent: () => amount);
                } else if (type == 'Other Expense') {
                  monthlyOtherExpenses.update(monthKey, (value) => value + amount, ifAbsent: () => amount);
                }

                // Aggregate for Yearly Summary
                if (type == 'Income') {
                  yearlyIncome.update(yearKey, (value) => value + amount, ifAbsent: () => amount);
                } else if (type == 'Worker Payment') {
                  yearlyWorkerPayments.update(yearKey, (value) => value + amount, ifAbsent: () => amount);
                } else if (type == 'Other Expense') {
                  yearlyOtherExpenses.update(yearKey, (value) => value + amount, ifAbsent: () => amount);
                }
              }

              double netBalance = totalIncome - (totalWorkerPayments + totalOtherExpenses);
              Color netBalanceColor = netBalance >= 0 ? Colors.green.shade700 : Colors.red.shade700;

              // Get all unique month keys and sort them (newest first)
              List<String> sortedMonthlyKeys = monthlyIncome.keys.toList()
                ..addAll(monthlyWorkerPayments.keys)
                ..addAll(monthlyOtherExpenses.keys);
              sortedMonthlyKeys = sortedMonthlyKeys.toSet().toList()..sort((a, b) => b.compareTo(a));

              // Get all unique year keys and sort them (newest first)
              List<String> sortedYearlyKeys = yearlyIncome.keys.toList()
                ..addAll(yearlyWorkerPayments.keys)
                ..addAll(yearlyOtherExpenses.keys);
              sortedYearlyKeys = sortedYearlyKeys.toSet().toList()..sort((a, b) => b.compareTo(a));

              return SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    // Overall Summary Card
                    Card(
                      elevation: 8,
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          children: [
                            Text(
                              'Overall Summary',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).primaryColorDark,
                              ),
                            ),
                            const Divider(height: 30, thickness: 1),
                            _buildSummaryRow('Total Income:', totalIncome, Colors.green.shade700),
                            _buildSummaryRow('Total Worker Payments:', totalWorkerPayments, Colors.orange.shade700),
                            _buildSummaryRow('Total Other Expenses:', totalOtherExpenses, Colors.red.shade700),
                            const Divider(height: 30, thickness: 1),
                            _buildSummaryRow('Net Balance:', netBalance, netBalanceColor),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Monthly Summary Section
                    Text(
                      'Monthly Summary',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                    ),
                    const SizedBox(height: 15),
                    ...sortedMonthlyKeys.map((monthKey) {
                      double income = monthlyIncome[monthKey] ?? 0.0;
                      double workerPay = monthlyWorkerPayments[monthKey] ?? 0.0;
                      double otherExp = monthlyOtherExpenses[monthKey] ?? 0.0;
                      double monthNet = income - (workerPay + otherExp);
                      Color monthNetColor = monthNet >= 0 ? Colors.green.shade600 : Colors.red.shade600;

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 8.0),
                        elevation: 4,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat('MMMM yyyy').format(DateTime.parse('$monthKey-01')), // Format YYYY-MM to Month YYYY
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                              ),
                              const Divider(height: 15, thickness: 0.5),
                              _buildSummaryRow('Income:', income, Colors.green.shade700, fontSize: 16),
                              _buildSummaryRow('Worker Payments:', workerPay, Colors.orange.shade700, fontSize: 16),
                              _buildSummaryRow('Other Expenses:', otherExp, Colors.red.shade700, fontSize: 16),
                              const Divider(height: 15, thickness: 0.5),
                              _buildSummaryRow('Net:', monthNet, monthNetColor, fontSize: 16, isBold: true),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                    const SizedBox(height: 30),

                    // Yearly Summary Section
                    Text(
                      'Yearly Summary',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                    ),
                    const SizedBox(height: 15),
                    ...sortedYearlyKeys.map((yearKey) {
                      double income = yearlyIncome[yearKey] ?? 0.0;
                      double workerPay = yearlyWorkerPayments[yearKey] ?? 0.0;
                      double otherExp = yearlyOtherExpenses[yearKey] ?? 0.0;
                      double yearNet = income - (workerPay + otherExp);
                      Color yearNetColor = yearNet >= 0 ? Colors.green.shade600 : Colors.red.shade600;

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 8.0),
                        elevation: 4,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                yearKey, // Year as a string
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                              ),
                              const Divider(height: 15, thickness: 0.5),
                              _buildSummaryRow('Income:', income, Colors.green.shade700, fontSize: 16),
                              _buildSummaryRow('Worker Payments:', workerPay, Colors.orange.shade700, fontSize: 16),
                              _buildSummaryRow('Other Expenses:', otherExp, Colors.red.shade700, fontSize: 16),
                              const Divider(height: 15, thickness: 0.5),
                              _buildSummaryRow('Net:', yearNet, yearNetColor, fontSize: 16, isBold: true),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // Helper method for summary rows with optional font size and bold
  Widget _buildSummaryRow(String title, double amount, Color color, {double fontSize = 18, bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: fontSize, color: Theme.of(context).primaryColorDark),
          ),
          Text(
            NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(amount),
            style: TextStyle(fontSize: fontSize, fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: color),
          ),
        ],
      ),
    );
  }

  // Helper to format date headers (e.g., "Today", "Yesterday", "MMM dd, yyyy")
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
}

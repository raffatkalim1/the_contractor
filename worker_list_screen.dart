import 'package:flutter/material.dart'; // .h ki jagah .dart
import 'package:cloud_firestore/cloud_firestore.dart'; // .h ki jagah .dart
import 'package:firebase_auth/firebase_auth.dart'; // .h ki jagah .dart
import 'package:intl/intl.dart'; // .h ki jagah .dart
import 'add_worker_screen.dart'; // Add worker screen
import 'edit_worker_screen.dart'; // Edit worker screen
import 'worker_detail_screen.dart'; // Worker Detail screen ko import karein
import 'record_worker_payment_screen.dart'; // Naya payment screen import karein
import '../providers/project_provider.dart'; // Import ProjectProvider
import 'package:provider/provider.dart'; // Provider package import karein

class WorkerListScreen extends StatefulWidget {
  final String projectId; // Add projectId here
  const WorkerListScreen({super.key, required this.projectId}); // Constructor update

  @override
  State<WorkerListScreen> createState() => _WorkerListScreenState();
}

class _WorkerListScreenState extends State<WorkerListScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Worker ko delete karne ka function
  Future<void> _deleteWorker(String workerId) async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackBar('You must be logged in to delete a worker.');
      return;
    }

    // Confirmation dialog
    bool confirmDelete = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Deletion'),
          content: const Text('Are you sure you want to delete this worker? This action cannot be undone.'),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel', style: TextStyle(color: Colors.blueGrey)),
              onPressed: () {
                Navigator.of(context).pop(false); // User cancelled
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
              onPressed: () {
                Navigator.of(context).pop(true); // User confirmed
              },
            ),
          ],
        );
      },
    ) ?? false;

    if (!confirmDelete) return;

    try {
      // Worker document ko delete karein
      await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(widget.projectId) // Use projectId here
          .collection('workers')
          .doc(workerId)
          .delete();

      // Worker ki payments_history sub-collection ko bhi delete karein
      _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(widget.projectId) // Use projectId here
          .collection('workers')
          .doc(workerId)
          .collection('payments_history')
          .get()
          .then((snapshot) {
            for (DocumentSnapshot doc in snapshot.docs) {
              doc.reference.delete();
            }
          });

      if (mounted) {
        _showSnackBar('Worker and their payment history deleted successfully!');
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showSnackBar('Failed to delete worker: ${e.message}');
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
        appBar: AppBar(title: const Text('Workers')),
        body: const Center(child: Text('Please log in to view workers.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workers List'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => AddWorkerScreen(projectId: widget.projectId), // Pass projectId
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('users')
            .doc(currentUser.uid)
            .collection('projects') // projects collection use karein
            .doc(widget.projectId) // specific projectId use karein
            .collection('workers')
            .orderBy('addedAt', descending: true)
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
                    Icons.people_outline,
                    size: 80,
                    color: Theme.of(context).primaryColor.withOpacity(0.4),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No workers added yet.',
                    style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the + button to add your first worker!',
                    style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor.withOpacity(0.6)),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              var worker = doc.data() as Map<String, dynamic>;
              var workerId = doc.id;

              String joiningDate = 'N/A';
              if (worker['joiningDate'] != null) {
                if (worker['joiningDate'] is Timestamp) {
                  joiningDate = DateFormat('MMM dd, yyyy').format(worker['joiningDate'].toDate());
                } else if (worker['joiningDate'] is String) {
                  try {
                    joiningDate = DateFormat('MMM dd, yyyy').format(DateTime.parse(worker['joiningDate']));
                  } catch (e) {
                    joiningDate = worker['joiningDate'];
                  }
                }
              }

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8.0),
                child: InkWell( // InkWell se tap effect milega
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => WorkerDetailScreen(
                          workerId: workerId,
                          workerData: worker,
                          projectId: widget.projectId,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                worker['name'] ?? 'N/A',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).primaryColorDark,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (String result) {
                                if (result == 'edit') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => EditWorkerScreen(
                                        workerId: workerId,
                                        initialData: worker,
                                        projectId: widget.projectId, // Pass projectId
                                      ),
                                    ),
                                  );
                                } else if (result == 'delete') {
                                  _deleteWorker(workerId);
                                } else if (result == 'record_payment') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => RecordWorkerPaymentScreen(
                                        workerId: workerId,
                                        workerName: worker['name'] ?? 'Worker',
                                        projectId: widget.projectId, // Pass projectId
                                      ),
                                    ),
                                  );
                                }
                              },
                              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                const PopupMenuItem<String>(
                                  value: 'edit',
                                  child: ListTile(
                                    leading: Icon(Icons.edit),
                                    title: Text('Edit Worker'),
                                  ),
                                ),
                                const PopupMenuItem<String>(
                                  value: 'record_payment',
                                  child: ListTile(
                                    leading: Icon(Icons.currency_rupee),
                                    title: Text('Record Payment'),
                                  ),
                                ),
                                const PopupMenuItem<String>(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(Icons.delete, color: Colors.redAccent),
                                    title: Text('Delete Worker', style: TextStyle(color: Colors.redAccent)),
                                  ),
                                ),
                              ],
                              icon: Icon(Icons.more_vert, color: Theme.of(context).primaryColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Role: ${worker['role'] ?? 'N/A'}',
                          style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor),
                        ),
                        Text(
                          'Contact: ${worker['contact'] ?? 'N/A'}',
                          style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor),
                        ),
                        Text(
                          'Joining Date: $joiningDate',
                          style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor),
                        ),
                        const Divider(height: 20, thickness: 1),

                        StreamBuilder<QuerySnapshot>(
                          stream: _firestore
                              .collection('users')
                              .doc(currentUser.uid)
                              .collection('projects')
                              .doc(widget.projectId) // Use projectId here
                              .collection('workers')
                              .doc(workerId)
                              .collection('payments_history')
                              .snapshots(),
                          builder: (context, paymentSnapshot) {
                            if (paymentSnapshot.connectionState == ConnectionState.waiting) {
                              return const CircularProgressIndicator.adaptive();
                            }
                            if (paymentSnapshot.hasError) {
                              return Text('Error loading payments: ${paymentSnapshot.error}', style: const TextStyle(color: Colors.red));
                            }
                            if (!paymentSnapshot.hasData || paymentSnapshot.data!.docs.isEmpty) {
                              return const Text('No payment history yet.', style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic));
                            }

                            double totalPaid = 0;
                            double totalAdvance = 0;
                            double totalDue = 0;

                            for (var paymentDoc in paymentSnapshot.data!.docs) {
                              var paymentData = paymentDoc.data() as Map<String, dynamic>;
                              double amount = paymentData['amount']?.toDouble() ?? 0.0;
                              String type = paymentData['type'] ?? '';

                              if (type == 'Paid') {
                                totalPaid += amount;
                              } else if (type == 'Advance') {
                                totalAdvance += amount;
                              } else if (type == 'Due') {
                                totalDue += amount;
                              }
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Financial Summary:',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Paid: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(totalPaid)}',
                                      style: TextStyle(fontSize: 15, color: Colors.green.shade700, fontWeight: FontWeight.w500),
                                    ),
                                    Text(
                                      'Advance: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(totalAdvance)}',
                                      style: TextStyle(fontSize: 15, color: Colors.orange.shade700, fontWeight: FontWeight.w500),
                                    ),
                                    Text(
                                      'Due: ${NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(totalDue)}',
                                      style: TextStyle(fontSize: 15, color: Colors.red.shade700, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

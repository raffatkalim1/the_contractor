import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/project.dart';
import '../providers/project_provider.dart';
import 'add_project_screen.dart'; // AddProjectScreen को इंपोर्ट करें

class ProjectListScreen extends StatefulWidget {
  const ProjectListScreen({super.key});

  @override
  State<ProjectListScreen> createState() => _ProjectListScreenState();
}

class _ProjectListScreenState extends State<ProjectListScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _deleteProject(String projectId) async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackBar('You must be logged in to delete a project.');
      return;
    }

    bool confirmDelete = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Project Deletion'),
          content: const Text(
              'Are you sure you want to delete this project? All associated workers, payments, attendance, tasks, and materials will also be permanently deleted.'),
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
      // 1. Delete all subcollections (workers, payments, attendance, tasks, materials)
      // Note: Firestore does not automatically cascade delete subcollections.
      // You must delete them manually. This can be complex for very deep structures.
      // For simplicity here, we're deleting the top-level project document.
      // In a real-world app, for deep deletes, consider Cloud Functions.

      // Delete workers subcollection and its subcollections (payments_history, attendance)
      final workersSnapshot = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(projectId)
          .collection('workers')
          .get();
      for (var workerDoc in workersSnapshot.docs) {
        // Delete payments_history subcollection for each worker
        final paymentsSnapshot = await workerDoc.reference.collection('payments_history').get();
        for (var paymentDoc in paymentsSnapshot.docs) {
          await paymentDoc.reference.delete();
        }
        // Delete attendance subcollection for each worker
        final attendanceSnapshot = await workerDoc.reference.collection('attendance').get();
        for (var attendanceDoc in attendanceSnapshot.docs) {
          await attendanceDoc.reference.delete();
        }
        await workerDoc.reference.delete(); // Delete the worker document itself
      }

      // Delete payments_expenses subcollection
      final paymentsExpensesSnapshot = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(projectId)
          .collection('payments_expenses')
          .get();
      for (var doc in paymentsExpensesSnapshot.docs) {
        await doc.reference.delete();
      }

      // Delete tasks subcollection
      final tasksSnapshot = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(projectId)
          .collection('tasks')
          .get();
      for (var doc in tasksSnapshot.docs) {
        await doc.reference.delete();
      }

      // Delete materials subcollection
      final materialsSnapshot = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(projectId)
          .collection('materials')
          .get();
      for (var doc in materialsSnapshot.docs) {
        await doc.reference.delete();
      }

      // Finally, delete the project document itself
      await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(projectId)
          .delete();

      // If the deleted project was the currently selected one, clear it from provider
      final projectProvider = Provider.of<ProjectProvider>(context, listen: false);
      if (projectProvider.currentProjectId == projectId) {
        projectProvider.clearCurrentProject();
      }

      if (mounted) {
        _showSnackBar('Project and all its data deleted successfully!');
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showSnackBar('Failed to delete project: ${e.message}');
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
    final projectProvider = Provider.of<ProjectProvider>(context);

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Manage Projects')),
        body: const Center(child: Text('Please log in to manage projects.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Projects'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const AddProjectScreen(),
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
            .collection('projects')
            .orderBy('createdAt', descending: true)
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
                    Icons.folder_open,
                    size: 80,
                    color: Theme.of(context).primaryColor.withOpacity(0.4),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No projects added yet.',
                    style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the + button to add your first project!',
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
              var project = Project.fromFirestore(doc); // Project मॉडल का उपयोग करें
              bool isSelected = project.id == projectProvider.currentProjectId;

              return Card(
                color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.1) : null,
                margin: const EdgeInsets.symmetric(vertical: 8.0),
                elevation: 2,
                child: ListTile(
                  title: Text(
                    project.name,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: Theme.of(context).primaryColorDark,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (project.location != null && project.location!.isNotEmpty)
                        Text('Location: ${project.location}', style: TextStyle(color: Colors.grey[700])),
                      Text(
                        'Created: ${DateFormat('MMM dd, yyyy').format(project.createdAt.toDate())}',
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected)
                        Icon(Icons.check_circle, color: Theme.of(context).primaryColor),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.redAccent),
                        onPressed: () => _deleteProject(project.id),
                      ),
                    ],
                  ),
                  onTap: () {
                    // प्रोजेक्ट को चुनें और provider में सेट करें
                    projectProvider.setCurrentProject(project);
                    _showSnackBar('${project.name} selected!');
                    Navigator.of(context).pop(); // Go back to Home Screen
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

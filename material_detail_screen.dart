import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'record_material_purchase_screen.dart';
import 'record_material_consumption_screen.dart';

class MaterialDetailScreen extends StatefulWidget {
  final String projectId;
  final String materialId;
  final Map<String, dynamic> materialData;

  const MaterialDetailScreen({
    super.key,
    required this.projectId,
    required this.materialId,
    required this.materialData,
  });

  @override
  State<MaterialDetailScreen> createState() => _MaterialDetailScreenState();
}

class _MaterialDetailScreenState extends State<MaterialDetailScreen> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this); // Three tabs: Details, Purchase, Consumption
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

  Future<void> _deleteRecord(String collection, String recordId) async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackBar('You must be logged in to delete a record.');
      return;
    }

    bool? confirmDelete = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: const Text(
            'Confirm Deletion',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Are you sure you want to delete this record? This action cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.blueGrey, fontSize: 16),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              child: const Text(
                'Delete',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ],
        );
      },
    );

    if (confirmDelete == null || !confirmDelete) return;

    try {
      DocumentReference materialRef = _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(widget.projectId)
          .collection('materials')
          .doc(widget.materialId);

      // Fetch current material data before deleting record
      DocumentSnapshot materialDoc = await materialRef.get();
      double currentStock = (materialDoc.data() as Map<String, dynamic>)['currentStock']?.toDouble() ?? 0.0;

      // Get the quantity from the record to be deleted
      DocumentSnapshot recordDoc = await materialRef.collection(collection).doc(recordId).get();
      if (!recordDoc.exists) {
        _showSnackBar('Record not found.');
        return;
      }
      double quantity = (recordDoc.data() as Map<String, dynamic>)['quantity']?.toDouble() ?? 0.0;

      // Delete the record
      await materialRef.collection(collection).doc(recordId).delete();

      // Update stock
      if (collection == 'purchase_history') {
        currentStock -= quantity;
      } else if (collection == 'consumption_history') {
        currentStock += quantity;
      }

      await materialRef.update({'currentStock': currentStock, 'updatedAt': FieldValue.serverTimestamp()});

      if (mounted) {
        _showSnackBar('Record successfully deleted and stock updated!');
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showSnackBar('Failed to delete record: ${e.message}');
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
        appBar: AppBar(title: const Text('Material Details')),
        body: const Center(child: Text('Please log in to view material details.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.materialData['name'] ?? 'Material Details'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.lightBlueAccent,
          tabs: const [
            Tab(text: 'Details', icon: Icon(Icons.info_outline)),
            Tab(text: 'Purchases', icon: Icon(Icons.shopping_cart)),
            Tab(text: 'Consumption', icon: Icon(Icons.local_fire_department)), // Changed icon for consumption
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Material Details
          _buildMaterialDetailsTab(),
          // Tab 2: Purchase History
          _buildPurchaseHistoryTab(currentUser),
          // Tab 3: Consumption History
          _buildConsumptionHistoryTab(currentUser),
        ],
      ),
      floatingActionButton: _tabController.index == 0
          ? null // Don't show FAB on Details tab
          : FloatingActionButton(
              onPressed: () {
                if (_tabController.index == 1) { // Purchase tab
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => RecordMaterialPurchaseScreen(
                        projectId: widget.projectId,
                        materialId: widget.materialId,
                        materialName: widget.materialData['name'] ?? 'Material',
                        materialUnit: widget.materialData['unit'] ?? 'units',
                      ),
                    ),
                  );
                } else if (_tabController.index == 2) { // Consumption tab
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => RecordMaterialConsumptionScreen(
                        projectId: widget.projectId,
                        materialId: widget.materialId,
                        materialName: widget.materialData['name'] ?? 'Material',
                        materialUnit: widget.materialData['unit'] ?? 'units',
                        currentStock: widget.materialData['currentStock']?.toDouble() ?? 0.0, // Pass current stock for validation
                      ),
                    ),
                  );
                }
              },
              backgroundColor: Theme.of(context).primaryColor,
              child: const Icon(Icons.add, color: Colors.white),
            ),
    );
  }

  Widget _buildMaterialDetailsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.materialData['name'] ?? 'N/A',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).primaryColorDark,
                    ),
                  ),
                  const Divider(),
                  _buildDetailRow('Unit', widget.materialData['unit']),
                  _buildDetailRow('Current Stock', (widget.materialData['currentStock']?.toDouble() ?? 0.0).toStringAsFixed(2)),
                  _buildDetailRow('Min Stock Level', (widget.materialData['minStockLevel']?.toDouble() ?? 0.0).toStringAsFixed(2)),
                  _buildDetailRow('Supplier', widget.materialData['supplierName']),
                  _buildDetailRow('Supplier Contact', widget.materialData['supplierContact']),
                  _buildDetailRow('Created At', (widget.materialData['createdAt'] as Timestamp?)?.toDate().toLocal().toString().split(' ')[0]),
                  _buildDetailRow('Last Updated', (widget.materialData['updatedAt'] as Timestamp?)?.toDate().toLocal().toString().split(' ')[0]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150, // Fixed width for label
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16),
            ),
          ),
          Expanded(
            child: Text(
              value ?? 'N/A',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPurchaseHistoryTab(User currentUser) {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(widget.projectId)
          .collection('materials')
          .doc(widget.materialId)
          .collection('purchase_history')
          .orderBy('date', descending: true)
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
                  Icons.shopping_cart_outlined,
                  size: 80,
                  color: Theme.of(context).primaryColor.withOpacity(0.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'No purchase records found.',
                  style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tap the + button to add a new record.',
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
            var purchase = doc.data() as Map<String, dynamic>;
            var purchaseId = doc.id;

            DateTime purchaseDate = (purchase['date'] as Timestamp).toDate();

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
              elevation: 3.0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: ListTile(
                title: Text(
                  'Quantity: ${purchase['quantity']?.toStringAsFixed(2) ?? 'N/A'} ${widget.materialData['unit'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Price per Unit: ₹${purchase['pricePerUnit']?.toStringAsFixed(2) ?? 'N/A'}\n'
                  'Total Price: ₹${purchase['totalPrice']?.toStringAsFixed(2) ?? 'N/A'}\n'
                  'Date: ${DateFormat('dd/MM/yyyy hh:mm a').format(purchaseDate)}\n'
                  'Notes: ${purchase['notes'] ?? 'None'}',
                ),
                isThreeLine: true,
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _deleteRecord('purchase_history', purchaseId),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildConsumptionHistoryTab(User currentUser) {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(widget.projectId)
          .collection('materials')
          .doc(widget.materialId)
          .collection('consumption_history')
          .orderBy('date', descending: true)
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
                  Icons.local_fire_department_outlined,
                  size: 80,
                  color: Theme.of(context).primaryColor.withOpacity(0.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'No consumption records found.',
                  style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Tap the + button to add a new record.',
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
            var consumption = doc.data() as Map<String, dynamic>;
            var consumptionId = doc.id;

            DateTime consumptionDate = (consumption['date'] as Timestamp).toDate();

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
              elevation: 3.0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: ListTile(
                title: Text(
                  'Quantity: ${consumption['quantity']?.toStringAsFixed(2) ?? 'N/A'} ${widget.materialData['unit'] ?? ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Date: ${DateFormat('dd/MM/yyyy hh:mm a').format(consumptionDate)}\n'
                  'Used By: ${consumption['usedBy'] ?? 'Unknown'}\n'
                  'Notes: ${consumption['notes'] ?? 'None'}',
                ),
                isThreeLine: true,
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _deleteRecord('consumption_history', consumptionId),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

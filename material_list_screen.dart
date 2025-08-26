import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'add_material_screen.dart';
import 'edit_material_screen.dart';
import 'material_detail_screen.dart'; // Import the new MaterialDetailScreen
import 'record_material_purchase_screen.dart';
import 'record_material_consumption_screen.dart';


class MaterialListScreen extends StatefulWidget { // Class name changed to MaterialListScreen (singular)
  final String projectId;
  const MaterialListScreen({super.key, required this.projectId});

  @override
  State<MaterialListScreen> createState() => _MaterialListScreenState();
}

class _MaterialListScreenState extends State<MaterialListScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Helper to show SnackBar messages
  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // Function to delete a material
  Future<void> _deleteMaterial(String materialId) async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      _showSnackBar('You must be logged in to delete a material.');
      return;
    }

    bool confirmDelete = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Deletion'),
          content: const Text('Are you sure you want to delete this material? This action cannot be undone and will also delete related purchase/consumption records.'),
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
      // Delete the material document
      await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(widget.projectId)
          .collection('materials')
          .doc(materialId)
          .delete();

      // Optionally, delete sub-collections like purchase/consumption history.
      // Note: This will also depend on Firebase Security Rules
      // and can be more complex if deleting a large number of records.
      // A Cloud Function might be better for bulk sub-collection deletion.

      // Delete purchase history
      await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(widget.projectId)
          .collection('materials')
          .doc(materialId)
          .collection('purchase_history')
          .get()
          .then((snapshot) {
            for (DocumentSnapshot doc in snapshot.docs) {
              doc.reference.delete();
            }
          });
      // Delete consumption history
      await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .doc(widget.projectId)
          .collection('materials')
          .doc(materialId)
          .collection('consumption_history')
          .get()
          .then((snapshot) {
            for (DocumentSnapshot doc in snapshot.docs) {
              doc.reference.delete();
            }
          });


      if (mounted) {
        _showSnackBar('Material and its records deleted successfully!');
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showSnackBar('Failed to delete material: ${e.message}');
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
        appBar: AppBar(title: const Text('Materials')),
        body: const Center(child: Text('Please log in to view materials.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Material Management'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => AddMaterialScreen(projectId: widget.projectId),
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
            .doc(widget.projectId)
            .collection('materials')
            .orderBy('name') // Sort materials by name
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
                    Icons.warehouse_outlined,
                    size: 80,
                    color: Theme.of(context).primaryColor.withOpacity(0.4),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No materials added yet.',
                    style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the + button to add your first material!',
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
              var material = doc.data() as Map<String, dynamic>;
              var materialId = doc.id;

              double currentStock = material['currentStock']?.toDouble() ?? 0.0;
              double minStockLevel = material['minStockLevel']?.toDouble() ?? 0.0;
              bool isLowStock = currentStock <= minStockLevel;

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8.0),
                elevation: 4.0,
                child: InkWell( // Make the card tappable
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => MaterialDetailScreen(
                          projectId: widget.projectId,
                          materialId: materialId,
                          materialData: material, // Pass all material data
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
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
                                material['name'] ?? 'N/A',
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
                                      builder: (context) => EditMaterialScreen(
                                          materialId: materialId,
                                          initialData: material,
                                          projectId: widget.projectId,
                                      ),
                                    ),
                                  );
                                } else if (result == 'delete') {
                                  _deleteMaterial(materialId);
                                } else if (result == 'record_purchase') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => RecordMaterialPurchaseScreen(
                                          projectId: widget.projectId,
                                          materialId: materialId,
                                          materialName: material['name'] ?? 'Material',
                                          materialUnit: material['unit'] ?? 'units',
                                      ),
                                    ),
                                  );
                                } else if (result == 'record_consumption') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => RecordMaterialConsumptionScreen(
                                          projectId: widget.projectId,
                                          materialId: materialId,
                                          materialName: material['name'] ?? 'Material',
                                          materialUnit: material['unit'] ?? 'units',
                                          currentStock: currentStock, // Pass current stock for validation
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
                                    title: Text('Edit Material'),
                                  ),
                                ),
                                const PopupMenuItem<String>(
                                  value: 'record_purchase',
                                  child: ListTile(
                                    leading: Icon(Icons.shopping_cart),
                                    title: Text('Record Purchase'),
                                  ),
                                ),
                                const PopupMenuItem<String>(
                                  value: 'record_consumption',
                                  child: ListTile(
                                    leading: Icon(Icons.fire_extinguisher),
                                    title: Text('Record Consumption'),
                                  ),
                                ),
                                const PopupMenuItem<String>(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(Icons.delete, color: Colors.redAccent),
                                    title: Text('Delete Material', style: TextStyle(color: Colors.redAccent)),
                                  ),
                                ),
                              ],
                              icon: Icon(Icons.more_vert, color: Theme.of(context).primaryColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Unit: ${material['unit'] ?? 'N/A'}',
                          style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              'Current Stock: ${currentStock.toStringAsFixed(2)} ${material['unit'] ?? ''}',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: isLowStock ? Colors.red.shade700 : Colors.green.shade700,
                              ),
                            ),
                            if (isLowStock)
                              const Padding(
                                padding: EdgeInsets.only(left: 8.0),
                                child: Icon(Icons.warning_amber, color: Colors.red, size: 20),
                              ),
                          ],
                        ),
                        if (material['minStockLevel'] != null)
                          Text(
                            'Min Stock Level: ${minStockLevel.toStringAsFixed(2)} ${material['unit'] ?? ''}',
                            style: TextStyle(fontSize: 14, color: Theme.of(context).primaryColor.withOpacity(0.7)),
                          ),
                        if (material['supplierName'] != null && material['supplierName'].isNotEmpty)
                          Text(
                            'Supplier: ${material['supplierName']}',
                            style: TextStyle(fontSize: 14, color: Theme.of(context).primaryColor.withOpacity(0.7)),
                          ),
                        if (material['supplierContact'] != null && material['supplierContact'].isNotEmpty)
                          Text(
                            'Supplier Contact: ${material['supplierContact']}',
                            style: TextStyle(fontSize: 14, color: Theme.of(context).primaryColor.withOpacity(0.7)),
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

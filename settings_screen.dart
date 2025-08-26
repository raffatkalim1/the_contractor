import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;

  void _showSnackBar(String message, {Color? backgroundColor}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        backgroundColor: backgroundColor,
      ),
    );
  }

  Future<void> _changePassword() async {
    final TextEditingController newPasswordController = TextEditingController();
    final TextEditingController confirmPasswordController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Change Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: newPasswordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New Password (min 6 characters)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmPasswordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirm New Password'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (newPasswordController.text.isEmpty || confirmPasswordController.text.isEmpty) {
                  _showSnackBar('Please fill all fields.', backgroundColor: Colors.red);
                  return;
                }
                if (newPasswordController.text != confirmPasswordController.text) {
                  _showSnackBar('Passwords do not match.', backgroundColor: Colors.red);
                  return;
                }
                if (newPasswordController.text.length < 6) {
                  _showSnackBar('Password should be at least 6 characters.', backgroundColor: Colors.red);
                  return;
                }

                Navigator.of(context).pop(); // Close dialog

                setState(() { _isLoading = true; });
                try {
                  User? user = _auth.currentUser;
                  if (user != null) {
                    await user.updatePassword(newPasswordController.text);
                    _showSnackBar('Password updated successfully!');
                  } else {
                    _showSnackBar('You need to log in again to change password.', backgroundColor: Colors.orange);
                  }
                } on FirebaseAuthException catch (e) {
                  if (e.code == 'requires-recent-login') {
                    _showSnackBar('Please log in again to update your password.', backgroundColor: Colors.orange);
                  } else {
                    _showSnackBar('Failed to update password: ${e.message}', backgroundColor: Colors.red);
                  }
                } catch (e) {
                  _showSnackBar('An unexpected error occurred: ${e.toString()}', backgroundColor: Colors.red);
                } finally {
                  setState(() { _isLoading = false; });
                }
              },
              child: const Text('Change'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteAccount() async {
    bool confirmDelete = await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Account'),
          content: const Text('Are you sure you want to delete your account? All your data (workers, payments, etc.) will be permanently deleted. This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    ) ?? false;

    if (!confirmDelete) return;

    setState(() { _isLoading = true; });
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        // First, delete all user-related data from Firestore
        await _firestore.collection('users').doc(user.uid).delete(); // Deletes user document and all subcollections (if rules allow cascade delete or you delete them manually)

        // Then, delete the user from Firebase Auth
        await user.delete();
        _showSnackBar('Account deleted successfully. You have been logged out.');
        // Navigate to login screen or splash screen
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst); // Go back to the very first screen (login/splash)
        }
      } else {
        _showSnackBar('You need to log in again to delete your account.', backgroundColor: Colors.orange);
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        _showSnackBar('Please log in again to delete your account.', backgroundColor: Colors.orange);
      } else {
        _showSnackBar('Failed to delete account: ${e.message}', backgroundColor: Colors.red);
      }
    } catch (e) {
      _showSnackBar('An unexpected error occurred: ${e.toString()}', backgroundColor: Colors.red);
    } finally {
      setState(() { _isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('App Settings'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: ListView(
                children: [
                  Text(
                    'General Settings',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).primaryColorDark,
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.notifications, color: Theme.of(context).primaryColor),
                    title: const Text('Notifications'),
                    subtitle: const Text('Manage app notification preferences'),
                    onTap: () {
                      // Implement notification settings logic
                      _showSnackBar('Notification settings coming soon!');
                    },
                  ),
                  ListTile(
                    leading: Icon(Icons.language, color: Theme.of(context).primaryColor),
                    title: const Text('Language'),
                    subtitle: const Text('Change app language'),
                    onTap: () {
                      // Implement language selection logic
                      _showSnackBar('Language settings coming soon!');
                    },
                  ),
                  const Divider(height: 30),
                  Text(
                    'Account Settings',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).primaryColorDark,
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.lock_outline, color: Theme.of(context).primaryColor),
                    title: const Text('Change Password'),
                    onTap: _changePassword,
                  ),
                  ListTile(
                    leading: Icon(Icons.delete_forever, color: Colors.redAccent),
                    title: const Text('Delete Account'),
                    onTap: _deleteAccount,
                  ),
                  const SizedBox(height: 30),
                  Center(
                    child: Text(
                      'App Version 1.0.0',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

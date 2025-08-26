import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/project_provider.dart'; // Make sure this path is correct
import 'profile_screen.dart'; // User Profile Screen
import 'worker_list_screen.dart';
import 'payment_expense_list_screen.dart';
import 'material_list_screen.dart'; // Import the new MaterialListScreen
import 'task_list_screen.dart';
import 'add_project_screen.dart'; // Screen for adding new projects

// HomeScreenTabs enum for bottom navigation
enum HomeScreenTab {
  dashboard,
  labour,
  payments,
  materials, // Add materials tab
  tasks,
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String _companyName = 'Loading...';
  String _userEmail = 'Loading...';
  HomeScreenTab _currentTab = HomeScreenTab.dashboard; // Default tab
  List<Project> _userProjects = [];
  bool _isLoadingProjects = true;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    _fetchUserProjects();
  }

  // Fetch company name and user email
  Future<void> _fetchUserData() async {
    User? user = _auth.currentUser;
    if (user != null) {
      if (mounted) {
        setState(() {
          _userEmail = user.email ?? 'No Email';
        });
      }
      try {
        DocumentSnapshot userDoc = await _firestore.collection('users').doc(user.uid).get();
        if (userDoc.exists) {
          if (mounted) {
            setState(() {
              _companyName = userDoc.get('companyName') ?? 'Your Company';
            });
          }
        }
      } catch (e) {
        print("Error fetching user data: $e");
        if (mounted) {
          _showSnackBar('Failed to load user data.');
        }
      }
    }
  }

  // Fetch all projects for the current user and set a default if none selected
  Future<void> _fetchUserProjects() async {
    User? currentUser = _auth.currentUser;
    if (currentUser == null) {
      if (mounted) {
        setState(() {
          _isLoadingProjects = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoadingProjects = true;
      });
    }

    try {
      QuerySnapshot projectSnapshot = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('projects')
          .orderBy('createdAt', descending: true)
          .get();

      List<Project> fetchedProjects = projectSnapshot.docs
          .map((doc) => Project(id: doc.id, name: doc['name'] ?? 'Unknown Project'))
          .toList();

      if (mounted) {
        setState(() {
          _userProjects = fetchedProjects;
          _isLoadingProjects = false;
        });
      }

      // If no project is currently selected in the provider, and projects exist, set the first one as default
      final projectProvider = Provider.of<ProjectProvider>(context, listen: false);
      if (projectProvider.currentProjectId == null && fetchedProjects.isNotEmpty) {
        projectProvider.setCurrentProject(fetchedProjects.first.id, fetchedProjects.first.name);
      }
    } catch (e) {
      print("Error fetching user projects: $e");
      if (mounted) {
        setState(() {
          _isLoadingProjects = false;
        });
        _showSnackBar('Failed to load projects.');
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

  // Helper function to get the current body based on selected tab
  Widget _getTabBody(String? currentProjectId) {
    // If no project is selected AND it's not the Dashboard tab, prompt the user.
    // The Dashboard itself has logic to handle no project selected.
    if (currentProjectId == null && _currentTab != HomeScreenTab.dashboard) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.folder_open, size: 80, color: Theme.of(context).primaryColor.withOpacity(0.4)),
              const SizedBox(height: 16),
              Text(
                'Please select a project from the side menu (Drawer) to view this module.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColorDark),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () {
                  Scaffold.of(context).openDrawer(); // Open drawer to let user select/add project
                },
                icon: const Icon(Icons.folder_open),
                label: const Text('Select Project'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(200, 50),
                ),
              ),
            ],
          ),
        ),
      );
    }

    switch (_currentTab) {
      case HomeScreenTab.dashboard:
        return _buildDashboard(currentProjectId);
      case HomeScreenTab.labour:
        // Ensure currentProjectId is not null before passing, handled by the if-check above
        return WorkerListScreen(projectId: currentProjectId!);
      case HomeScreenTab.payments:
        // Ensure currentProjectId is not null before passing
        return PaymentExpenseListScreen(projectId: currentProjectId!);
      case HomeScreenTab.materials: // New case for Materials
        // Ensure currentProjectId is not null before passing
        return MaterialListScreen(projectId: currentProjectId!);
      case HomeScreenTab.tasks:
        // Ensure currentProjectId is not null before passing
        return TaskListScreen(projectId: currentProjectId!);
      default:
        return const Center(child: Text('Unknown tab.'));
    }
  }

  // Dashboard UI (Project Overview)
  Widget _buildDashboard(String? currentProjectId) {
    // If no project is selected, show a prompt to select one
    if (currentProjectId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.dashboard, size: 80, color: Theme.of(context).primaryColor.withOpacity(0.4)),
              const SizedBox(height: 16),
              Text(
                'Welcome, Contractor of $_companyName!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
              ),
              const SizedBox(height: 20),
              Text(
                'Please select a project from the side menu to see its overview.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColor.withOpacity(0.6)),
              ),
              const SizedBox(height: 30),
              ElevatedButton.icon(
                onPressed: () {
                  Scaffold.of(context).openDrawer(); // Open drawer to let user select/add project
                },
                icon: const Icon(Icons.folder_open),
                label: const Text('Select Project'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(200, 50),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // If a project is selected, show project-specific dashboard
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.analytics, size: 80, color: Theme.of(context).primaryColor),
          const SizedBox(height: 16),
          Text(
            'Project Overview for "${Provider.of<ProjectProvider>(context).currentProjectName}"',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          Text(
            'More details for project ID: $currentProjectId will be shown here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, color: Theme.of(context).primaryColor.withOpacity(0.6)),
          ),
          const SizedBox(height: 20),
          // Example: Quick action buttons for the selected project
          ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _currentTab = HomeScreenTab.payments; // Navigate to Payments tab
              });
            },
            icon: const Icon(Icons.currency_rupee),
            label: const Text('Go to Payments & Expenses'),
          ),
           const SizedBox(height: 10),
           ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _currentTab = HomeScreenTab.labour; // Navigate to Labour tab
              });
            },
            icon: const Icon(Icons.people),
            label: const Text('Go to Labour Management'),
          ),
          const SizedBox(height: 10),
           ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _currentTab = HomeScreenTab.materials; // Navigate to Materials tab
              });
            },
            icon: const Icon(Icons.construction),
            label: const Text('Go to Material Management'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final projectProvider = Provider.of<ProjectProvider>(context);
    final String? currentProjectId = projectProvider.currentProjectId;
    final String? currentProjectName = projectProvider.currentProjectName;

    return Scaffold(
      appBar: AppBar(
        title: Text(currentProjectName != null ? 'Project: $currentProjectName' : 'The Contractor'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor, // Use theme color
        actions: [
          IconButton(
            icon: const Icon(Icons.person, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (context) => const ProfileScreen()));
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () async {
              await _auth.signOut();
              projectProvider.clearCurrentProject(); // Clear project on logout
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            UserAccountsDrawerHeader(
              accountName: Text(_companyName, style: const TextStyle(fontWeight: FontWeight.bold)),
              accountEmail: Text(_userEmail),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.person,
                  size: 40,
                  color: Theme.of(context).primaryColor,
                ),
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
              ),
            ),
            // Project Selection Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Text(
                'Select Project',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).primaryColorDark,
                ),
              ),
            ),
            _isLoadingProjects
                ? const Center(child: CircularProgressIndicator())
                : _userProjects.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Text('No projects available. Add one below!'),
                      )
                    : Column(
                        children: _userProjects.map((project) {
                          bool isSelected = project.id == currentProjectId;
                          return ListTile(
                            leading: Icon(Icons.folder, color: isSelected ? Theme.of(context).primaryColor : Colors.grey),
                            title: Text(project.name, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                            onTap: () {
                              projectProvider.setCurrentProject(project.id, project.name);
                              Navigator.pop(context); // Close the drawer
                              // After selecting a project, if we were on a module tab and no project was selected,
                              // we might want to navigate back to dashboard or stay on the current tab
                              // if it's now valid. For simplicity, we'll keep the current tab.
                            },
                            trailing: isSelected ? Icon(Icons.check_circle, color: Theme.of(context).primaryColor) : null,
                          );
                        }).toList(),
                      ),
            ListTile(
              leading: const Icon(Icons.add_box),
              title: const Text('Add New Project'),
              onTap: () async {
                Navigator.pop(context); // Close drawer
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (context) => const AddProjectScreen()), // Navigate to AddProjectScreen
                );
                _fetchUserProjects(); // Refresh projects after adding a new one
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(context); // Close drawer
                _showSnackBar('Settings page coming soon!');
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () async {
                Navigator.pop(context); // Close drawer
                await _auth.signOut();
                projectProvider.clearCurrentProject(); // Clear project on logout
              },
            ),
          ],
        ),
      ),
      body: _getTabBody(currentProjectId), // Use the helper to get the current tab's body
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab.index,
        onTap: (index) {
          setState(() {
            _currentTab = HomeScreenTab.values[index];
          });
        },
        selectedItemColor: Theme.of(context).primaryColor,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed, // Ensure all labels are visible
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people),
            label: 'Labour',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.currency_rupee),
            label: 'Payments',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.construction), // Changed icon for Materials
            label: 'Materials',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.task),
            label: 'Tasks',
          ),
        ],
      ),
    );
  }
}

// Project class definition (अगर यह पहले से किसी अलग फाइल में नहीं है)
class Project {
  final String id;
  final String name;
  Project({required this.id, required this.name});
}

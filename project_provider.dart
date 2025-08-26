import 'package:flutter/material.dart';

class ProjectProvider with ChangeNotifier {
  String? _currentProjectId;
  String? _currentProjectName;

  String? get currentProjectId => _currentProjectId;
  String? get currentProjectName => _currentProjectName;

  void setCurrentProject(String id, String name) {
    _currentProjectId = id;
    _currentProjectName = name;
    notifyListeners();
  }

  void clearCurrentProject() {
    _currentProjectId = null;
    _currentProjectName = null;
    notifyListeners();
  }
}

import 'package:flutter/material.dart';

class TaskListScreen extends StatelessWidget {
  final String projectId;

  const TaskListScreen({super.key, required this.projectId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Tasks for Project: $projectId'),
        centerTitle: true,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.task,
                size: 80,
                color: Theme.of(context).primaryColor.withOpacity(0.4),
              ),
              const SizedBox(height: 16),
              Text(
                'Task Management for Project ID: $projectId',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColorDark),
              ),
              const SizedBox(height: 8),
              Text(
                '(Module Coming Soon!)',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Theme.of(context).primaryColor.withOpacity(0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

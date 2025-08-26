import 'package:flutter/material.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blueGrey.shade900, // Darker blue-grey background
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.business, // Example icon
              size: 120, // Icon size increased
              color: Colors.lightBlueAccent, // Accent color for icon
            ),
            const SizedBox(height: 25), // Increased spacing
            const Text(
              'The Contractor',
              style: TextStyle(
                fontSize: 38, // Font size increased
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1.2, // Added letter spacing
              ),
            ),
            const SizedBox(height: 15),
            Text(
              'Powered by AL-Saabit Enterprises', // Your custom text
              style: TextStyle(
                fontSize: 18,
                color: Colors.white.withOpacity(0.8), // Slightly transparent white
                fontStyle: FontStyle.italic, // Italic text
              ),
            ),
            const SizedBox(height: 60),
            const CircularProgressIndicator(color: Colors.lightBlueAccent), // Accent color for loader
          ],
        ),
      ),
    );
  }
}

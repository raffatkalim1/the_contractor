import 'package:cloud_firestore/cloud_firestore.dart';

class Project {
  final String id;
  final String name;
  final String? location; // Optional
  final Timestamp createdAt;
  final String? description; // Optional
  // भविष्य में और भी फ़ील्ड जोड़े जा सकते हैं, जैसे projectStatus, startDate, endDate

  Project({
    required this.id,
    required this.name,
    this.location,
    required this.createdAt,
    this.description,
  });

  // Firestore Document से Project ऑब्जेक्ट बनाने के लिए फ़ैक्टरी कंस्ट्रक्टर
  factory Project.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Project(
      id: doc.id,
      name: data['name'] ?? '',
      location: data['location'],
      createdAt: data['createdAt'] ?? Timestamp.now(),
      description: data['description'],
    );
  }

  // Project ऑब्जेक्ट को Firestore में सेव करने के लिए Map में बदलने का तरीका
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'location': location,
      'createdAt': createdAt,
      'description': description,
    };
  }
}

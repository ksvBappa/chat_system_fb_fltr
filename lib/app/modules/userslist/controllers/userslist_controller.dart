import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserListController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  var users = <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchUsers();
  }

  void fetchUsers() {
    _firestore.collection('users').snapshots().listen((snapshot) {
      users.clear();
      for (var doc in snapshot.docs) {
        if (doc.id != _auth.currentUser?.uid) {
          users.add({'id': doc.id, ...doc.data()});
        }
      }
    }, onError: (e) {
      print('Failed to fetch users: $e');
      Get.snackbar('Error', 'Failed to fetch users: $e');
    });
  }

  String getChatId(String userId1, String userId2) {
    List<String> ids = [userId1, userId2]..sort();
    return '${ids[0]}_${ids[1]}';
  }




}
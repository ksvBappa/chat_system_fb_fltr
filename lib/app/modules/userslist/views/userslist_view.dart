import 'package:caht_system/app/modules/auth/controllers/auth_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../routes/app_pages.dart';
import '../controllers/userslist_controller.dart';
import '../../chatscreen/views/chatscreen_view.dart';

class UserListScreen extends StatelessWidget {
  const UserListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final UserListController controller = Get.find<UserListController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Contact'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(onPressed: (){
            final AuthController authController = Get.find<AuthController>();
            authController.userSignOut();
            
          }, icon: Icon(Icons.logout))
          
          
        ],
      ),
      body: Obx(
            () => controller.users.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: controller.users.length,
          itemBuilder: (context, index) {
            final user = controller.users[index];
            return Card(
              elevation: 2,
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                title: Text(user['name'] ?? user['email'] ?? user['phone'] ?? 'Unknown'),
                subtitle: Text(user['email'] ?? user['phone'] ?? ''),
                onTap: () {
                  String chatId = controller.getChatId(
                    FirebaseAuth.instance.currentUser!.uid,
                    user['id'],
                  );
                  Get.toNamed(
                    Routes.CHATSCREEN,
                    arguments: {
                      'chatId': chatId,
                      'otherUid': user['id'],
                      'chatName': user['name'] ?? user['email'] ?? user['phone'] ?? 'Chat',
                    },
                  );
                },
              ),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateGroupDialog(context),
        backgroundColor: Colors.blue,
        child: const Icon(Icons.group_add),
      ),
    );
  }

  void _showCreateGroupDialog(BuildContext context) {
    Get.snackbar('Info', 'Group chat creation will be implemented next.');
  }
}
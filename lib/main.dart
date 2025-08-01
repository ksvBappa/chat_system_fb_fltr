import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'app/modules/auth/controllers/auth_controller.dart';
import 'app/modules/auth/views/auth_view.dart';
import 'app/modules/userslist/views/userslist_view.dart';
import 'app/routes/app_pages.dart';
import 'app/services/messaging_service.dart';
import 'app/services/notificationservices.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await MessagingService.init();
  // Initialize AuthController
  Get.put(AuthController());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthController authController = Get.find<AuthController>();
    print("authController.currentUser.value");
    print(authController.currentUser.value);

    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Chat App',
      theme: ThemeData(primarySwatch: Colors.blue),
      initialRoute: authController.currentUser.value == null
          ? Routes.AUTH
          : Routes.USERSLIST, // Use HOME route
      getPages: AppPages.routes, // Use routes from app_pages.dart
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthController authController = Get.find<AuthController>();
  print("authController.currentUser.value");
  print(authController.currentUser.value);
    return Obx(() {
      return authController.currentUser.value == null
          ? AuthScreen()
          : const UserListScreen();
    });
  }
}
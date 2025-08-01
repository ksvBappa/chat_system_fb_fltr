import 'package:get/get.dart';
import '../controllers/userslist_controller.dart';

class UserslistBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<UserListController>(() => UserListController());
  }
}
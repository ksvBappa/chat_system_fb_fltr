import 'package:get/get.dart';
import '../modules/auth/bindings/auth_binding.dart';
import '../modules/auth/views/auth_view.dart';
import '../modules/chatscreen/bindings/chatscreen_binding.dart';
import '../modules/chatscreen/views/chatscreen_view.dart';
import '../modules/userslist/bindings/userslist_binding.dart';
import '../modules/userslist/views/userslist_view.dart';
part 'app_routes.dart';

class AppPages {
  AppPages._();

  static const INITIAL = Routes.HOME;

  static final routes = [
    GetPage(
      name: _Paths.HOME,
      page: () => const UserListScreen(), // Changed to UserListScreen
      binding: UserslistBinding(),
    ),
    GetPage(
      name: _Paths.CHATSCREEN,
      page: () => ChatscreenView(),
      binding: ChatscreenBinding(),
    ),
    GetPage(
      name: _Paths.AUTH,
      page: () => AuthScreen(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: _Paths.USERSLIST,
      page: () => const UserListScreen(),
      binding: UserslistBinding(),
    ),
  ];
}
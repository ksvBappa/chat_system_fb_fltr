import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../routes/app_pages.dart';
import '../views/auth_view.dart';

class AuthController extends GetxController {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Rxn<User> currentUser = Rxn<User>();
  final phoneNumber = ''.obs;
  final verificationId = ''.obs;
  final email = ''.obs;
  final password = ''.obs;

  @override
  void onInit() {
    super.onInit();
    currentUser.value = _auth.currentUser;
    _auth.authStateChanges().listen((User? user) {
      currentUser.value = user;
      if (user != null) {
        Get.offAllNamed(Routes.HOME); // Navigate to UserListScreen
      }
    });
  }

  String _getErrorMessage(dynamic error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'weak-password':
          return 'The password provided is too weak.';
        case 'email-already-in-use':
          return 'An account already exists with this email.';
        case 'user-not-found':
        case 'wrong-password':
          return 'Invalid email or password.';
        case 'invalid-credential':
          return 'Invalid credentials provided.';
        case 'account-exists-with-different-credential':
          return 'An account already exists with a different sign-in method.';
        default:
          return 'An error occurred: ${error.message}';
      }
    }
    return 'An unexpected error occurred. Please try again.';
  }

  Future<void> signInAnonymously() async {
    try {
      final userCredential = await _auth.signInAnonymously();
      currentUser.value = userCredential.user;
      await _firestore.collection('users').doc(userCredential.user!.uid).set({
        'name': 'Anonymous',
        'email': 'anonymous@example.com',
      }, SetOptions(merge: true));
      Get.snackbar('Success', 'Signed in anonymously');
      Get.offAllNamed(Routes.HOME);
      storeFcmToken();
    } catch (e) {
      Get.snackbar('Error', _getErrorMessage(e));
    }
  }

  Future<void> signInWithEmail(String email, String password) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      currentUser.value = userCredential.user;
      this.email.value = '';
      this.password.value = '';
      Get.snackbar('Success', 'Signed in successfully');
      Get.offAllNamed(Routes.HOME);
      storeFcmToken();
    } catch (e) {
      Get.snackbar('Error', _getErrorMessage(e));
    }
  }

  Future<void> registerWithEmail(String email, String password) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      currentUser.value = userCredential.user;
      await _firestore.collection('users').doc(userCredential.user!.uid).set({
        'name': email.split('@')[0],
        'email': email,
      }, SetOptions(merge: true));
      this.email.value = '';
      this.password.value = '';
      Get.snackbar('Success', 'Registered successfully');
      Get.offAllNamed(Routes.HOME);
      storeFcmToken();
    } catch (e) {
      Get.snackbar('Error', _getErrorMessage(e));
    }
  }

  Future<void> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        Get.snackbar('Cancelled', 'Google sign-in was cancelled');
        return;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final userCredential = await _auth.signInWithCredential(credential);
      currentUser.value = userCredential.user;
      await _firestore.collection('users').doc(userCredential.user!.uid).set({
        'name': googleUser.displayName ?? googleUser.email.split('@')[0],
        'email': googleUser.email,
      }, SetOptions(merge: true));
      Get.snackbar('Success', 'Signed in with Google');
      Get.offAllNamed(Routes.HOME);
      storeFcmToken();
    } catch (e) {
      Get.snackbar('Error', _getErrorMessage(e));
    }
  }

  Future<void> verifyPhoneNumber(String phone) async {
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (PhoneAuthCredential credential) async {
          final userCredential = await _auth.signInWithCredential(credential);
          currentUser.value = userCredential.user;
          await _firestore.collection('users').doc(userCredential.user!.uid).set({
            'name': phone.split('@')[0], // Replace with user input if possible
            'phone': phone,
          }, SetOptions(merge: true));
          Get.snackbar('Success', 'Phone verification completed');
          Get.offAllNamed(Routes.HOME);
        },
        verificationFailed: (FirebaseAuthException e) {
          Get.snackbar('Error', _getErrorMessage(e));
        },
        codeSent: (String verificationId, int? resendToken) {
          this.verificationId.value = verificationId;
          this.phoneNumber.value = phone;
          Get.to(() => OtpScreen()); // Navigate to OTP screen
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          this.verificationId.value = verificationId;
        },
      );
    } catch (e) {
      Get.snackbar('Error', _getErrorMessage(e));
    }
  }

  Future<void> verifyOtp(String otp) async {
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId.value,
        smsCode: otp.trim(),
      );
      final userCredential = await _auth.signInWithCredential(credential);
      currentUser.value = userCredential.user;
      await _firestore.collection('users').doc(userCredential.user!.uid).set({
        'name': phoneNumber.value.split('@')[0], // Replace with user input if possible
        'phone': phoneNumber.value,
      }, SetOptions(merge: true));
      phoneNumber.value = '';
      verificationId.value = '';
      Get.snackbar('Success', 'Phone number verified');
      Get.offAllNamed(Routes.HOME);
      storeFcmToken();
    } catch (e) {
      Get.snackbar('Error', _getErrorMessage(e));
    }
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      await _auth.signOut();
      currentUser.value = null;
      phoneNumber.value = '';
      verificationId.value = '';
      email.value = '';
      password.value = '';
      Get.snackbar('Success', 'Signed out successfully');
      Get.offAllNamed(Routes.AUTH);
    } catch (e) {
      Get.snackbar('Error', _getErrorMessage(e));
    }
  }

  Future<void> userSignOut() async {
    try {
      await _googleSignIn.signOut();
      await _auth.signOut();
      currentUser.value = null;
      phoneNumber.value = '';
      verificationId.value = '';
      email.value = '';
      password.value = '';
      Get.snackbar('Success', 'Signed out successfully');
      Get.offAllNamed(Routes.AUTH);
    } catch (e) {
      Get.snackbar('Error', _getErrorMessage(e));
    }
  }


  Future<void> storeFcmToken() async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(FirebaseAuth.instance.currentUser!.uid)
          .set({'fcmToken': token}, SetOptions(merge: true));
    }
  }

}
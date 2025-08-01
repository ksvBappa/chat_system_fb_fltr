import 'dart:async';

import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'package:uuid/uuid.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';

import '../../../services/notificationservices.dart';

class Message {
  final String id;
  final String text;
  final String senderId;
  final String senderEmail;
  final String senderName;
  final DateTime createdAt;
  final String type;
  final String? fileUrl; // Added for file uploads
  final String? fileName; // Added for file uploads
  final List<String> seenBy; // Added for seen status
  final bool delivered; // Added for delivered status

  Message({
    required this.id,
    required this.text,
    required this.senderId,
    required this.senderEmail,
    required this.senderName,
    required this.createdAt,
    required this.type,
    this.fileUrl,
    this.fileName,
    required this.seenBy,
    required this.delivered,
  });

  factory Message.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Message(
      id: doc.id,
      text: data['text'] ?? '',
      senderId: data['senderId'] ?? '',
      senderEmail: data['senderEmail'] ?? '',
      senderName: data['senderName'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      type: data['type'] ?? 'text',
      fileUrl: data['fileUrl'],
      fileName: data['fileName'],
      seenBy: List<String>.from(data['seenBy'] ?? []),
      delivered: data['delivered'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'text': text,
      'senderId': senderId,
      'senderEmail': senderEmail,
      'senderName': senderName,
      'createdAt': Timestamp.fromDate(createdAt),
      'type': type,
      'fileUrl': fileUrl,
      'fileName': fileName,
      'seenBy': seenBy,
      'delivered': delivered,
    };
  }
}

class ChatscreenController extends GetxController {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  var messages = <Message>[].obs;
  var currentUser = Rxn<User>();
  var messageText = ''.obs;
  var chatId = ''.obs;
  var chatName = ''.obs;
  var isLoadingMessages = true.obs;
  var errorMessage = ''.obs;
  var otherUserUid = ''.obs;
  var isSending = false.obs;
  var isTyping = false.obs; // Added for typing indicator
  var isOtherUserTyping = false.obs; // Added for other user's typing
  var isOtherUserOnline = false.obs; // Added for online status
  var showEmojiPicker = false.obs; // Added for emoji picker
  final Map<String, String> _userNameCache = {};

  StreamSubscription? _typingSubscription;
  StreamSubscription? _onlineStatusSubscription;

  @override
  void onInit() {
    super.onInit();
    currentUser.value = _auth.currentUser;
  }

  @override
  void onClose() {
    _typingSubscription?.cancel();
    _onlineStatusSubscription?.cancel();
    super.onClose();
  }

  void setChatDetails(String id, String name, String otherUid) async {
    chatId.value = id;
    chatName.value = name;
    otherUserUid.value = otherUid;

    if (currentUser.value != null && chatId.value.isNotEmpty) {
      await _ensureChatExists(otherUid);
      fetchMessages();
      _listenToTypingStatus();
      _listenToOnlineStatus();
      _updateUserStatus(true); // Set current user as online
    } else {
      isLoadingMessages.value = false;
      errorMessage.value = 'Not authenticated or invalid chat ID';
      _showError(errorMessage.value);
      if (currentUser.value == null) {
        Get.offAllNamed('/auth');
      }
    }
  }

  Future<void> _ensureChatExists(String otherUid) async {
    final chatDocRef = _firestore.collection('chats').doc(chatId.value);
    final chatDoc = await chatDocRef.get();

    if (!chatDoc.exists) {
      await chatDocRef.set({
        'isGroup': false,
        'members': [currentUser.value!.uid, otherUid],
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'typingUsers': [],
      });
    }
  }

  void _listenToTypingStatus() {
    _typingSubscription = _firestore
        .collection('chats')
        .doc(chatId.value)
        .snapshots()
        .listen((snapshot) {
          final data = snapshot.data();
          if (data != null && data['typingUsers'] != null) {
            final typingUsers = List<String>.from(data['typingUsers']);
            isOtherUserTyping.value = typingUsers.contains(otherUserUid.value);
          }
        });
  }

  void _listenToOnlineStatus() {
    _onlineStatusSubscription = _firestore
        .collection('users')
        .doc(otherUserUid.value)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.exists) {
            isOtherUserOnline.value = snapshot.data()?['isOnline'] ?? false;
          }
        });
  }

  void updateTypingStatus(bool isTyping) {
    if (currentUser.value == null || chatId.value.isEmpty) return;

    this.isTyping.value = isTyping;
    final chatRef = _firestore.collection('chats').doc(chatId.value);

    if (isTyping) {
      chatRef.update({
        'typingUsers': FieldValue.arrayUnion([currentUser.value!.uid]),
      });
    } else {
      chatRef.update({
        'typingUsers': FieldValue.arrayRemove([currentUser.value!.uid]),
      });
    }
  }

  void _updateUserStatus(bool isOnline) {
    if (currentUser.value == null) return;

    _firestore.collection('users').doc(currentUser.value!.uid).update({
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  void fetchMessages() {
    if (chatId.value.isEmpty || currentUser.value == null) {
      isLoadingMessages.value = false;
      errorMessage.value = 'Invalid chat ID or not authenticated';
      _showError(errorMessage.value);
      return;
    }

    _firestore
        .collection('chats')
        .doc(chatId.value)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .listen(
          (snapshot) async {
            List<Message> newMessages = [];

            for (var change in snapshot.docChanges) {
              final doc = change.doc;
              final data = doc.data() as Map<String, dynamic>;

              String senderName = await _getSenderName(data['senderId']);
              data['senderName'] = senderName;

              final message = Message.fromFirestore(doc);

              if (change.type == DocumentChangeType.added) {
                if (!messages.any((m) => m.id == message.id)) {
                  newMessages.add(message);
                  // Mark message as delivered
                  if (!message.delivered &&
                      message.senderId != currentUser.value!.uid) {
                    _markMessageAsDelivered(doc.id);
                  }
                  // Mark message as seen if user is viewing chat
                  if (!message.seenBy.contains(currentUser.value!.uid) &&
                      message.senderId != currentUser.value!.uid) {
                    _markMessageAsSeen(doc.id);
                  }
                }
              } else if (change.type == DocumentChangeType.modified) {
                final index = messages.indexWhere((m) => m.id == message.id);
                if (index != -1) {
                  messages[index] = message;
                }
              } else if (change.type == DocumentChangeType.removed) {
                messages.removeWhere((m) => m.id == message.id);
              }
            }

            if (newMessages.isNotEmpty) {
              messages.addAll(newMessages);
              messages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            }

            isLoadingMessages.value = false;
            errorMessage.value = messages.isEmpty ? 'No messages yet' : '';
          },
          onError: (e) {
            isLoadingMessages.value = false;
            errorMessage.value = 'Failed to fetch messages: $e';
            _showError(errorMessage.value);
          },
        );
  }

  void _markMessageAsDelivered(String messageId) {
    _firestore
        .collection('chats')
        .doc(chatId.value)
        .collection('messages')
        .doc(messageId)
        .update({'delivered': true});
  }

  void _markMessageAsSeen(String messageId) {
    _firestore
        .collection('chats')
        .doc(chatId.value)
        .collection('messages')
        .doc(messageId)
        .update({
          'seenBy': FieldValue.arrayUnion([currentUser.value!.uid]),
        });
  }

  Future<String> _getSenderName(String senderId) async {
    if (_userNameCache.containsKey(senderId)) {
      return _userNameCache[senderId]!;
    }

    try {
      var userDoc = await _firestore.collection('users').doc(senderId).get();
      String name = userDoc.exists
          ? (userDoc.data()?['name'] ??
                userDoc.data()?['email']?.split('@')[0] ??
                'Anonymous')
          : 'Anonymous';

      _userNameCache[senderId] = name;
      return name;
    } catch (e) {
      return 'Anonymous';
    }
  }

  Future<void> sendMessage(String text, String otherUserUid) async {
    if (text.trim().isEmpty ||
        currentUser.value == null ||
        chatId.value.isEmpty ||
        isSending.value) {
      return;
    }

    isSending.value = true;
    final messageToSend = text.trim();

    try {
      final chatDocRef = _firestore.collection('chats').doc(chatId.value);
      final messageRef = await chatDocRef.collection('messages').add({
        'text': messageToSend,
        'senderId': currentUser.value!.uid,
        'senderEmail': currentUser.value!.email ?? 'Anonymous',
        'createdAt': FieldValue.serverTimestamp(),
        'type': 'text',
        'seenBy': [],
        'delivered': false,
      });

      await chatDocRef.update({
        'lastMessage': messageToSend,
        'lastMessageTime': FieldValue.serverTimestamp(),
      });
      await _sendNotification(
        chatId.value,
        currentUser.value!.uid,
        messageToSend,
        otherUserUid,
      );
      messageText.value = '';
      updateTypingStatus(false);
    } catch (e) {
      _showError('Failed to send message: $e');
    } finally {
      isSending.value = false;
    }
  }

  Future<void> uploadFile() async {
    if (currentUser.value == null || chatId.value.isEmpty || isSending.value)
      return;

    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles();
      if (result != null && result.files.isNotEmpty) {
        isSending.value = true;
        final file = File(result.files.single.path!);
        final fileName = result.files.single.name;
        final fileExtension = fileName.split('.').last.toLowerCase();
        String type;

        if (['jpg', 'jpeg', 'png', 'gif'].contains(fileExtension)) {
          type = 'image';
        } else if (['mp4', 'mov'].contains(fileExtension)) {
          type = 'video';
        } else if (['pdf', 'doc', 'docx'].contains(fileExtension)) {
          type = 'document';
        } else {
          type = 'file';
        }

        final storageRef = _storage.ref().child(
          'chat_files/${chatId.value}/${const Uuid().v4()}_$fileName',
        );
        final uploadTask = await storageRef.putFile(file);
        final fileUrl = await uploadTask.ref.getDownloadURL();

        final chatDocRef = _firestore.collection('chats').doc(chatId.value);
        await chatDocRef.collection('messages').add({
          'text': '',
          'senderId': currentUser.value!.uid,
          'senderEmail': currentUser.value!.email ?? 'Anonymous',
          'createdAt': FieldValue.serverTimestamp(),
          'type': type,
          'fileUrl': fileUrl,
          'fileName': fileName,
          'seenBy': [],
          'delivered': false,
        });

        await chatDocRef.update({
          'lastMessage': 'Sent a $type',
          'lastMessageTime': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      _showError('Failed to upload file: $e');
    } finally {
      isSending.value = false;
    }
  }

  void toggleEmojiPicker() {
    showEmojiPicker.value = !showEmojiPicker.value;
  }

  void addEmoji(Emoji emoji) {
    messageText.value += emoji.emoji;
  }

  void loadMoreMessages() {
    if (messages.length >= 50) {
      final lastMessage = messages.last;

      _firestore
          .collection('chats')
          .doc(chatId.value)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .startAfter([Timestamp.fromDate(lastMessage.createdAt)])
          .limit(20)
          .get()
          .then((snapshot) async {
            List<Message> olderMessages = [];

            for (var doc in snapshot.docs) {
              final data = doc.data();
              String senderName = await _getSenderName(data['senderId']);
              data['senderName'] = senderName;

              final message = Message.fromFirestore(doc);
              if (!messages.any((m) => m.id == message.id)) {
                olderMessages.add(message);
              }
            }

            messages.addAll(olderMessages);
            messages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          });
    }
  }

  String getChatId(String userId1, String userId2) {
    List<String> ids = [userId1, userId2]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  Future<String> createGroupChat(
    String groupName,
    List<String> memberIds,
  ) async {
    try {
      if (currentUser.value == null) {
        _showError('Not authenticated');
        return '';
      }

      memberIds.add(currentUser.value!.uid);

      DocumentReference groupRef = await _firestore.collection('chats').add({
        'name': groupName,
        'members': memberIds,
        'createdAt': FieldValue.serverTimestamp(),
        'isGroup': true,
        'lastMessage': '',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'typingUsers': [],
      });

      return groupRef.id;
    } catch (e) {
      _showError('Failed to create group: $e');
      return '';
    }
  }

  void _showError(String message) {
    Get.snackbar(
      'Error',
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Get.theme.colorScheme.error,
      colorText: Get.theme.colorScheme.onError,
      duration: const Duration(seconds: 3),
    );
  }

  Future<void> _sendNotification(
    String chatId,
    String senderId,
    String message,
    String otherUserUid,
  ) async {
    // Get recipient's FCM token (stored in Firestore)
    final recipientDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(otherUserUid) // Replace with actual recipient ID
        .get();

    final recipientToken = recipientDoc.data()?['fcmToken'];
    print("fcmToken");
    print(recipientToken);
    if (recipientToken != null) {
      // Use Firebase Admin SDK or HTTP request to send notification
      // For simplicity, simulate sending via client (in production, use server)
      await NotificationService.showNotification(
        title:
            'New Message from ${FirebaseAuth.instance.currentUser!.displayName}',
        body: message,
        senderId: senderId,
        chatId: chatId,
        // messageId: messageId,
      );
    }
  }

  // Handle reply from notification
  void handleReply(String chatId, String reply) {
    sendMessage(chatId, reply);
  }
}

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import 'dart:developer' as developer;

/* =========================================================
   GLOBAL THEME COLORS (Shared across this file)
   ========================================================= */
const Color primaryOrange = Color(0xFFFF9B44);
const Color primaryTeal = Color(0xFF2DD4BF);
const Color darkBg = Color(0xFF0F172A);
const Color cardBg = Color(0xFF1E293B);
const Color accentBg = Color(0xFF334155);

/* =========================================================
   SETTINGS PAGE
   ========================================================= */
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with SingleTickerProviderStateMixin {
  final User? user = FirebaseAuth.instance.currentUser;

  Map<String, dynamic>? _userData;
  bool _isLoading = true;
  // ignore: unused_field
  String? _errorMessage;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _loadUserData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  /* ---------------- USER DATA ---------------- */
  Future<void> _loadUserData() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user?.uid)
          .get();

      if (!mounted) return;

      setState(() {
        if (doc.exists) {
          _userData = doc.data();
        } else {
          _errorMessage = 'Creating your profile...';
          _createDefaultUserDocument();
        }
        _isLoading = false;
      });
      _animationController.forward();
    } catch (e) {
      developer.log('Load user error: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load user data';
      });
    }
  }

  Future<void> _createDefaultUserDocument() async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(user?.uid).set({
        'email': user?.email ?? '',
        'name': user?.displayName ?? 'User',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await _loadUserData();
    } catch (e) {
      developer.log('Create default user error: $e');
    }
  }

  /* ---------------- PROFILE ---------------- */
  Future<void> _editProfile() async {
    final nameCtrl = TextEditingController(text: _userData?['name'] ?? '');
    final orgCtrl = TextEditingController(
      text: _userData?['organization'] ?? '',
    );
    final phoneCtrl = TextEditingController(text: _userData?['phone'] ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primaryTeal.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.edit, color: primaryTeal, size: 24),
            ),
            const SizedBox(width: 12),
            const Text(
              'Edit Profile',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              _dialogField(nameCtrl, 'Name', Icons.person),
              const SizedBox(height: 16),
              _dialogField(orgCtrl, 'Organization', Icons.business),
              const SizedBox(height: 16),
              _dialogField(phoneCtrl, 'Phone', Icons.phone),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryTeal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            onPressed: () async {
              try {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user?.uid)
                    .set({
                      'name': nameCtrl.text.trim(),
                      'organization': orgCtrl.text.trim(),
                      'phone': phoneCtrl.text.trim(),
                    }, SetOptions(merge: true));

                if (context.mounted) Navigator.pop(context, true);
              } catch (_) {
                if (context.mounted) Navigator.pop(context, false);
              }
            },
            child: const Text(
              'Save',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      await _loadUserData();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: const [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 12),
              Text('Profile updated successfully'),
            ],
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  Widget _dialogField(TextEditingController c, String label, IconData icon) {
    return TextField(
      controller: c,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70),
        prefixIcon: Icon(icon, color: primaryTeal),
        filled: true,
        fillColor: darkBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: accentBg, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primaryTeal, width: 2),
        ),
      ),
    );
  }

  /* ---------------- PROFILE IMAGE ---------------- */
  Future<void> _changeProfilePicture() async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );

      if (image == null) return;

      final ref = FirebaseStorage.instance.ref().child(
        'profile_images/${user!.uid}/profile.jpg',
      );

      await ref.putFile(File(image.path));
      final url = await ref.getDownloadURL();

      await FirebaseFirestore.instance.collection('users').doc(user?.uid).set({
        'profileImage': url,
      }, SetOptions(merge: true));

      if (!mounted) return;
      await _loadUserData();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: const [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 12),
              Text('Profile picture updated'),
            ],
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  /* ---------------- LOGOUT ---------------- */
  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.logout, color: Colors.red, size: 24),
            ),
            const SizedBox(width: 12),
            const Text('Logout', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: const Text(
          'Are you sure you want to logout?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Logout',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  /* ---------------- UI ---------------- */
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: darkBg,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: primaryTeal),
              const SizedBox(height: 16),
              Text(
                'Loading your profile...',
                style: TextStyle(color: Colors.white.withOpacity(0.7)),
              ),
            ],
          ),
        ),
      );
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final avatarRadius = screenWidth * 0.15;

    return Scaffold(
      backgroundColor: darkBg,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                // Header with gradient
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        primaryTeal.withOpacity(0.1),
                        primaryOrange.withOpacity(0.1),
                      ],
                    ),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(32),
                      bottomRight: Radius.circular(32),
                    ),
                  ),
                  padding: EdgeInsets.symmetric(vertical: screenWidth * 0.1),
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          Hero(
                            tag: 'profile_avatar',
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: primaryTeal.withOpacity(0.3),
                                    blurRadius: 20,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: avatarRadius,
                                backgroundColor: cardBg,
                                backgroundImage:
                                    _userData?['profileImage'] != null
                                    ? NetworkImage(_userData!['profileImage'])
                                    : null,
                                child: _userData?['profileImage'] == null
                                    ? Icon(
                                        Icons.person,
                                        size: avatarRadius * 0.8,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: _changeProfilePicture,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: primaryTeal,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.3),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.camera_alt,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: screenWidth * 0.04),
                      Text(
                        _userData?['name'] ?? 'User',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _userData?['email'] ?? user?.email ?? '',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: 14,
                        ),
                      ),
                      if (_userData?['organization'] != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: primaryOrange.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: primaryOrange.withOpacity(0.5),
                            ),
                          ),
                          child: Text(
                            _userData!['organization'],
                            style: const TextStyle(
                              color: primaryOrange,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Settings Section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ACCOUNT',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.5),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _settingCard(
                        Icons.edit_rounded,
                        'Edit Profile',
                        'Update your personal information',
                        _editProfile,
                        primaryTeal,
                      ),
                      const SizedBox(height: 12),
                      _settingCard(
                        Icons.image_rounded,
                        'Change Photo',
                        'Update your profile picture',
                        _changeProfilePicture,
                        primaryOrange,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'ASSISTANT',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.5),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _settingCard(
                        Icons.auto_awesome_rounded,
                        'Micky AI Assistant',
                        'Chat with your smart assistant',
                        _showAIHelp,
                        const Color(0xFF8B5CF6),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'ACTIONS',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.5),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _settingCard(
                        Icons.logout_rounded,
                        'Logout',
                        'Sign out of your account',
                        _logout,
                        Colors.red,
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _settingCard(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
    Color iconColor,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accentBg, width: 1),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withOpacity(0.3),
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAIHelp() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const MickyAIAssistant(),
    );
  }
}

/* =========================================================
   AI ASSISTANT
   ========================================================= */
class MickyAIAssistant extends StatefulWidget {
  const MickyAIAssistant({super.key});

  @override
  State<MickyAIAssistant> createState() => _MickyAIAssistantState();
}

class _MickyAIAssistantState extends State<MickyAIAssistant>
    with SingleTickerProviderStateMixin {
  final controller = TextEditingController();
  final scrollController = ScrollController();
  final List<ChatMessage> messages = [];
  bool isTyping = false;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    // Welcome message
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() {
          messages.add(
            ChatMessage(
              text:
                  "Hey there! 👋 I'm Micky, your AI assistant. How can I help you today?",
              isUser: false,
              timestamp: DateTime.now(),
            ),
          );
        });
      }
    });
  }

  @override
  void dispose() {
    controller.dispose();
    scrollController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 300), () {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    setState(() {
      messages.add(
        ChatMessage(text: text, isUser: true, timestamp: DateTime.now()),
      );
      controller.clear();
      isTyping = true;
    });

    _scrollToBottom();

    // Simulate AI thinking
    await Future.delayed(const Duration(milliseconds: 800));

    final response = _getAIResponse(text.toLowerCase().trim());

    if (mounted) {
      setState(() {
        messages.add(
          ChatMessage(text: response, isUser: false, timestamp: DateTime.now()),
        );
        isTyping = false;
      });
      _scrollToBottom();
    }
  }

  String _getAIResponse(String input) {
    // Greetings
    if (_containsAny(input, ['hey', 'hi', 'hello', 'sup', 'yo'])) {
      return _randomChoice([
        "Hey! 😊 How's it going? What can I help you with?",
        "Hi there! Great to see you! What's on your mind?",
        "Hello! 👋 I'm here to help. What do you need?",
      ]);
    }

    if (_containsAny(input, ['good morning', 'morning'])) {
      return _randomChoice([
        "Good morning! ☀️ Hope you're having a great day! How can I assist you?",
        "Morning! Ready to make today productive? What can I do for you?",
      ]);
    }

    if (_containsAny(input, ['good afternoon', 'afternoon'])) {
      return "Good afternoon! How's your day going? Need any help?";
    }

    if (_containsAny(input, ['good evening', 'evening'])) {
      return "Good evening! 🌙 Winding down or still being productive? How can I help?";
    }

    if (_containsAny(input, ['good night', 'goodnight', 'night'])) {
      return "Good night! 😴 Sleep well and see you tomorrow!";
    }

    // How are you
    if (_containsAny(input, [
      'how are you',
      'how do you do',
      'whats up',
      "what's up",
    ])) {
      return _randomChoice([
        "I'm doing great, thanks for asking! 😊 Ready to help you with whatever you need!",
        "I'm fantastic! Always excited to chat with you. What's new with you?",
        "Doing well! More importantly, how can I make your day easier?",
      ]);
    }

    // Thanks
    if (_containsAny(input, ['thank', 'thanks', 'thank you', 'thx'])) {
      return _randomChoice([
        "You're very welcome! 😊 Happy to help anytime!",
        "No problem at all! That's what I'm here for!",
        "My pleasure! Let me know if you need anything else!",
      ]);
    }

    // Help/Support
    if (_containsAny(input, ['help', 'assist', 'support'])) {
      return "I'm here to help! I can:\n\n"
          "• Answer your questions 💬\n"
          "• Provide information 📚\n"
          "• Give recommendations 💡\n"
          "• Have a friendly chat 😊\n\n"
          "What would you like to know?";
    }

    // Profile related
    if (_containsAny(input, ['profile', 'account', 'settings'])) {
      return "You can manage your profile from the Settings page! "
          "Update your name, organization, phone number, or change your profile picture. "
          "Need help with something specific?";
    }

    // App features
    if (_containsAny(input, ['what can you do', 'features', 'capabilities'])) {
      return "I'm your personal AI assistant! 🤖 I can:\n\n"
          "• Chat with you about anything\n"
          "• Answer questions\n"
          "• Provide helpful information\n"
          "• Assist with app features\n"
          "• Keep you company! 😊\n\n"
          "Try asking me something!";
    }

    // Weather
    if (_containsAny(input, ['weather', 'temperature', 'forecast'])) {
      return "I don't have real-time weather data, but I'd recommend checking a weather app! "
          "Is there anything else I can help you with? 🌤️";
    }

    // Time
    if (_containsAny(input, ['time', 'date', 'today'])) {
      final now = DateTime.now();
      return "It's ${_formatTime(now)} on ${_formatDate(now)}. "
          "Anything else you'd like to know?";
    }

    // Jokes
    if (_containsAny(input, ['joke', 'funny', 'laugh'])) {
      return _randomChoice([
        "Why don't scientists trust atoms? Because they make up everything! 😄",
        "What do you call a bear with no teeth? A gummy bear! 🐻",
        "Why did the scarecrow win an award? He was outstanding in his field! 🌾",
        "What do you call a fake noodle? An impasta! 🍝",
      ]);
    }

    // About Micky
    if (_containsAny(input, ['who are you', 'what are you', 'your name'])) {
      return "I'm Micky, your friendly AI assistant! 🤖 I'm here to help you with "
          "questions, provide information, and have great conversations. "
          "Think of me as your helpful digital companion! 😊";
    }

    // Goodbye
    if (_containsAny(input, ['bye', 'goodbye', 'see you', 'later', 'cya'])) {
      return _randomChoice([
        "Goodbye! 👋 Come back anytime you need help!",
        "See you later! Have a wonderful day! 😊",
        "Bye! Don't hesitate to reach out if you need anything!",
      ]);
    }

    // Default responses
    return _randomChoice([
      "That's interesting! Tell me more about that. 🤔",
      "I'm still learning about that topic. Could you rephrase your question?",
      "Hmm, I'm not sure I fully understand. Can you explain that differently?",
      "That's a great question! While I don't have specific info on that, I'm here to chat about anything else! 😊",
      "I appreciate you sharing that! What else would you like to talk about?",
    ]);
  }

  bool _containsAny(String input, List<String> keywords) {
    return keywords.any((keyword) => input.contains(keyword));
  }

  String _randomChoice(List<String> options) {
    return options[DateTime.now().millisecond % options.length];
  }

  String _formatTime(DateTime time) {
    final hour = time.hour > 12
        ? time.hour - 12
        : (time.hour == 0 ? 12 : time.hour);
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: screenHeight * 0.85,
      decoration: BoxDecoration(
        color: darkBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF8B5CF6).withOpacity(0.2),
                  primaryTeal.withOpacity(0.2),
                ],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withOpacity(0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFF8B5CF6),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Micky AI Assistant',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Always here to help',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Messages
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FadeTransition(
                          opacity: _pulseController,
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: Color(0xFF8B5CF6),
                            size: 64,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Start a conversation!',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    physics: const BouncingScrollPhysics(),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      return _buildMessageBubble(messages[index]);
                    },
                  ),
          ),

          // Typing indicator
          if (isTyping)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildTypingDot(0),
                        const SizedBox(width: 4),
                        _buildTypingDot(1),
                        const SizedBox(width: 4),
                        _buildTypingDot(2),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Input
          Container(
            padding: EdgeInsets.only(
              left: 12,
              right: 12,
              top: 12,
              bottom: 12 + keyboardHeight,
            ),
            decoration: BoxDecoration(
              color: cardBg,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    style: const TextStyle(color: Colors.white),
                    maxLines: null,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _sendMessage,
                    decoration: InputDecoration(
                      hintText: 'Type your message...',
                      hintStyle: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                      ),
                      filled: true,
                      fillColor: darkBg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B5CF6), primaryTeal],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: primaryTeal.withOpacity(0.4),
                        blurRadius: 12,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                    onPressed: () => _sendMessage(controller.text),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingDot(int index) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final offset = (index * 0.2);
        final animation = Curves.easeInOut.transform(
          (((_pulseController.value + offset) % 1.0)),
        );
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: primaryTeal.withOpacity(0.3 + (animation * 0.7)),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }

  Widget _buildMessageBubble(ChatMessage message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: message.isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!message.isUser) ...[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6).withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFF8B5CF6),
                size: 16,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: message.isUser
                    ? const LinearGradient(
                        colors: [primaryTeal, Color(0xFF06B6D4)],
                      )
                    : null,
                color: message.isUser ? null : cardBg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(message.isUser ? 20 : 4),
                  bottomRight: Radius.circular(message.isUser ? 4 : 20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: (message.isUser ? primaryTeal : Colors.black)
                        .withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                message.text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
            ),
          ),
          if (message.isUser) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: primaryTeal.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person, color: primaryTeal, size: 16),
            ),
          ],
        ],
      ),
    );
  }
}

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}

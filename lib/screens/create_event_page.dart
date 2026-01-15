import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

class CreateEventPage extends StatefulWidget {
  const CreateEventPage({super.key});

  @override
  State<CreateEventPage> createState() => _CreateEventPageState();
}

class _CreateEventPageState extends State<CreateEventPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _earlyBirdPriceCtrl = TextEditingController();
  final _earlyBirdLimitCtrl = TextEditingController();

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  File? _eventImage;
  File? _trailerVideo;
  bool _isLoading = false;
  bool _isUploading = false;
  bool _hasEarlyBird = false;
  bool _isPremium = false;
  bool _isFree = true;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final user = FirebaseAuth.instance.currentUser;

  // Theme colors
  static const Color primaryOrange = Color(0xFFFF9B44);
  static const Color primaryTeal = Color(0xFF2DD4BF);
  static const Color darkBg = Color(0xFF1E293B);
  static const Color cardBg = Color(0xFF334155);
  static const Color premiumGold = Color(0xFFFFD700);

  final List<Map<String, dynamic>> categories = [
    {
      'name': 'Conference',
      'icon': Icons.business_center,
      'color': const Color(0xFF6366F1),
    },
    {
      'name': 'Workshop',
      'icon': Icons.construction,
      'color': const Color(0xFFEC4899),
    },
    {
      'name': 'Concert',
      'icon': Icons.music_note,
      'color': const Color(0xFFF59E0B),
    },
    {
      'name': 'Sports',
      'icon': Icons.sports_soccer,
      'color': const Color(0xFF10B981),
    },
    {
      'name': 'Party',
      'icon': Icons.celebration,
      'color': const Color(0xFFEF4444),
    },
    {
      'name': 'Other',
      'icon': Icons.more_horiz,
      'color': const Color(0xFF8B5CF6),
    },
  ];
  String _selectedCategory = 'Conference';

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _locationCtrl.dispose();
    _capacityCtrl.dispose();
    _priceCtrl.dispose();
    _earlyBirdPriceCtrl.dispose();
    _earlyBirdLimitCtrl.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() => _eventImage = File(image.path));
      }
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Failed to pick image', isError: true);
    }
  }

  Future<void> _pickTrailer() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? video = await picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 30),
      );

      if (video != null) {
        setState(() => _trailerVideo = File(video.path));
        if (!mounted) return;
        _showSnackBar('Trailer selected! (Max 30 seconds)', isError: false);
      }
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Failed to pick video', isError: true);
    }
  }

  Future<String?> _uploadFile(File file, String folder, String fileName) async {
    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child(folder)
          .child(user!.uid)
          .child(fileName);

      await storageRef.putFile(file);
      return await storageRef.getDownloadURL();
    } catch (e) {
      debugPrint('Upload error: $e');
      return null;
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: primaryTeal,
              onPrimary: Colors.white,
              surface: cardBg,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _selectTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: primaryTeal,
              onPrimary: Colors.white,
              surface: cardBg,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _createEvent() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null) {
      _showSnackBar('Please select a date', isError: true);
      return;
    }
    if (_selectedTime == null) {
      _showSnackBar('Please select a time', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? imageUrl;
      String? trailerUrl;

      setState(() => _isUploading = true);

      // Upload image
      if (_eventImage != null) {
        imageUrl = await _uploadFile(
          _eventImage!,
          'event_images',
          '${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
      }

      // Upload trailer
      if (_trailerVideo != null) {
        trailerUrl = await _uploadFile(
          _trailerVideo!,
          'event_trailers',
          '${DateTime.now().millisecondsSinceEpoch}.mp4',
        );
      }

      setState(() => _isUploading = false);

      // Calculate premium expiry (7 days from now if premium)
      DateTime? premiumUntil;
      if (_isPremium) {
        premiumUntil = DateTime.now().add(const Duration(days: 7));
      }

      // Create event
      await FirebaseFirestore.instance.collection('events').add({
        'title': _titleCtrl.text.trim(),
        'description': _descriptionCtrl.text.trim(),
        'date':
            '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}',
        'time': _selectedTime!.format(context),
        'location': _locationCtrl.text.trim(),
        'capacity': int.tryParse(_capacityCtrl.text.trim()) ?? 0,
        'category': _selectedCategory,
        'imageUrl': imageUrl,
        'trailerUrl': trailerUrl,
        'isFree': _isFree,
        'ticketPrice': _isFree
            ? 0
            : (double.tryParse(_priceCtrl.text.trim()) ?? 0),
        'price': _isFree ? 0 : (double.tryParse(_priceCtrl.text.trim()) ?? 0),
        'hasEarlyBird': _hasEarlyBird,
        'earlyBirdPrice': _hasEarlyBird
            ? (double.tryParse(_earlyBirdPriceCtrl.text.trim()) ?? 0)
            : null,
        'earlyBirdLimit': _hasEarlyBird
            ? (int.tryParse(_earlyBirdLimitCtrl.text.trim()) ?? 0)
            : null,
        'earlyBirdCount': 0,
        'isPremium': _isPremium,
        'premiumUntil': _isPremium ? Timestamp.fromDate(premiumUntil!) : null,
        'organizerId': user!.uid,
        'attendeeCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      _showSnackBar('Event created successfully! 🎉', isError: false);

      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('Failed to create event: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSnackBar(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : primaryTeal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Create Event',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildImageSection(),
                const SizedBox(height: 16),
                _buildTrailerSection(),
                const SizedBox(height: 24),
                _buildPremiumSection(),
                const SizedBox(height: 24),
                _buildCategorySection(),
                const SizedBox(height: 24),
                _buildTextField(
                  controller: _titleCtrl,
                  label: 'Event Title',
                  icon: Icons.event_rounded,
                  hint: 'e.g., Tech Conference 2024',
                  validator: (v) =>
                      v?.trim().isEmpty ?? true ? 'Title is required' : null,
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  controller: _descriptionCtrl,
                  label: 'Description',
                  icon: Icons.description_rounded,
                  hint: 'Tell people about your event...',
                  maxLines: 4,
                  validator: (v) => v?.trim().isEmpty ?? true
                      ? 'Description is required'
                      : null,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _buildDatePicker()),
                    const SizedBox(width: 16),
                    Expanded(child: _buildTimePicker()),
                  ],
                ),
                const SizedBox(height: 16),
                _buildLocationField(),
                const SizedBox(height: 16),
                _buildTextField(
                  controller: _capacityCtrl,
                  label: 'Max Capacity',
                  icon: Icons.people_rounded,
                  hint: 'e.g., 500',
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v?.trim().isEmpty ?? true) {
                      return 'Capacity is required';
                    }
                    if (int.tryParse(v!) == null) {
                      return 'Enter valid number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                _buildPricingSection(),
                if (_hasEarlyBird) ...[
                  const SizedBox(height: 16),
                  _buildEarlyBirdSection(),
                ],
                const SizedBox(height: 32),
                _buildCreateButton(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImageSection() {
    return GestureDetector(
      onTap: _isUploading ? null : _pickImage,
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: primaryTeal.withValues(alpha: 0.3),
            width: 2,
          ),
          image: _eventImage != null
              ? DecorationImage(
                  image: FileImage(_eventImage!),
                  fit: BoxFit.cover,
                )
              : null,
        ),
        child: _eventImage == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add_photo_alternate_rounded,
                    size: 40,
                    color: primaryTeal,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add Cover Image',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 14,
                    ),
                  ),
                ],
              )
            : Stack(
                children: [
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.edit,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildTrailerSection() {
    return GestureDetector(
      onTap: _isUploading ? null : _pickTrailer,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: primaryOrange.withValues(alpha: 0.3),
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primaryOrange.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.video_library_rounded,
                color: primaryOrange,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Event Trailer',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _trailerVideo != null
                        ? '✅ Video selected'
                        : 'Add 30s preview video (optional)',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: primaryOrange),
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            premiumGold.withValues(alpha: 0.2),
            primaryOrange.withValues(alpha: 0.2),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: premiumGold.withValues(alpha: 0.4), width: 2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.star_rounded, color: premiumGold, size: 28),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Premium Feature',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Switch(
                value: _isPremium,
                onChanged: (v) => setState(() => _isPremium = v),
                activeTrackColor: premiumGold.withValues(alpha: 0.5),
                activeColor: premiumGold,
              ),
            ],
          ),
          if (_isPremium) ...[
            const SizedBox(height: 12),
            Text(
              '✨ Your event will be featured at the top for 7 days!',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPricingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Free Event',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Switch(
              value: _isFree,
              onChanged: (v) {
                setState(() {
                  _isFree = v;
                  if (v) {
                    _hasEarlyBird = false;
                  }
                });
              },
              activeTrackColor: primaryTeal.withValues(alpha: 0.5),
              activeColor: primaryTeal,
            ),
          ],
        ),
        if (!_isFree) ...[
          const SizedBox(height: 16),
          _buildTextField(
            controller: _priceCtrl,
            label: 'Ticket Price (KSH)',
            icon: Icons.attach_money,
            hint: 'e.g., 2500',
            keyboardType: TextInputType.number,
            validator: (v) {
              if (!_isFree && (v?.trim().isEmpty ?? true)) {
                return 'Price required';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Early Bird Offer',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Switch(
                value: _hasEarlyBird,
                onChanged: (v) => setState(() => _hasEarlyBird = v),
                activeTrackColor: primaryOrange.withValues(alpha: 0.5),
                activeColor: primaryOrange,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildEarlyBirdSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: primaryOrange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primaryOrange.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.local_offer_rounded, color: primaryOrange, size: 20),
              SizedBox(width: 8),
              Text(
                'Early Bird Special',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _earlyBirdPriceCtrl,
            label: 'Discounted Price (KSH)',
            icon: Icons.discount_rounded,
            hint: 'e.g., 1500',
            keyboardType: TextInputType.number,
            validator: (v) {
              if (_hasEarlyBird && (v?.trim().isEmpty ?? true)) {
                return 'Price required';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _earlyBirdLimitCtrl,
            label: 'For First',
            icon: Icons.people_outline,
            hint: 'e.g., 100',
            keyboardType: TextInputType.number,
            validator: (v) {
              if (_hasEarlyBird && (v?.trim().isEmpty ?? true)) {
                return 'Limit required';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Event Category',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: categories.map((category) {
            final isSelected = _selectedCategory == category['name'];
            return GestureDetector(
              onTap: () => setState(() => _selectedCategory = category['name']),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? category['color'] : cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? category['color']
                        : Colors.white.withValues(alpha: 0.2),
                    width: 2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(category['icon'], color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      category['name'],
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDatePicker() {
    return GestureDetector(
      onTap: _selectDate,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 16,
                  color: primaryTeal.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 8),
                Text(
                  'Date',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _selectedDate != null
                  ? '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}'
                  : 'Select date',
              style: TextStyle(
                color: _selectedDate != null
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.5),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimePicker() {
    return GestureDetector(
      onTap: _selectTime,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.access_time,
                  size: 16,
                  color: primaryTeal.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 8),
                Text(
                  'Time',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _selectedTime != null
                  ? _selectedTime!.format(context)
                  : 'Select time',
              style: TextStyle(
                color: _selectedTime != null
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.5),
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
        prefixIcon: Icon(icon, color: primaryTeal.withValues(alpha: 0.7)),
        filled: true,
        fillColor: cardBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: primaryTeal.withValues(alpha: 0.5),
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
      ),
    );
  }

  Widget _buildCreateButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _createEvent,
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryOrange,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
        child: _isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_circle_outline, size: 24),
                  SizedBox(width: 12),
                  Text(
                    'Create Event',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLocationField() {
    return Column(
      children: [
        _buildTextField(
          controller: _locationCtrl,
          label: 'Location',
          icon: Icons.location_on_rounded,
          hint: 'e.g., Nairobi Convention Center',
          validator: (v) =>
              v?.trim().isEmpty ?? true ? 'Location is required' : null,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            _showSnackBar(
              'Map picker coming soon! For now, type the address.',
              isError: false,
            );
          },
          icon: const Icon(Icons.map_rounded),
          label: const Text('Pick from Map'),
          style: OutlinedButton.styleFrom(
            foregroundColor: primaryTeal,
            side: BorderSide(color: primaryTeal.withValues(alpha: 0.5)),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }
}

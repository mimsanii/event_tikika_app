import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_plus/share_plus.dart';
import 'add_attendee_page.dart';
import 'qr_scanner_page.dart';
import 'attendee_list_page.dart';

class EventDetailsPage extends StatefulWidget {
  final String eventId;

  const EventDetailsPage({super.key, required this.eventId});

  @override
  State<EventDetailsPage> createState() => _EventDetailsPageState();
}

class _EventDetailsPageState extends State<EventDetailsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic>? _eventData;
  bool _isLoading = true;
  String _error = '';

  // Stats
  int _totalRegistered = 0;
  int _checkedIn = 0;
  int _notCheckedIn = 0;

  // Colors
  static const Color primaryOrange = Color(0xFFFF9B44);
  static const Color primaryTeal = Color(0xFF2DD4BF);
  static const Color darkBg = Color(0xFF1E293B);
  static const Color cardBg = Color(0xFF334155);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadEventData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadEventData() async {
    try {
      setState(() {
        _isLoading = true;
        _error = '';
      });

      // Fetch event data
      final eventDoc = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .get();

      if (!eventDoc.exists) {
        setState(() {
          _error = 'Event not found';
          _isLoading = false;
        });
        return;
      }

      // Get attendees count
      final attendeesSnapshot = await FirebaseFirestore.instance
          .collection('attendees')
          .where('eventId', isEqualTo: widget.eventId)
          .get();

      final checkedInCount = attendeesSnapshot.docs
          .where((doc) => doc.data()['checkedIn'] == true)
          .length;

      setState(() {
        _eventData = eventDoc.data();
        _totalRegistered = attendeesSnapshot.docs.length;
        _checkedIn = checkedInCount;
        _notCheckedIn = _totalRegistered - _checkedIn;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Error loading event: $e';
        _isLoading = false;
      });
    }
  }

  void _shareEvent() {
    if (_eventData != null) {
      final title = _eventData!['title'] ?? 'Event';
      final date = _eventData!['date'] ?? '';
      final location = _eventData!['location'] ?? '';

      Share.share(
        '🎉 Join me at $title!\n'
        '📅 $date\n'
        '📍 $location\n'
        '\nEvent ID: ${widget.eventId}',
        subject: title,
      );
    }
  }

  void _addAttendeeManually() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddAttendeePage(eventId: widget.eventId),
      ),
    );

    if (result == true) {
      _loadEventData(); // Refresh data
    }
  }

  void _scanQRCode() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QRScannerPage(eventId: widget.eventId),
      ),
    ).then((_) {
      // Refresh stats when returning from scanner
      _loadEventData();
    });
  }

  void _viewReport() {
    // Navigate to Reports page (will be created next)
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Reports page coming soon!'),
        backgroundColor: primaryOrange,
      ),
    );
  }

  void _viewAttendeeList() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AttendeeListPage(
          eventId: widget.eventId,
          eventTitle: _eventData?['title'] ?? 'Event',
        ),
      ),
    ).then((_) {
      // Refresh stats when returning
      _loadEventData();
    });
  }

  Future<void> _deleteEvent() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardBg,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 12),
            Text('Delete Event?', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: const Text(
          'This action cannot be undone. All attendee data will be permanently deleted.',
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
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      // Delete all attendees first
      final attendeesSnapshot = await FirebaseFirestore.instance
          .collection('attendees')
          .where('eventId', isEqualTo: widget.eventId)
          .get();

      for (var doc in attendeesSnapshot.docs) {
        await doc.reference.delete();
      }

      // Delete the event
      await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .delete();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Event deleted successfully'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, true); // Return to home page
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkBg,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryTeal))
          : _error.isNotEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(_error, style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _loadEventData,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : CustomScrollView(
              slivers: [
                // App Bar with Cover Image
                SliverAppBar(
                  expandedHeight: 250,
                  pinned: true,
                  backgroundColor: darkBg,
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.share, color: Colors.white),
                      onPressed: _shareEvent,
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert, color: Colors.white),
                      onPressed: () {},
                    ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Cover Image
                        if (_eventData?['imageUrl'] != null)
                          Image.network(
                            _eventData!['imageUrl'],
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [primaryTeal, primaryOrange],
                                  ),
                                ),
                              );
                            },
                          )
                        else
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [primaryTeal, primaryOrange],
                              ),
                            ),
                          ),

                        // Gradient Overlay
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                darkBg.withValues(alpha: 0.8),
                              ],
                            ),
                          ),
                        ),

                        // Event Info at Bottom
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 16,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Premium Badge
                              if (_eventData?['isPremium'] == true)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.amber,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.star,
                                        size: 16,
                                        color: Colors.black,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Featured',
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 8),

                              // Title
                              Text(
                                _eventData?['title'] ?? 'Untitled Event',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),

                              // Category
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: primaryTeal.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _eventData?['category'] ?? 'General',
                                  style: const TextStyle(
                                    color: primaryTeal,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Content
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      // Stats Cards
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildStatCard(
                                'Total',
                                _totalRegistered.toString(),
                                Icons.people,
                                primaryTeal,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                'Checked In',
                                _checkedIn.toString(),
                                Icons.check_circle,
                                Colors.green,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildStatCard(
                                'Pending',
                                _notCheckedIn.toString(),
                                Icons.pending,
                                primaryOrange,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Action Buttons
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _addAttendeeManually,
                                    icon: const Icon(Icons.person_add),
                                    label: const Text('Add Attendee'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryTeal,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _scanQRCode,
                                    icon: const Icon(Icons.qr_code_scanner),
                                    label: const Text('Scan QR'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryOrange,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _viewAttendeeList,
                                    icon: const Icon(Icons.list),
                                    label: const Text('View All'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: primaryTeal,
                                      side: const BorderSide(
                                        color: primaryTeal,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _viewReport,
                                    icon: const Icon(Icons.analytics),
                                    label: const Text('Report'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: primaryTeal,
                                      side: const BorderSide(
                                        color: primaryTeal,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Tabs
                      Container(
                        color: cardBg,
                        child: TabBar(
                          controller: _tabController,
                          indicatorColor: primaryTeal,
                          labelColor: primaryTeal,
                          unselectedLabelColor: Colors.grey,
                          tabs: const [
                            Tab(text: 'Overview'),
                            Tab(text: 'Attendees'),
                            Tab(text: 'Check-In'),
                          ],
                        ),
                      ),

                      // Tab Views
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.6,
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildOverviewTab(),
                            _buildAttendeesTab(),
                            _buildCheckInTab(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: Colors.grey[400], fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Date & Time
          _buildInfoCard(
            Icons.calendar_today,
            'Date & Time',
            '${_eventData?['date'] ?? 'N/A'} at ${_eventData?['time'] ?? 'N/A'}',
          ),
          const SizedBox(height: 12),

          // Location
          _buildInfoCard(
            Icons.location_on,
            'Location',
            _eventData?['location'] ?? 'N/A',
          ),
          const SizedBox(height: 12),

          // Category
          _buildInfoCard(
            Icons.category,
            'Category',
            _eventData?['category'] ?? 'General',
          ),
          const SizedBox(height: 12),

          // Capacity
          _buildInfoCard(
            Icons.group,
            'Max Capacity',
            _eventData?['capacity']?.toString() ?? 'Unlimited',
          ),
          const SizedBox(height: 12),

          // Price Info
          if (_eventData?['isFree'] == false) ...[
            _buildInfoCard(
              Icons.payments,
              'Ticket Price',
              'KSH ${_eventData?['ticketPrice'] ?? _eventData?['price'] ?? '0'}',
            ),
            const SizedBox(height: 12),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.celebration, color: Colors.green),
                  SizedBox(width: 12),
                  Text(
                    'FREE EVENT',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Early Bird Info
          if (_eventData?['hasEarlyBird'] == true) ...[
            Container(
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
                      Icon(Icons.local_fire_department, color: primaryOrange),
                      SizedBox(width: 8),
                      Text(
                        'Early Bird Offer',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'KSH ${_eventData?['earlyBirdPrice']} for first ${_eventData?['earlyBirdLimit']} attendees',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${(_eventData?['earlyBirdLimit'] ?? 0) - (_eventData?['earlyBirdCount'] ?? 0)} spots remaining',
                    style: const TextStyle(
                      color: primaryOrange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Trailer Info
          if (_eventData?['trailerUrl'] != null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primaryTeal.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryTeal.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.play_circle_outline, color: primaryTeal, size: 32),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Event Trailer Available',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: primaryTeal),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Premium Badge
          if (_eventData?['isPremium'] == true) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.amber.withValues(alpha: 0.2),
                    primaryOrange.withValues(alpha: 0.2),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.star_rounded, color: Colors.amber, size: 28),
                  SizedBox(width: 12),
                  Text(
                    'Featured Event',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Description
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Description',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _eventData?['description'] ?? 'No description provided.',
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Delete Button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _deleteEvent,
              icon: const Icon(Icons.delete_forever),
              label: const Text('Delete Event'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primaryTeal.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: primaryTeal),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(color: Colors.grey[400], fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendeesTab() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('attendees')
          .where('eventId', isEqualTo: widget.eventId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: primaryTeal),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.people_outline, size: 64, color: Colors.grey[600]),
                const SizedBox(height: 16),
                Text(
                  'No attendees yet',
                  style: TextStyle(color: Colors.grey[400], fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'Add your first attendee to get started!',
                  style: TextStyle(color: Colors.grey[600], fontSize: 14),
                ),
              ],
            ),
          );
        }

        final attendees = snapshot.data!.docs;

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: attendees.length,
          itemBuilder: (context, index) {
            final attendee = attendees[index].data() as Map<String, dynamic>;
            final isCheckedIn = attendee['checkedIn'] ?? false;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isCheckedIn
                      ? Colors.green.withValues(alpha: 0.3)
                      : Colors.grey.withValues(alpha: 0.2),
                ),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isCheckedIn
                      ? Colors.green.withValues(alpha: 0.2)
                      : primaryTeal.withValues(alpha: 0.2),
                  child: Icon(
                    isCheckedIn ? Icons.check_circle : Icons.person,
                    color: isCheckedIn ? Colors.green : primaryTeal,
                  ),
                ),
                title: Text(
                  attendee['name'] ?? 'Unknown',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (attendee['email'] != null)
                      Text(
                        attendee['email'],
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                    if (attendee['phone'] != null)
                      Text(
                        attendee['phone'],
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isCheckedIn
                        ? Colors.green.withValues(alpha: 0.2)
                        : primaryOrange.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isCheckedIn ? 'Checked In' : 'Pending',
                    style: TextStyle(
                      color: isCheckedIn ? Colors.green : primaryOrange,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCheckInTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: primaryTeal.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.qr_code_scanner,
                size: 100,
                color: primaryTeal,
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              'Quick Check-In',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Scan attendee QR codes to check them in instantly',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[400], fontSize: 16),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _scanQRCode,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Start Scanning'),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryTeal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

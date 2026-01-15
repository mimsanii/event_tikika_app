import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final user = FirebaseAuth.instance.currentUser;

  String? _selectedEventId;
  String? _selectedEventTitle;
  DateTimeRange? _dateRange;

  bool _isLoading = false;
  bool _isExporting = false;

  int _totalEvents = 0;
  int _totalAttendees = 0;
  int _checkedInCount = 0;
  double _checkInRate = 0.0;

  List<Map<String, dynamic>> _attendeeData = [];
  Map<String, int> _checkInsByDate = {};

  // Theme colors
  static const Color primaryOrange = Color(0xFFFF9B44);
  static const Color primaryTeal = Color(0xFF2DD4BF);
  static const Color darkBg = Color(0xFF1E293B);
  static const Color cardBg = Color(0xFF334155);

  @override
  void initState() {
    super.initState();
    _loadTotalEvents();
  }

  Future<void> _loadTotalEvents() async {
    try {
      final eventsSnapshot = await FirebaseFirestore.instance
          .collection('events')
          .where('organizerId', isEqualTo: user?.uid)
          .get();

      if (mounted) {
        setState(() => _totalEvents = eventsSnapshot.docs.length);
      }
    } catch (e) {
      debugPrint('Error loading events: $e');
    }
  }

  Future<void> _loadEventData() async {
    if (_selectedEventId == null) return;

    setState(() => _isLoading = true);

    try {
      final attendeesSnapshot = await FirebaseFirestore.instance
          .collection('attendees')
          .where('eventId', isEqualTo: _selectedEventId)
          .get();

      final attendees = attendeesSnapshot.docs
          .map((doc) => {...doc.data(), 'id': doc.id})
          .toList();

      final checkedIn = attendees.where((a) => a['checkedIn'] == true).length;
      final rate = attendees.isNotEmpty
          ? (checkedIn / attendees.length) * 100
          : 0.0;

      // Group check-ins by date
      final checkInsByDate = <String, int>{};
      for (var attendee in attendees) {
        if (attendee['checkedIn'] == true && attendee['checkInTime'] != null) {
          final timestamp = attendee['checkInTime'] as Timestamp;
          final date = DateFormat('MMM dd').format(timestamp.toDate());
          checkInsByDate[date] = (checkInsByDate[date] ?? 0) + 1;
        }
      }

      if (mounted) {
        setState(() {
          _attendeeData = attendees;
          _totalAttendees = attendees.length;
          _checkedInCount = checkedIn;
          _checkInRate = rate;
          _checkInsByDate = checkInsByDate;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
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
      setState(() => _dateRange = picked);
      _loadEventData();
    }
  }

  Future<void> _exportCSV() async {
    if (_attendeeData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No data to export'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isExporting = true);

    try {
      // Create CSV data
      List<List<dynamic>> rows = [
        [
          'Name',
          'Email',
          'Phone',
          'QR Code',
          'Checked In',
          'Check-In Time',
          'Registered At',
        ],
      ];

      for (var attendee in _attendeeData) {
        final checkInTime = attendee['checkInTime'] as Timestamp?;
        final registeredAt = attendee['registeredAt'] as Timestamp?;

        rows.add([
          attendee['name'] ?? '',
          attendee['email'] ?? '',
          attendee['phone'] ?? '',
          attendee['qrCode'] ?? '',
          attendee['checkedIn'] == true ? 'Yes' : 'No',
          checkInTime != null
              ? DateFormat('yyyy-MM-dd HH:mm').format(checkInTime.toDate())
              : '',
          registeredAt != null
              ? DateFormat('yyyy-MM-dd HH:mm').format(registeredAt.toDate())
              : '',
        ]);
      }

      // Convert to CSV
      String csv = const ListToCsvConverter().convert(rows);

      // Save file
      final directory = await getApplicationDocumentsDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final file = File('${directory.path}/attendees_$timestamp.csv');
      await file.writeAsString(csv);

      setState(() => _isExporting = false);

      // Share file
      if (!mounted) return;
      await Share.shareXFiles(
        [XFile(file.path)],
        subject: '$_selectedEventTitle - Attendee Report',
        text: 'Attendee report for $_selectedEventTitle',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ CSV exported successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      setState(() => _isExporting = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error exporting CSV: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _exportPDF() async {
    // PDF export placeholder - would require pdf package
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('PDF export coming soon! Use CSV for now.'),
        backgroundColor: primaryOrange,
      ),
    );
  }

  Future<void> _shareReport() async {
    if (_selectedEventTitle == null) return;

    final report =
        '''
📊 Event Report: $_selectedEventTitle

📈 Statistics:
• Total Attendees: $_totalAttendees
• Checked In: $_checkedInCount
• Pending: ${_totalAttendees - _checkedInCount}
• Check-In Rate: ${_checkInRate.toStringAsFixed(1)}%

📅 Generated: ${DateFormat('MMM dd, yyyy').format(DateTime.now())}

Created with EventTikik
''';

    await Share.share(report, subject: 'Event Report - $_selectedEventTitle');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkBg,
      appBar: AppBar(
        backgroundColor: cardBg,
        elevation: 0,
        title: const Text(
          'Reports & Analytics',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Event Selector
            _buildEventSelector(),

            const SizedBox(height: 16),

            // Date Range Picker
            _buildDateRangePicker(),

            if (_selectedEventId != null) ...[
              const SizedBox(height: 24),

              // Stats Cards
              _buildStatsCards(),

              const SizedBox(height: 24),

              // Chart
              if (_checkInsByDate.isNotEmpty) ...[
                _buildChart(),
                const SizedBox(height: 24),
              ],

              // Export Buttons
              _buildExportButtons(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEventSelector() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('events')
          .where('organizerId', isEqualTo: user?.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox.shrink();
        }

        final events = snapshot.data!.docs;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select Event',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: darkBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: primaryTeal.withValues(alpha: 0.3)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _selectedEventId,
                    hint: const Text(
                      'Choose an event...',
                      style: TextStyle(color: Colors.white54),
                    ),
                    dropdownColor: cardBg,
                    icon: const Icon(Icons.arrow_drop_down, color: primaryTeal),
                    items: events.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return DropdownMenuItem(
                        value: doc.id,
                        child: Text(
                          data['title'] ?? 'Untitled',
                          style: const TextStyle(color: Colors.white),
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      final selectedDoc = events.firstWhere(
                        (doc) => doc.id == value,
                      );
                      final data = selectedDoc.data() as Map<String, dynamic>;
                      setState(() {
                        _selectedEventId = value;
                        _selectedEventTitle = data['title'];
                      });
                      _loadEventData();
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDateRangePicker() {
    return GestureDetector(
      onTap: _selectDateRange,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primaryOrange.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.date_range, color: primaryOrange),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Date Range',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _dateRange != null
                        ? '${DateFormat('MMM dd').format(_dateRange!.start)} - ${DateFormat('MMM dd, yyyy').format(_dateRange!.end)}'
                        : 'Select date range (optional)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: primaryTeal),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsCards() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: primaryTeal));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Overview',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                'Total Events',
                _totalEvents.toString(),
                Icons.event,
                primaryTeal,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                'Total Attendees',
                _totalAttendees.toString(),
                Icons.people,
                primaryOrange,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                'Checked In',
                _checkedInCount.toString(),
                Icons.check_circle,
                Colors.green,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                'Check-In Rate',
                '${_checkInRate.toStringAsFixed(1)}%',
                Icons.analytics,
                Colors.blue,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.2), color.withValues(alpha: 0.05)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildChart() {
    final sortedEntries = _checkInsByDate.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Check-Ins Over Time',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY:
                    (sortedEntries
                                .map((e) => e.value)
                                .reduce((a, b) => a > b ? a : b) +
                            2)
                        .toDouble(),
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() >= sortedEntries.length) {
                          return const Text('');
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            sortedEntries[value.toInt()].key,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toInt().toString(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 1,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: Colors.white.withValues(alpha: 0.1),
                      strokeWidth: 1,
                    );
                  },
                ),
                borderData: FlBorderData(show: false),
                barGroups: sortedEntries.asMap().entries.map((entry) {
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: [
                      BarChartRodData(
                        toY: entry.value.value.toDouble(),
                        gradient: LinearGradient(
                          colors: [primaryTeal, primaryOrange],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        width: 20,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Export Options',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isExporting ? null : _exportCSV,
            icon: _isExporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(Icons.file_download),
            label: Text(_isExporting ? 'Exporting...' : 'Export CSV'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryTeal,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _exportPDF,
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Export PDF'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryOrange,
                  side: const BorderSide(color: primaryOrange),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _shareReport,
                icon: const Icon(Icons.share),
                label: const Text('Share Report'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryTeal,
                  side: const BorderSide(color: primaryTeal),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

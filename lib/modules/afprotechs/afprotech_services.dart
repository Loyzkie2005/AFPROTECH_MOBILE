import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'afprotech_qr_attendance.dart';
import 'service/afprotech_api_service.dart';
import '../../services/user_session.dart';

class AfprotechServicesScreen extends StatelessWidget {
  const AfprotechServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const navyBlue = Color(0xFF000080);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // EVENTS: orange
              Flexible(
                child: _serviceMenuCard(
                  context: context,
                  icon: FontAwesomeIcons.calendarDays,
                  label: 'Events',
                  color: Colors.orange, // Orange
                  onTap: () {
                    _showEventsModal(context);
                  },
                ),
              ),
              const SizedBox(width: 18),
              Flexible(
                child: _serviceMenuCard(
                  context: context,
                  icon: FontAwesomeIcons.idBadge,
                  label: 'Attendance',
                  color: navyBlue,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const QrScannerPage(),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // RECORDS: green
              Flexible(
                child: _serviceMenuCard(
                  context: context,
                  icon: FontAwesomeIcons.chartColumn,
                  label: 'Records',
                  color: const Color(0xFF4CAF50), // Green
                  onTap: () {
                    _showRecordsModal(context);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _serviceMenuCard({
  required BuildContext context,
  required IconData icon,
  required String label,
  required Color color,
  VoidCallback? onTap,
  IconData? qrIcon, // Add optional qrIcon
}) {
  return Container(
    margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 5),
    constraints: const BoxConstraints(
      maxWidth: 155,
      minWidth: 120,
      maxHeight: 155,
      minHeight: 120,
    ),
    child: AspectRatio(
      aspectRatio: 1.0,
      child: Material(
        color: Colors.white, // solid white background for the card
        borderRadius: BorderRadius.circular(16),
        elevation: 12,
        shadowColor: Colors.black26.withOpacity(0.07),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE0E0E0), width: 1.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: color, // solid color, no blur/opacity
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(17),
                        child: FaIcon(icon, color: Colors.white, size: 32),
                      ),
                      const SizedBox(height: 10),
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                if (qrIcon != null)
                  Positioned(
                    bottom: 12,
                    right: 18,
                    child: Icon(qrIcon, color: color, size: 28),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

// Events Modal Function
void _showEventsModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _EventsModalContent(),
  );
}

// Records Modal Function
void _showRecordsModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Container(
      height: MediaQuery.of(sheetContext).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Records',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4CAF50),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          // Content - 3 Containers
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  // My Orders Container
                  _buildRecordCard(
                    context: sheetContext,
                    title: 'Orders History',
                    subtitle: 'Orders from your product made',
                    icon: FontAwesomeIcons.receipt,
                    color: const Color(0xFF4CAF50),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _showMyOrdersModal(context);
                    },
                  ),
                  const SizedBox(height: 16),
                  

                  
                  // Team Product Share Container
                  _buildRecordCard(
                    context: sheetContext,
                    title: 'Team Product Share',
                    subtitle: 'Your share from team products',
                    icon: FontAwesomeIcons.handHoldingDollar,
                    color: const Color(0xFF009688),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _showTeamShareModal(context);
                    },
                  ),

                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// Events Modal Content Widget
class _EventsModalContent extends StatefulWidget {
  @override
  State<_EventsModalContent> createState() => _EventsModalContentState();
}

class _EventsModalContentState extends State<_EventsModalContent> {
  List<Map<String, dynamic>> _events = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final events = await AfprotechApiService.getEvents();
      setState(() {
        _events = events;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Events',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  if (_isLoading)
                    _buildLoadingContainer()
                  else if (_errorMessage != null)
                    _buildErrorContainer()
                  else if (_events.isEmpty)
                    _buildEmptyContainer()
                  else
                    ..._events.map((event) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _buildEventCard(event),
                    )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            color: Colors.orange,
          ),
          const SizedBox(height: 16),
          Text(
            "Loading Events...",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Colors.red[400],
          ),
          const SizedBox(height: 16),
          Text(
            "Failed to Load Events",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _errorMessage ?? "Unknown error occurred",
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[500],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadEvents,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
            child: const Text("Retry"),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.event_note,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            "No Events Available",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Check back later for upcoming events",
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(Map<String, dynamic> event) {
    final title = event['event_title'] ?? 'Untitled Event';
    final description = event['event_description'] ?? '';
    final startDate = event['start_date'];
    final status = event['event_status'] ?? 'Upcoming';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const FaIcon(
                  FontAwesomeIcons.calendarDays,
                  color: Colors.orange,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                "EVENT",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              _buildStatusBadge(status),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 2,
            width: double.infinity,
            decoration: const BoxDecoration(color: Colors.orange),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          if (startDate != null) ...[
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 16, color: Colors.orange),
                const SizedBox(width: 8),
                Text(
                  _formatDate(startDate),
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (event['event_location'] != null && event['event_location'].toString().isNotEmpty) ...[
            Row(
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    event['event_location'],
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          if (description.isNotEmpty)
            Text(
              description,
              style: TextStyle(
                fontSize: 15,
                color: Colors.black.withOpacity(0.8),
                height: 1.5,
                letterSpacing: 0.2,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color backgroundColor;
    Color textColor;
    
    switch (status.toLowerCase()) {
      case 'ongoing':
        backgroundColor = Colors.green;
        textColor = Colors.white;
        break;
      case 'finished':
        backgroundColor = Colors.grey;
        textColor = Colors.white;
        break;
      case 'cancelled':
        backgroundColor = Colors.red;
        textColor = Colors.white;
        break;
      case 'upcoming':
      default:
        backgroundColor = Colors.blue;
        textColor = Colors.white;
        break;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Date TBA';
    try {
      final date = DateTime.parse(dateString);
      final months = [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December'
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return 'Date TBA';
    }
  }
}

// Helper widget for record cards
Widget _buildRecordCard({
  required BuildContext context,
  required String title,
  required String subtitle,
  required IconData icon,
  required Color color,
  VoidCallback? onTap,
}) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: FaIcon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Icon(
                Icons.arrow_forward_ios,
                size: 12,
                color: Colors.grey[400],
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

// My Orders Modal
void _showMyOrdersModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _MyOrdersModalContent(),
  );
}

class _MyOrdersModalContent extends StatefulWidget {
  @override
  State<_MyOrdersModalContent> createState() => _MyOrdersModalContentState();
}

class _MyOrdersModalContentState extends State<_MyOrdersModalContent> {
  List<Map<String, dynamic>> _orders = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final studentId = UserSession.studentId;
      print('🛒 Loading orders for student ID: $studentId');
      
      if (studentId == null || studentId.isEmpty) {
        // If user session is empty, try to get from controller
        // This is a fallback
        throw Exception('User ID not found. Please login again.');
      }
      
      final orders = await AfprotechApiService.getUserOrders(studentId, type: 'student_bought');
      print('🛒 Orders loaded: ${orders.length} orders found');
      
      setState(() {
        _orders = orders;
        _isLoading = false;
      });
    } catch (e) {
      print('🛒 Error loading orders: $e');
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'pending':
        return Colors.blue;
      case 'preparing':
      case 'ready':
      case 'confirmed':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Date TBA';
    try {
      final date = DateTime.parse(dateString);
      final months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Orders History',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4CAF50),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  if (_isLoading)
                    _buildLoadingContainer()
                  else if (_errorMessage != null)
                    _buildErrorContainer()
                  else if (_orders.isEmpty)
                    _buildEmptyContainer()
                  else
                    ..._orders.map((order) {
                      final status = order['order_status'] ?? 'Unknown';
                      final groupMembersDetails = order['group_members_details'] as List<dynamic>? ?? [];
                      final groupMembers = groupMembersDetails.map((member) => {
                        'id': member['id'],
                        'name': member['name'],
                      }).toList();
                      
                      // Enhanced product name fallback
                      String productName = order['product_name']?.toString() ?? '';
                      if (productName.isEmpty || productName == 'null' || productName == 'Unknown Product') {
                        productName = 'Product #${order['product_id'] ?? 'Unknown'}';
                      }
                      
                      return _buildOrderCard(
                        orderNumber: order['order_number'] ?? 'ORD#${order['order_id']}',
                        productName: productName,
                        quantity: int.tryParse(order['quantity'].toString()) ?? 1,
                        total: '₱${double.tryParse(order['total_price'].toString())?.toStringAsFixed(2) ?? '0.00'}',
                        status: status.substring(0, 1).toUpperCase() + status.substring(1),
                        statusColor: _getStatusColor(status),
                        date: _formatDate(order['order_date'] ?? order['created_at']),
                        buyerName: order['buyer_name'],
                        creatorName: order['creator_name'],
                        groupMembers: groupMembers.cast<Map<String, dynamic>>(),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF4CAF50)),
          const SizedBox(height: 16),
          Text("Loading Orders...", style: TextStyle(color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildErrorContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.red[400]),
          const SizedBox(height: 16),
          Text("Failed to Load Orders", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[600])),
          const SizedBox(height: 8),
          Text(_errorMessage ?? "Unknown error", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[500])),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadOrders,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4CAF50), foregroundColor: Colors.white),
            child: const Text("Retry"),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(FontAwesomeIcons.receipt, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text("No Orders Found", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[600])),
          const SizedBox(height: 8),
          Text("You haven't placed any orders yet.", style: TextStyle(color: Colors.grey[500])),
        ],
      ),
    );
  }
}


class _TeamShareModalContent extends StatefulWidget {
  @override
  State<_TeamShareModalContent> createState() => _TeamShareModalContentState();
}

class _TeamShareModalContentState extends State<_TeamShareModalContent> {
  List<Map<String, dynamic>> _teamShares = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadTeamShares();
  }

  Future<void> _loadTeamShares() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final studentId = UserSession.studentId;
      if (studentId == null || studentId.isEmpty) {
        throw Exception('User ID not found. Please login again.');
      }
      
      final teamShares = await AfprotechApiService.getTeamShares(studentId);
      setState(() {
        _teamShares = teamShares;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Date TBA';
    try {
      final date = DateTime.parse(dateString);
      final months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Team Product Share',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF009688),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  if (_isLoading)
                    _buildLoadingContainer()
                  else if (_errorMessage != null)
                    _buildErrorContainer()
                  else if (_teamShares.isEmpty)
                    _buildEmptyContainer()
                  else
                    ..._teamShares.map((teamShare) {
                      // Use member names if available, otherwise fall back to IDs
                      final memberNames = teamShare['member_names'] as List<dynamic>? ?? [];
                      final members = memberNames.isNotEmpty 
                          ? memberNames.map((name) => name.toString()).toList()
                          : (teamShare['group_members'] ?? '').toString().split(',').cast<String>().where((m) => m.trim().isNotEmpty).toList();
                      final memberCount = members.length;
                      final totalPrice = double.tryParse(teamShare['product_price']?.toString() ?? '0') ?? 0.0;
                      // Include creator in the total count (members + 1 for creator)
                      final totalMembers = memberCount + 1;
                      final sharePerMember = totalMembers > 0 ? totalPrice / totalMembers : totalPrice;
                      
                      return _buildTeamShareCard(
                        studentName: teamShare['student_name'] ?? 'Unknown Student',
                        productName: teamShare['product_name'] ?? 'Unknown Product',
                        totalPrice: '₱${totalPrice.toStringAsFixed(2)}',
                        yourShare: '₱${sharePerMember.toStringAsFixed(2)}',
                        teamMembers: members,
                        date: _formatDate(teamShare['created_at']),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF009688)),
          const SizedBox(height: 16),
          Text("Loading Team Shares...", style: TextStyle(color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildErrorContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.red[400]),
          const SizedBox(height: 16),
          Text("Failed to Load Team Shares", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[600])),
          const SizedBox(height: 8),
          Text(_errorMessage ?? "Unknown error", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[500])),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadTeamShares,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009688), foregroundColor: Colors.white),
            child: const Text("Retry"),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyContainer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(FontAwesomeIcons.handHoldingDollar, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text("No Team Shares Found", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[600])),
          const SizedBox(height: 8),
          Text("You don't have any team product shares yet.", style: TextStyle(color: Colors.grey[500])),
        ],
      ),
    );
  }
}

class _TransactionsModalContent extends StatefulWidget {
  @override
  State<_TransactionsModalContent> createState() => _TransactionsModalContentState();
}

class _TransactionsModalContentState extends State<_TransactionsModalContent> {
  List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      final studentId = UserSession.studentId;
      if (studentId == null || studentId.isEmpty) throw Exception('User ID not found.');
      final transactions = await AfprotechApiService.getUserOrders(studentId, type: 'student_made');
      // Show ALL transactions, not just delivered
      setState(() { _transactions = transactions; _isLoading = false; });
    } catch (e) {
      setState(() { _errorMessage = e.toString().replaceAll('Exception: ', ''); _isLoading = false; });
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'pending':
        return Colors.blue;
      case 'preparing':
      case 'ready':
      case 'confirmed':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Date TBA';
    try {
      final date = DateTime.parse(dateString);
      final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) { return dateString; }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40, height: 4,
            decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Transactions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF000080))),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  if (_isLoading)
                     const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator(color: Color(0xFF000080))))
                  else if (_errorMessage != null)
                     Center(child: Padding(padding: const EdgeInsets.all(40), child: Column(
                       children: [
                         Icon(Icons.error_outline, size: 48, color: Colors.red[400]),
                         const SizedBox(height: 16),
                         Text("Failed to Load Transactions", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                         const SizedBox(height: 8),
                         Text(_errorMessage!, textAlign: TextAlign.center),
                         const SizedBox(height: 16),
                         ElevatedButton(
                           onPressed: _loadTransactions,
                           style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white),
                           child: const Text("Retry"),
                         ),
                       ],
                     )))
                  else if (_transactions.isEmpty)
                     const Center(child: Padding(padding: EdgeInsets.all(40), child: Column(
                       children: [
                         Icon(FontAwesomeIcons.chartLine, size: 48, color: Colors.grey),
                         SizedBox(height: 16),
                         Text("No Transactions Found", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                         SizedBox(height: 8),
                         Text("No transactions for your products yet."),
                       ],
                     )))
                  else
                    ..._transactions.map((transaction) {
                      final groupMembersDetails = transaction['group_members_details'] as List<dynamic>? ?? [];
                      final groupMembers = groupMembersDetails.map((member) => {
                        'id': member['id'],
                        'name': member['name'],
                      }).toList();
                      final status = transaction['order_status'] ?? 'Unknown';
                      
                      // Enhanced product name fallback
                      String productName = transaction['product_name']?.toString() ?? '';
                      if (productName.isEmpty || productName == 'null' || productName == 'Unknown Product') {
                        productName = 'Product #${transaction['product_id'] ?? 'Unknown'}';
                      }
                      
                      return _buildTransactionCard(
                        productName: productName,
                        quantity: int.tryParse(transaction['quantity'].toString()) ?? 1,
                        unitPrice: '₱${double.tryParse(transaction['product_price']?.toString() ?? '0')?.toStringAsFixed(2) ?? '0.00'}',
                        totalAmount: '₱${double.tryParse(transaction['total_price'].toString())?.toStringAsFixed(2) ?? '0.00'}',
                        status: status.substring(0, 1).toUpperCase() + status.substring(1),
                        statusColor: _getStatusColor(status),
                        date: _formatDate(transaction['created_at']),
                        buyerName: transaction['buyer_name'],
                        groupMembers: groupMembers.cast<Map<String, dynamic>>(),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Team Share Modal
void _showTeamShareModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _TeamShareModalContent(),
  );
}

// Helper widgets for different card types
Widget _buildOrderCard({
  required String orderNumber,
  required String productName,
  required int quantity,
  required String total,
  required String status,
  required Color statusColor,
  required String date,
  String? buyerName,
  String? creatorName,
  List<Map<String, dynamic>>? groupMembers,
}) {
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              orderNumber,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF4CAF50),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          productName,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        
        // Buyer/Creator Information
        if (buyerName != null) ...[
          Row(
            children: [
              Icon(Icons.person, size: 16, color: Colors.blue[600]),
              const SizedBox(width: 6),
              Text(
                'Buyer: ',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              Expanded(
                child: Text(
                  buyerName,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.blue[600],
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        
        if (creatorName != null) ...[
          Row(
            children: [
              Icon(Icons.store, size: 16, color: Colors.orange[600]),
              const SizedBox(width: 6),
              Text(
                'Seller: ',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              Expanded(
                child: Text(
                  creatorName,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.orange[600],
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        
        // Group Members
        if (groupMembers != null && groupMembers.isNotEmpty) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.group, size: 16, color: Colors.green[600]),
              const SizedBox(width: 6),
              Text(
                'Team: ',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              Expanded(
                child: Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: groupMembers.take(3).map((member) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Text(
                      member['name'] ?? 'Unknown',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.green[700],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )).toList()
                    ..addAll(groupMembers.length > 3 ? [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+${groupMembers.length - 3} more',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      )
                    ] : []),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Qty: $quantity',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            Text(
              total,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF4CAF50),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          date,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[500],
          ),
        ),
      ],
    ),
  );
}

Widget _buildTransactionCard({
  required String productName,
  required int quantity,
  required String unitPrice,
  required String totalAmount,
  required String status,
  required Color statusColor,
  required String date,
  String? buyerName,
  List<Map<String, dynamic>>? groupMembers,
}) {
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                productName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        
        // Buyer Information
        if (buyerName != null) ...[
          Row(
            children: [
              Icon(Icons.person, size: 16, color: Colors.blue[600]),
              const SizedBox(width: 6),
              Text(
                'Buyer: ',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              Expanded(
                child: Text(
                  buyerName,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.blue[600],
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        
        // Group Members
        if (groupMembers != null && groupMembers.isNotEmpty) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.group, size: 16, color: Colors.green[600]),
              const SizedBox(width: 6),
              Text(
                'Team: ',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              Expanded(
                child: Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: groupMembers.take(2).map((member) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Text(
                      member['name'] ?? 'Unknown',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.green[700],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )).toList()
                    ..addAll(groupMembers.length > 2 ? [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+${groupMembers.length - 2}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      )
                    ] : []),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Qty: $quantity × $unitPrice',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            Text(
              totalAmount,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF000080),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          date,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[500],
          ),
        ),
      ],
    ),
  );
}


Widget _buildTeamShareCard({
  required String studentName,
  required String productName,
  required String totalPrice,
  required String yourShare,
  required List<String> teamMembers,
  required String date,
}) {
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Creator: $studentName',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFF009688),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          productName,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (teamMembers.isNotEmpty) ...[
          Text(
            'Team Members:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 4),
          ...teamMembers.map((member) => Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 2),
            child: Row(
              children: [
                Icon(Icons.person, size: 12, color: Colors.grey[500]),
                const SizedBox(width: 4),
                Text(
                  member.trim(),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          )),
          const SizedBox(height: 8),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Product Price: $totalPrice',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            Text(
              '${teamMembers.length + 1} members total',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              date,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[500],
              ),
            ),
            Text(
              'Your Share: $yourShare',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF009688),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class AfprotechServicesPage extends StatelessWidget {
  const AfprotechServicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Services'),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: const Color(0xFF000080),
      ),
      body: const AfprotechServicesScreen(),
    );
  }
}
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class AdminOrderScreen extends StatefulWidget {
  const AdminOrderScreen({super.key});

  @override
  State<AdminOrderScreen> createState() => _AdminOrderScreenState();
}

class _AdminOrderScreenState extends State<AdminOrderScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Update order status AND create a notification for the user
  Future<void> _updateOrderStatus(String orderId, String newStatus, String userId) async {
    try {
      // Update the order status
      await _firestore.collection('orders').doc(orderId).update({
        'status': newStatus,
      });

      // Create a notification for the user
      await _firestore.collection('notifications').add({
        'userId': userId,
        'title': 'Order Status Updated',
        'body': 'Your order ($orderId) has been updated to "$newStatus".',
        'orderId': orderId,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order status updated!')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e')),
        );
      }
    }
  }

  // Show dialog to select new status
  void _showStatusDialog(String orderId, String currentStatus, String userId) {
    const statuses = ['Pending', 'Processing', 'Shipped', 'Delivered', 'Cancelled'];

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Update Order Status'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: statuses.map((status) {
              return ListTile(
                title: Text(status),
                trailing: currentStatus == status
                    ? const Icon(Icons.check, color: Colors.indigo)
                    : null,
                onTap: () {
                  _updateOrderStatus(orderId, status, userId);
                  Navigator.of(dialogContext).pop();
                },
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Orders'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('orders')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No orders found.'));
          }

          final orders = snapshot.data!.docs;

          return ListView.builder(
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              final orderData = order.data() as Map<String, dynamic>;

              final Timestamp timestamp = orderData['createdAt'];
              final String formattedDate =
              DateFormat('MM/dd/yyyy hh:mm a').format(timestamp.toDate());

              final String status = orderData['status'] ?? 'Pending';
              final double total = orderData['totalPrice'] ?? 0.0;
              final String userId = orderData['userId'] ?? 'Unknown User';

              Color statusColor;
              switch (status) {
                case 'Delivered':
                  statusColor = Colors.green[700]!;
                  break;
                case 'Cancelled':
                  statusColor = Colors.red[700]!;
                  break;
                case 'Processing':
                  statusColor = Colors.blue[600]!;
                  break;
                case 'Shipped':
                  statusColor = Colors.purple[600]!;
                  break;
                default:
                  statusColor = Colors.grey[600]!;
              }

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
                elevation: 4,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12.0),
                  title: Text(
                    'Order ID: ${order.id}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    'User ID: $userId\nTotal: ₱${total.toStringAsFixed(2)} | Date: $formattedDate',
                    style: const TextStyle(fontSize: 12),
                  ),
                  isThreeLine: true,
                  trailing: InkWell(
                    onTap: () => _showStatusDialog(order.id, status, userId),
                    child: Chip(
                      label: Text(
                        status,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                      backgroundColor: statusColor,
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                    ),
                  ),
                  onTap: () {
                    _showStatusDialog(order.id, status, userId);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

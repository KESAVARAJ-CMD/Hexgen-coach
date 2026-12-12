import 'package:flutter/material.dart';

import '../../core/network/review_api.dart';

class CoachNotificationsScreen extends StatefulWidget {
  const CoachNotificationsScreen({
    super.key,
    required this.api,
    required this.token,
  });

  final ReviewApi api;
  final String token;

  @override
  State<CoachNotificationsScreen> createState() =>
      _CoachNotificationsScreenState();
}

class _CoachNotificationsScreenState extends State<CoachNotificationsScreen> {
  late Future<CoachNotificationPage> _notifications =
      widget.api.fetchCoachNotifications(widget.token);
  final _read = <String>{};
  final _marking = <String>{};

  Future<void> _open(CoachNotification item) async {
    if (!_marking.add(item.id)) return;
    if (!item.isRead && !_read.contains(item.id)) {
      try {
        await widget.api.markCoachNotificationRead(widget.token, item.id);
        if (!mounted) return;
        setState(() => _read.add(item.id));
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not mark this notification as read.')),
        );
      } finally {
        _marking.remove(item.id);
      }
    } else {
      _marking.remove(item.id);
    }
    if (!mounted) return;

    if (item.eventType == 'COACH_NOTICE') {
      Navigator.pop(context, true);
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.title),
        content: SingleChildScrollView(child: Text(item.message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: FutureBuilder<CoachNotificationPage>(
        future: _notifications,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load notifications.'),
                  TextButton(
                    onPressed: () => setState(() {
                      _notifications = widget.api.fetchCoachNotifications(widget.token);
                    }),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          final items = snapshot.data?.items ?? const <CoachNotification>[];
          if (items.isEmpty) {
            return const Center(child: Text('No notifications yet.'));
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              final isRead = item.isRead || _read.contains(item.id);
              return ListTile(
                leading: Icon(isRead ? Icons.drafts_outlined : Icons.mark_email_unread_outlined),
                title: Text(item.title),
                subtitle: Text(item.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => _open(item),
              );
            },
          );
        },
      ),
    );
  }
}

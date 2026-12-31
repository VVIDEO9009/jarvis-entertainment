part of '../main.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key, this.isArtist, this.notificationId});
  final bool? isArtist;
  final int? notificationId;

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;
  String? _error;
  bool _initialNotificationOpened = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Please login again.');
      final rows = await _api.getNotifications(token);
      if (!mounted) return;
      setState(() => _notifications = rows);
      final targetId = widget.notificationId;
      if (targetId != null && !_initialNotificationOpened) {
        Map<String, dynamic>? target;
        for (final row in rows) {
          if (int.tryParse(row['id']?.toString() ?? '') == targetId) {
            target = row;
            break;
          }
        }
        _initialNotificationOpened = true;
        if (target != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openNotification(target!);
          });
        }
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(Map<String, dynamic> notification) async {
    if (notification['is_read'] == true) return;
    final token = await _storage.readToken();
    if (token == null) return;
    try {
      await _api.markNotificationRead(token, notification['id'] as int);
      if (!mounted) return;
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _markAllRead() async {
    final token = await _storage.readToken();
    if (token == null) return;
    try {
      await _api.markAllNotificationsRead(token);
      if (!mounted) return;
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _openNotification(Map<String, dynamic> notification) async {
    await _markRead(notification);
    if (!mounted) return;

    final relatedId = notification['related_id'] as int?;
    final relatedType = notification['related_type']?.toString();
    final kind = notification['kind']?.toString();
    Widget? destination;

    if (kind == 'message' && relatedId != null) {
      destination = CastingChatScreen(
        applicationId: relatedId,
        title: notification['title']?.toString() ?? 'Casting chat',
      );
    } else if (relatedType == 'casting_project' &&
        relatedId != null && widget.isArtist == false) {
      destination = CastingApplicantsScreen(
        projectId: relatedId,
        projectTitle: notification['title']?.toString() ?? 'Casting project',
      );
    } else if (relatedType == 'casting_application' && widget.isArtist == true) {
      destination = const MyApplicationsScreen();
    } else if (relatedType == 'casting_application' && widget.isArtist == false) {
      destination = const CastingProjectsScreen(isArtist: false);
    }

    if (destination != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => destination!));
    } else if (relatedId != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Related section dashboard se open karein.')),
      );
    }
  }

  String _formatDate(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        TextButton(onPressed: _loading ? null : _markAllRead, child: const Text('Mark all read')),
      ],
    ),
    body: JarvisGlassBackdrop(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: JarvisGlassCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 34, color: Colors.orangeAccent),
                          const SizedBox(height: 10),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh),
                            label: const Text('RETRY'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _notifications.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(20),
                          children: const [
                            SizedBox(height: 110),
                            JarvisGlassCard(
                              padding: EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  Icon(Icons.notifications_none, size: 42, color: Color(0xFFD8C5FF)),
                                  SizedBox(height: 12),
                                  Text('Abhi koi notification nahi hai.'),
                                  SizedBox(height: 4),
                                  Text(
                                    'Naye updates yahan dikhai denge.',
                                    style: TextStyle(color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _notifications.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final item = _notifications[index];
                            final isRead = item['is_read'] == true;
                            return JarvisGlassCard(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: isRead
                                      ? Colors.white12
                                      : Theme.of(context).colorScheme.primary.withValues(alpha: 0.22),
                                  child: Icon(
                                    isRead ? Icons.notifications_none : Icons.notifications_active,
                                    color: isRead ? Colors.white70 : const Color(0xFFD8C5FF),
                                  ),
                                ),
                                title: Text(
                                  item['title']?.toString() ?? 'Notification',
                                  style: TextStyle(
                                    fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(item['body']?.toString() ?? ''),
                                ),
                                trailing: SizedBox(
                                  width: 58,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        _formatDate(item['created_at']),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.end,
                                        style: Theme.of(context).textTheme.labelSmall,
                                      ),
                                      if (!isRead) ...[
                                        const SizedBox(height: 5),
                                        Container(
                                          width: 7,
                                          height: 7,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFD8C5FF),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                onTap: () => _openNotification(item),
                              ),
                            );
                          },
                        ),
                ),
    ),
  );
}

import 'dart:async';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/app_providers.dart';

class MentionNotification {
  final String id;
  final String targetUser;
  final String senderId;
  final String topic;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  MentionNotification({
    required this.id,
    required this.targetUser,
    required this.senderId,
    required this.topic,
    required this.message,
    this.isRead = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'target_user': targetUser,
        'sender_id': senderId,
        'topic': topic,
        'message': message,
        'is_read': isRead,
        'created_at': createdAt.toIso8601String(),
      };

  factory MentionNotification.fromJson(Map<String, dynamic> map) =>
      MentionNotification(
        id: map['id']?.toString() ?? '',
        targetUser: map['target_user'] ?? '',
        senderId: map['sender_id'] ?? '',
        topic: map['topic'] ?? '',
        message: map['message'] ?? '',
        isRead: map['is_read'] ?? false,
        createdAt: DateTime.tryParse(map['created_at'] ?? '') ?? DateTime.now(),
      );
}

class AmayraNotificationService {
  AmayraNotificationService._();
  static final AmayraNotificationService instance =
      AmayraNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  StreamSubscription? _realtimeSub;
  final Set<String> _shownIds = {};
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);

    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
    } catch (_) {}

    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        final title = msg.notification?.title ?? 'AMAYRA';
        final body = msg.notification?.body ?? '';
        if (body.isNotEmpty) {
          showPhoneNotification(title: title, body: body);
        }
      });
    } catch (_) {}
  }

  Future<void> syncFcmToken(String userId) async {
    final sb = supabaseOrNull;
    if (sb == null) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await sb
            .from('profiles')
            .update({'fcm_token': token}).eq('user_id', userId);
      }
      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        try {
          await sb
              .from('profiles')
              .update({'fcm_token': newToken}).eq('user_id', userId);
        } catch (_) {}
      });
    } catch (_) {}
  }

  String _canonicalRole(String userId) {
    final id = userId.toLowerCase();
    if (id.contains('arya') || id.contains('bebbe')) return 'arya';
    if (id.contains('amit') || id.contains('sarad')) return 'amit';
    if (id.contains('rahul')) return 'rahul';
    return id;
  }

  Future<void> startListeningForUser(UserSession session) async {
    await init();
    unawaited(syncFcmToken(session.userId));
    final myRole = _canonicalRole(session.userId);
    final sb = supabaseOrNull;
    if (sb == null) {
      await _refreshLocalUnread(myRole);
      return;
    }

    _realtimeSub?.cancel();
    _realtimeSub = sb
        .from('mention_notifications')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .listen((rows) async {
      final list = rows.map((e) => MentionNotification.fromJson(e)).toList();
      await _saveCache(list);

      int unread = 0;
      for (final n in list) {
        if (n.targetUser == myRole && !n.isRead) {
          unread++;
          if (!_shownIds.contains(n.id)) {
            _shownIds.add(n.id);
            final age = DateTime.now().difference(n.createdAt).inMinutes;
            if (age <= 10) {
              await showPhoneNotification(
                title: _notificationTitle(n),
                body: n.message,
              );
            }
          }
        }
      }
      unreadCount.value = unread;
    });
  }

  String _notificationTitle(MentionNotification n) {
    final senderLabel = n.senderId == 'amit'
        ? 'Amit'
        : n.senderId == 'arya'
            ? 'Arya (Bebbe)'
            : n.senderId == 'rahul'
                ? 'Rahul'
                : '@${n.senderId}';
    return switch (n.targetUser) {
      'arya' => '$senderLabel ne tumhe yaad kiya 💕',
      'amit' => '$senderLabel tumhari baat kar raha hai ✨',
      'rahul' => '$senderLabel ne tumhara naam liya ⚡',
      _ => 'AMAYRA Alert',
    };
  }

  Future<void> showPhoneNotification({
    required String title,
    required String body,
  }) async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      'amayra_mentions',
      'AMAYRA Mentions & Alerts',
      channelDescription: 'Sweet alerts when Amit, Arya or Rahul are mentioned',
      importance: Importance.max,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch % 100000,
      title,
      body,
      details,
    );
  }

  /// Detects mentions of arya/bebbe, amit/sarad, or rahul in a prompt
  /// and sends a topic-related notification to the mentioned person.
  Future<void> checkAndDispatchMention({
    required UserSession sender,
    required String promptText,
  }) async {
    final lower = promptText.toLowerCase();
    final senderRole = _canonicalRole(sender.userId);
    final snippet = promptText.trim().length > 70
        ? '${promptText.trim().substring(0, 70)}...'
        : promptText.trim();

    final targets = <String>[];
    if ((lower.contains('arya') || lower.contains('bebbe')) &&
        senderRole != 'arya') {
      targets.add('arya');
    }
    if ((lower.contains('amit') ||
            lower.contains('sarad') ||
            lower.contains('jiju')) &&
        senderRole != 'amit') {
      targets.add('amit');
    }
    if (lower.contains('rahul') && senderRole != 'rahul') {
      targets.add('rahul');
    }

    if (targets.isEmpty) return;

    final sb = supabaseOrNull;
    final cached = await loadNotifications();

    for (final target in targets) {
      final msg = _craftSweetMessage(
        senderRole: senderRole,
        senderRaw: sender.userId,
        target: target,
        snippet: snippet,
      );
      final notif = MentionNotification(
        id: '${DateTime.now().microsecondsSinceEpoch}_$target',
        targetUser: target,
        senderId: sender.userId,
        topic: snippet,
        message: msg,
      );

      cached.insert(0, notif);

      if (sb != null) {
        try {
          await sb.from('mention_notifications').insert({
            'target_user': target,
            'sender_id': sender.userId,
            'topic': snippet,
            'message': msg,
            'is_read': false,
          });
          await sb.functions.invoke(
            'send-mention-push',
            body: {
              'target_user': target,
              'title': _notificationTitle(notif),
              'body': msg,
            },
          );
        } catch (_) {}
      }
    }

    await _saveCache(cached);
    await _refreshLocalUnread(senderRole);
  }

  String _craftSweetMessage({
    required String senderRole,
    required String senderRaw,
    required String target,
    required String snippet,
  }) {
    final who = senderRole == 'amit'
        ? 'Amit'
        : senderRole == 'arya'
            ? 'Arya (Bebbe)'
            : senderRole == 'rahul'
                ? 'Rahul'
                : '@$senderRaw';

    if (target == 'arya') {
      return 'Sun Bebbe! $who abhi Amayra se tumhare baare me pyaar se baat kar raha tha: "$snippet"';
    }
    if (target == 'amit') {
      return 'Amit Boss! $who ne abhi Amayra ke samne tumhara zikr kiya: "$snippet"';
    }
    return 'Arre Rahul bhai! $who ne abhi Amayra ke chat me tumhara naam liya: "$snippet"';
  }

  Future<List<MentionNotification>> loadNotifications() async {
    final sb = supabaseOrNull;
    if (sb != null) {
      try {
        final rows = await sb
            .from('mention_notifications')
            .select()
            .order('created_at', ascending: false)
            .limit(100);
        final list =
            (rows as List).map((e) => MentionNotification.fromJson(e)).toList();
        await _saveCache(list);
        return list;
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('notifications_cache');
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => MentionNotification.fromJson(e))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveCache(List<MentionNotification> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'notifications_cache',
      jsonEncode(list.take(100).map((e) => e.toJson()).toList()),
    );
  }

  Future<void> _refreshLocalUnread(String myRole) async {
    final list = await loadNotifications();
    unreadCount.value =
        list.where((n) => n.targetUser == myRole && !n.isRead).length;
  }

  Future<void> markAsRead(String id) async {
    final sb = supabaseOrNull;
    if (sb != null) {
      try {
        await sb
            .from('mention_notifications')
            .update({'is_read': true}).eq('id', id);
      } catch (_) {}
    }
    final list = await loadNotifications();
    final updated = list
        .map((n) => n.id == id
            ? MentionNotification(
                id: n.id,
                targetUser: n.targetUser,
                senderId: n.senderId,
                topic: n.topic,
                message: n.message,
                isRead: true,
                createdAt: n.createdAt,
              )
            : n)
        .toList();
    await _saveCache(updated);
  }

  Future<void> deleteNotification(String id) async {
    final sb = supabaseOrNull;
    if (sb != null) {
      try {
        await sb.from('mention_notifications').delete().eq('id', id);
      } catch (_) {}
    }
    final list = await loadNotifications();
    list.removeWhere((n) => n.id == id);
    await _saveCache(list);
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';

/// Uses the same RLS protected tables and RPCs as Audiva Web.
class SupabaseSocialService {
  SupabaseSocialService(this.client);
  final SupabaseClient client;
  String get userId => client.auth.currentUser!.id;

  Future<List<Map<String, dynamic>>> searchProfiles(String query) async {
    final result = await client.rpc(
      'audiva_discover_profiles',
      params: {'search_query': query.trim(), 'page_offset': 0, 'page_size': 50},
    );
    return _rows(result);
  }

  Future<List<Map<String, dynamic>>> friends() async {
    final edges = _rows(
      await client
          .from('audiva_friendships')
          .select('user_low,user_high')
          .or('user_low.eq.$userId,user_high.eq.$userId'),
    );
    final ids = edges
        .map(
          (row) =>
              row['user_low'] == userId ? row['user_high'] : row['user_low'],
        )
        .whereType<String>()
        .toList();
    return profiles(ids);
  }

  Future<List<Map<String, dynamic>>> pendingRequests() async {
    final rows = _rows(
      await client
          .from('audiva_friend_requests')
          .select('id,requester_id,addressee_id,created_at')
          .eq('addressee_id', userId)
          .eq('status', 'pending')
          .order('created_at', ascending: false),
    );
    final profilesById = {
      for (final row in await profiles(
        rows.map((r) => r['requester_id'] as String).toList(),
      ))
        row['id'] as String: row,
    };
    return rows
        .map(
          (row) => {
            ...?profilesById[row['requester_id']],
            'request_id': row['id'],
          },
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> profiles(List<String> ids) async {
    if (ids.isEmpty) return [];
    return _rows(
      await client.rpc(
        'audiva_get_social_profiles',
        params: {'profile_ids': ids},
      ),
    );
  }

  Future<void> sendFriendRequest(String id) async =>
      client.rpc('audiva_send_friend_request', params: {'target_user': id});
  Future<void> respondFriendRequest(String id, bool accept) async => client.rpc(
    'audiva_respond_friend_request',
    params: {'request_id': id, 'accept': accept},
  );
  Future<String> createFriendInvitation() async =>
      client.rpc('audiva_create_friend_invitation');
  Future<String> acceptFriendInvitation(String token) async => client.rpc(
    'audiva_accept_friend_invitation',
    params: {'invitation_token': token},
  );
  Future<String> createDirectConversation(String id) async {
    final result = await client.rpc(
      'audiva_create_direct_conversation',
      params: {'other_user': id},
    );
    return result as String;
  }

  Future<List<Map<String, dynamic>>> conversations() async {
    final memberships = _rows(
      await client
          .from('audiva_conversation_members')
          .select('conversation_id,last_read_at')
          .eq('user_id', userId),
    );
    final ids = memberships.map((m) => m['conversation_id'] as String).toList();
    if (ids.isEmpty) return [];
    final convs = _rows(
      await client
          .from('audiva_conversations')
          .select('id,kind,title,updated_at')
          .inFilter('id', ids)
          .order('updated_at', ascending: false),
    );
    final memberRows = _rows(
      await client
          .from('audiva_conversation_members')
          .select('conversation_id,user_id')
          .inFilter('conversation_id', ids),
    );
    final otherIds = memberRows
        .where((m) => m['user_id'] != userId)
        .map((m) => m['user_id'] as String)
        .toList();
    final profileMap = {
      for (final p in await profiles(otherIds)) p['id'] as String: p,
    };
    final result = <Map<String, dynamic>>[];
    for (final conv in convs) {
      final member = memberRows
          .where(
            (m) => m['conversation_id'] == conv['id'] && m['user_id'] != userId,
          )
          .firstOrNull;
      final messages = _rows(
        await client
            .from('audiva_messages')
            .select(
              'id,sender_id,message_type,body,payload,created_at,edited_at,deleted_at',
            )
            .eq('conversation_id', conv['id'])
            .order('created_at', ascending: true)
            .limit(200),
      );
      result.add({
        ...conv,
        'participant': member == null ? null : profileMap[member['user_id']],
        'messages': messages,
      });
    }
    return result;
  }

  Future<Map<String, dynamic>> sendText(
    String conversationId,
    String text,
  ) async {
    final result = await client
        .from('audiva_messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': userId,
          'message_type': 'text',
          'body': text.trim(),
          'payload': {},
        })
        .select()
        .single();
    return result;
  }

  Future<Map<String, dynamic>> sendMessage(
    String conversationId,
    String text, {
    Map<String, dynamic>? share,
  }) async {
    final result = await client
        .from('audiva_messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': userId,
          'message_type': share == null
              ? 'text'
              : (share['kind'] == 'playlist' ? 'playlist' : 'track'),
          'body': text.trim(),
          'payload': share == null ? <String, dynamic>{} : {'share': share},
        })
        .select()
        .single();
    return Map<String, dynamic>.from(result);
  }

  Future<List<Map<String, dynamic>>> messages(
    String conversationId,
  ) async => _rows(
    await client
        .from('audiva_messages')
        .select(
          'id,sender_id,message_type,body,payload,created_at,edited_at,deleted_at',
        )
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true)
        .limit(200),
  );

  Future<void> markConversationRead(String conversationId) async => client
      .from('audiva_conversation_members')
      .update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
      .eq('conversation_id', conversationId)
      .eq('user_id', userId);

  Future<void> editMessage(String id, String text) async {
    final value = text.trim();
    if (value.isEmpty || value.length > 10000)
      throw ArgumentError(
        'Le message doit contenir entre 1 et 10 000 caractères.',
      );
    await client
        .from('audiva_messages')
        .update({
          'body': value,
          'edited_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id)
        .eq('sender_id', userId);
  }

  Future<void> softDeleteMessage(String id) async => client
      .from('audiva_messages')
      .update({
        'body': '',
        'payload': <String, dynamic>{},
        'deleted_at': DateTime.now().toUtc().toIso8601String(),
      })
      .eq('id', id)
      .eq('sender_id', userId);

  RealtimeChannel watchConversation(
    String id,
    Future<void> Function() onChange,
  ) => client
      .channel('audiva-mobile-conversation-$id')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'audiva_messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'conversation_id',
          value: id,
        ),
        callback: (_) => onChange(),
      )
      .subscribe();

  RealtimeChannel watchMemberships(Future<void> Function() onChange) => client
      .channel('audiva-mobile-members-$userId')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'audiva_conversation_members',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: userId,
        ),
        callback: (_) => onChange(),
      )
      .subscribe();

  RealtimeChannel watchAllMessages(Future<void> Function() onChange) => client
      .channel('audiva-mobile-message-feed-$userId')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'audiva_messages',
        callback: (_) => onChange(),
      )
      .subscribe();

  RealtimeChannel watchNotifications(Future<void> Function() onChange) => client
      .channel('audiva-mobile-notifications-$userId')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'audiva_notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'recipient_id',
          value: userId,
        ),
        callback: (_) => onChange(),
      )
      .subscribe();

  Future<List<Map<String, dynamic>>> notifications() async => _rows(
    await client
        .from('audiva_notifications')
        .select(
          'id,actor_id,kind,entity_type,entity_id,payload,created_at,read_at',
        )
        .eq('recipient_id', userId)
        .order('created_at', ascending: false)
        .limit(100),
  );

  Future<Map<String, dynamic>?> streak() async {
    final rows = _rows(
      await client
          .from('audiva_streaks')
          .select('current_days,longest_days,last_activity_day')
          .eq('user_id', userId)
          .limit(1),
    );
    return rows.firstOrNull;
  }

  Future<void> markNotificationRead(String id) async => client
      .from('audiva_notifications')
      .update({'read_at': DateTime.now().toUtc().toIso8601String()})
      .eq('id', id)
      .eq('recipient_id', userId);

  RealtimeChannel subscribe(String name, String table, String filterColumn) =>
      client
          .channel('audiva-mobile-$name-$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: filterColumn,
              value: userId,
            ),
            callback: (_) {},
          )
          .subscribe();

  static List<Map<String, dynamic>> _rows(dynamic value) => (value as List)
      .map((row) => Map<String, dynamic>.from(row as Map))
      .toList();
}

class SupabaseMobile {
  static bool configured = false;
  static String error = '';
  static SupabaseClient? get client =>
      configured ? Supabase.instance.client : null;
  static SupabaseSocialService? get service {
    final value = client;
    return value?.auth.currentUser == null
        ? null
        : SupabaseSocialService(value!);
  }
}

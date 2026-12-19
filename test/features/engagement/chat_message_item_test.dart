import 'package:flutter_test/flutter_test.dart';
import 'package:lumio/features/engagement/data/engagement_repository.dart';

void main() {
  Map<String, dynamic> messageRow(String body) => {
    'id': 'message-id',
    'conversation_key': 'sender_receiver',
    'sender_id': 'sender',
    'receiver_id': 'receiver',
    'body': body,
    'is_read': false,
    'created_at': '2026-01-01T12:00:00.000Z',
  };

  test('keeps existing plain-text messages unchanged', () {
    final message = ChatMessageItem.fromMap(messageRow('Hello there'));

    expect(message.body, 'Hello there');
    expect(message.isAttachment, isFalse);
    expect(message.searchableText, 'Hello there');
  });

  test('reads attachment metadata stored in the message body', () {
    final message = ChatMessageItem.fromMap(
      messageRow(
        '{"marker":"lumio_chat_attachment_v1","type":"image",'
        '"path":"conversation/sender/photo.png","name":"photo.png",'
        '"mime_type":"image/png","size":12,"caption":"Homework"}',
      ),
    );

    expect(message.isAttachment, isTrue);
    expect(message.attachmentType, 'image');
    expect(message.attachmentPath, 'conversation/sender/photo.png');
    expect(message.attachmentName, 'photo.png');
    expect(message.searchableText, contains('Homework'));
    expect(message.searchableText, contains('photo.png'));
  });
}

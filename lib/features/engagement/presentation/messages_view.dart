import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import '../../../core/responsive/responsive_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/user_profile.dart';
import '../../../shared/widgets/lumio_stat_card.dart';
import '../data/engagement_repository.dart';

enum _AttachmentAction { gallery, cameraPhoto, cameraVideo, document }

class MessagesView extends ConsumerStatefulWidget {
  final UserProfile currentUser;
  final ValueChanged<bool>? onConversationOpenChanged;

  const MessagesView({
    super.key,
    required this.currentUser,
    this.onConversationOpenChanged,
  });

  @override
  ConsumerState<MessagesView> createState() => _MessagesViewState();
}

class _MessagesViewState extends ConsumerState<MessagesView> {
  static const _profileColors = [
    AppColors.lavender,
    AppColors.mintGreen,
    AppColors.orangeLight,
    AppColors.lavenderDark,
    AppColors.orange,
  ];

  ChatContact? _selectedContact;
  final _msgCtrl = TextEditingController();
  final _contactSearchCtrl = TextEditingController();
  final _messageSearchCtrl = TextEditingController();
  final _markingRead = <String>{};
  final _imagePicker = ImagePicker();
  final _audioRecorder = AudioRecorder();
  Timer? _recordingTimer;
  String _contactQuery = '';
  String _messageQuery = '';
  Duration _recordingElapsed = Duration.zero;
  String _recordingFileName = 'voice-message.m4a';
  String _recordingMimeType = 'audio/mp4';
  bool _searchingMessages = false;
  bool _sending = false;
  bool _recording = false;

  Color _profileColor(String id) {
    var hash = 0;
    for (final codeUnit in id.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7fffffff;
    }
    return _profileColors[hash % _profileColors.length];
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _contactSearchCtrl.dispose();
    _messageSearchCtrl.dispose();
    _recordingTimer?.cancel();
    unawaited(_audioRecorder.dispose());
    super.dispose();
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: AppColors.error, content: Text('$error')),
    );
  }

  Future<void> _markConversationRead(String conversationKey) async {
    if (!_markingRead.add(conversationKey)) return;
    try {
      await ref
          .read(engagementRepositoryProvider)
          .markConversationRead(
            conversationKey: conversationKey,
            userId: widget.currentUser.id,
          );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Could not mark messages as read: $error'),
          ),
        );
      }
    } finally {
      _markingRead.remove(conversationKey);
    }
  }

  Future<void> _send() async {
    final peer = _selectedContact;
    if (peer == null || _msgCtrl.text.trim().isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await ref
          .read(engagementRepositoryProvider)
          .sendMessage(
            senderId: widget.currentUser.id,
            senderName: widget.currentUser.fullName,
            receiverId: peer.id,
            body: _msgCtrl.text,
          );
      _msgCtrl.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.error, content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAttachment() async {
    final action = await showModalBottomSheet<_AttachmentAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Photos & videos'),
              onTap: () => Navigator.pop(context, _AttachmentAction.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () =>
                  Navigator.pop(context, _AttachmentAction.cameraPhoto),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Record a video'),
              onTap: () =>
                  Navigator.pop(context, _AttachmentAction.cameraVideo),
            ),
            ListTile(
              leading: const Icon(Icons.attach_file),
              title: const Text('Choose a document'),
              onTap: () => Navigator.pop(context, _AttachmentAction.document),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    try {
      switch (action) {
        case _AttachmentAction.gallery:
          final file = await _imagePicker.pickMedia();
          if (file != null) await _sendPickedFile(file);
        case _AttachmentAction.cameraPhoto:
          final file = await _imagePicker.pickImage(source: ImageSource.camera);
          if (file != null) {
            await _sendPickedFile(file, type: 'image');
          }
        case _AttachmentAction.cameraVideo:
          final file = await _imagePicker.pickVideo(source: ImageSource.camera);
          if (file != null) {
            await _sendPickedFile(file, type: 'video');
          }
        case _AttachmentAction.document:
          final file = await FilePicker.pickFile(type: FileType.any);
          if (file != null) {
            await _sendPickedFile(file.xFile, type: 'document');
          }
      }
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _sendPickedFile(XFile file, {String? type}) async {
    final bytes = await file.readAsBytes();
    final mimeType =
        lookupMimeType(file.name, headerBytes: bytes) ??
        'application/octet-stream';
    final attachmentType =
        type ??
        (mimeType.startsWith('image/')
            ? 'image'
            : mimeType.startsWith('video/')
            ? 'video'
            : 'document');
    await _sendAttachmentBytes(
      bytes: bytes,
      fileName: file.name,
      mimeType: mimeType,
      type: attachmentType,
    );
  }

  Future<void> _sendAttachmentBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    required String type,
  }) async {
    final peer = _selectedContact;
    if (peer == null || _sending) return;

    setState(() => _sending = true);
    try {
      await ref
          .read(engagementRepositoryProvider)
          .sendAttachment(
            senderId: widget.currentUser.id,
            senderName: widget.currentUser.fullName,
            receiverId: peer.id,
            bytes: bytes,
            fileName: fileName,
            mimeType: mimeType,
            type: type,
            caption: _msgCtrl.text,
          );
      _msgCtrl.clear();
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_sending || _recording) return;
    try {
      if (!await _audioRecorder.hasPermission()) {
        throw StateError('Microphone permission is required to record audio.');
      }
      var encoder = AudioEncoder.aacLc;
      if (kIsWeb) {
        if (await _audioRecorder.isEncoderSupported(AudioEncoder.opus)) {
          encoder = AudioEncoder.opus;
        } else if (!await _audioRecorder.isEncoderSupported(
          AudioEncoder.aacLc,
        )) {
          throw StateError('This browser does not support voice recording.');
        }
      }
      final extension = encoder == AudioEncoder.opus ? 'webm' : 'm4a';
      _recordingFileName = 'voice-message.$extension';
      _recordingMimeType = extension == 'webm' ? 'audio/webm' : 'audio/mp4';
      final fileName = 'voice-${const Uuid().v4()}';
      final path = kIsWeb
          ? '$fileName.$extension'
          : '${(await getTemporaryDirectory()).path}/$fileName.$extension';
      await _audioRecorder.start(RecordConfig(encoder: encoder), path: path);
      _recordingTimer?.cancel();
      _recordingElapsed = Duration.zero;
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _recordingElapsed += const Duration(seconds: 1));
        }
      });
      if (mounted) setState(() => _recording = true);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _stopAndSendVoiceRecording() async {
    if (!_recording || _sending) return;
    try {
      final path = await _audioRecorder.stop();
      _recordingTimer?.cancel();
      if (mounted) setState(() => _recording = false);
      if (path == null) {
        throw StateError('No voice recording was created.');
      }
      final bytes = await XFile(path).readAsBytes();
      await _sendAttachmentBytes(
        bytes: bytes,
        fileName: _recordingFileName,
        mimeType: _recordingMimeType,
        type: 'audio',
      );
    } catch (error) {
      _recordingTimer?.cancel();
      if (mounted) setState(() => _recording = false);
      _showError(error);
    }
  }

  Future<void> _cancelVoiceRecording() async {
    try {
      await _audioRecorder.cancel();
    } catch (error) {
      _showError(error);
    } finally {
      _recordingTimer?.cancel();
      if (mounted) setState(() => _recording = false);
    }
  }

  Future<void> _openAttachment(String path) async {
    try {
      final url = await ref.read(chatAttachmentUrlProvider(path).future);
      if (!await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError('Could not open this attachment.');
      }
    } catch (error) {
      _showError(error);
    }
  }

  Widget _attachmentContent(ChatMessageItem message, Color textColor) {
    final path = message.attachmentPath;
    if (path == null) {
      return Text(
        message.body,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w500,
        ),
      );
    }

    final attachmentUrl = ref.watch(chatAttachmentUrlProvider(path));
    final type = message.attachmentType;
    final name = message.attachmentName ?? 'Attachment';
    final caption = message.attachmentCaption ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (type == 'image')
          attachmentUrl.when(
            loading: () => const SizedBox(
              width: 220,
              height: 150,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Text(
              'Could not load photo: $error',
              style: TextStyle(color: textColor),
            ),
            data: (url) => ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                url,
                width: 240,
                height: 220,
                fit: BoxFit.cover,
                errorBuilder: (_, error, _) => SizedBox(
                  width: 240,
                  height: 100,
                  child: Center(
                    child: Text(
                      'Could not display photo: $error',
                      style: TextStyle(color: textColor),
                    ),
                  ),
                ),
              ),
            ),
          )
        else if (type == 'audio')
          attachmentUrl.when(
            loading: () => const CircularProgressIndicator(),
            error: (error, _) => Text(
              'Could not load voice message: $error',
              style: TextStyle(color: textColor),
            ),
            data: (url) => _VoiceMessagePlayer(url: url, textColor: textColor),
          )
        else
          TextButton.icon(
            onPressed: () => _openAttachment(path),
            icon: Icon(
              type == 'video'
                  ? Icons.play_circle_outline
                  : Icons.description_outlined,
            ),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            style: TextButton.styleFrom(foregroundColor: textColor),
          ),
        if (caption.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            caption,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(
      chatContactsProvider((
        userId: widget.currentUser.id,
        role: widget.currentUser.role.name,
      )),
    );

    return contactsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading contacts: $e')),
      data: (contacts) {
        if (contacts.isEmpty) {
          return Padding(
            padding: ResponsiveSpacing.pagePadding(context),
            child: LumioEmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'No messaging contacts yet',
              message:
                  'Contacts appear here automatically once an admin allocates a teacher–student pair.',
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 720;
            if (!isCompact) _selectedContact ??= contacts.first;

            final filteredContacts = contacts
                .where(
                  (contact) =>
                      contact.fullName.toLowerCase().contains(
                        _contactQuery.toLowerCase(),
                      ) ||
                      contact.role.toLowerCase().contains(
                        _contactQuery.toLowerCase(),
                      ),
                )
                .toList();

            Widget contactsPanel() => Container(
              width: isCompact ? null : 300,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: isCompact
                    ? null
                    : Border(
                        right: BorderSide(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Messages',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Your conversations',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _contactSearchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Search people',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (value) =>
                          setState(() => _contactQuery = value.trim()),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  Expanded(
                    child: filteredContacts.isEmpty
                        ? const Center(child: Text('No matching contacts'))
                        : ListView.builder(
                            itemCount: filteredContacts.length,
                            itemBuilder: (_, index) {
                              final contact = filteredContacts[index];
                              final selected =
                                  contact.id == _selectedContact?.id;
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  4,
                                  10,
                                  0,
                                ),
                                child: Material(
                                  color: selected
                                      ? AppColors.lavender.withValues(
                                          alpha: 0.24,
                                        )
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                  child: ListTile(
                                    selected: selected,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    leading: CircleAvatar(
                                      backgroundColor: _profileColor(
                                        contact.id,
                                      ),
                                      child: Text(
                                        contact.fullName.isNotEmpty
                                            ? contact.fullName[0].toUpperCase()
                                            : '?',
                                        style: const TextStyle(
                                          color: AppColors.charcoal,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      contact.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      contact.role,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onTap: () {
                                      setState(
                                        () => _selectedContact = contact,
                                      );
                                      widget.onConversationOpenChanged?.call(
                                        true,
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );

            if (isCompact && _selectedContact == null) {
              return contactsPanel();
            }

            final activePeer = _selectedContact ?? contacts.first;
            final convKey = EngagementRepository.buildConversationKey(
              widget.currentUser.id,
              activePeer.id,
            );
            final messagesAsync = ref.watch(
              conversationStreamProvider(convKey),
            );

            final thread = Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                      bottom: BorderSide(color: Theme.of(context).dividerColor),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (isCompact)
                        IconButton(
                          tooltip: 'Back to conversations',
                          onPressed: () {
                            setState(() => _selectedContact = null);
                            widget.onConversationOpenChanged?.call(false);
                          },
                          icon: const Icon(Icons.arrow_back),
                        )
                      else
                        const SizedBox(width: 4),
                      CircleAvatar(
                        radius: 19,
                        backgroundColor: _profileColor(activePeer.id),
                        child: Text(
                          activePeer.fullName.isNotEmpty
                              ? activePeer.fullName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            color: AppColors.charcoal,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activePeer.fullName,
                              style: Theme.of(context).textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              activePeer.role,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _searchingMessages
                            ? 'Close message search'
                            : 'Search messages',
                        onPressed: () => setState(() {
                          _searchingMessages = !_searchingMessages;
                          _messageQuery = '';
                          _messageSearchCtrl.clear();
                        }),
                        icon: Icon(
                          _searchingMessages ? Icons.close : Icons.search,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_searchingMessages)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextField(
                      controller: _messageSearchCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'Search this conversation',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (value) =>
                          setState(() => _messageQuery = value.trim()),
                    ),
                  ),
                Expanded(
                  child: messagesAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) =>
                        Center(child: Text('Error loading chat: $error')),
                    data: (messages) {
                      if (messages.any(
                        (message) =>
                            message.receiverId == widget.currentUser.id &&
                            !message.isRead,
                      )) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            unawaited(_markConversationRead(convKey));
                          }
                        });
                      }

                      final query = _messageQuery.toLowerCase();
                      final visibleMessages = messages
                          .where(
                            (message) => message.searchableText
                                .toLowerCase()
                                .contains(query),
                          )
                          .toList();
                      if (visibleMessages.isEmpty) {
                        return Center(
                          child: Text(
                            messages.isEmpty
                                ? 'No messages yet. Say hello to start the conversation!'
                                : 'No messages match your search.',
                            textAlign: TextAlign.center,
                          ),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: visibleMessages.length,
                        itemBuilder: (_, index) {
                          final message = visibleMessages[index];
                          final isMine =
                              message.senderId == widget.currentUser.id;
                          final messageTextColor =
                              Theme.of(context).brightness == Brightness.dark
                              ? AppColors.darkTextPrimary
                              : AppColors.charcoal;
                          return LayoutBuilder(
                            builder: (context, constraints) => Align(
                              alignment: isMine
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: math.min(
                                    620,
                                    constraints.maxWidth * 0.78,
                                  ),
                                ),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        _profileColor(
                                          isMine
                                              ? widget.currentUser.id
                                              : activePeer.id,
                                        ).withValues(
                                          alpha:
                                              Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? 0.34
                                              : 0.5,
                                        ),
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(18),
                                      topRight: const Radius.circular(18),
                                      bottomLeft: Radius.circular(
                                        isMine ? 18 : 5,
                                      ),
                                      bottomRight: Radius.circular(
                                        isMine ? 5 : 18,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: isMine
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                    children: [
                                      _attachmentContent(
                                        message,
                                        messageTextColor,
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            DateFormat(
                                              'h:mm a',
                                            ).format(message.createdAt),
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: messageTextColor
                                                      .withValues(alpha: 0.85),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                          if (isMine) ...[
                                            const SizedBox(width: 4),
                                            Icon(
                                              message.isRead
                                                  ? Icons.done_all
                                                  : Icons.done,
                                              size: 14,
                                              color: message.isRead
                                                  ? AppColors.info
                                                  : Theme.of(context)
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                      top: BorderSide(color: Theme.of(context).dividerColor),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Attach a file',
                        onPressed: _sending || _recording
                            ? null
                            : _pickAttachment,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                      Expanded(
                        child: _recording
                            ? Row(
                                children: [
                                  const Icon(
                                    Icons.fiber_manual_record,
                                    size: 15,
                                    color: Colors.red,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Recording ${_recordingElapsed.inMinutes.remainder(60).toString().padLeft(2, '0')}:${_recordingElapsed.inSeconds.remainder(60).toString().padLeft(2, '0')}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                ],
                              )
                            : TextField(
                                controller: _msgCtrl,
                                minLines: 1,
                                maxLines: 5,
                                textInputAction: TextInputAction.newline,
                                decoration: InputDecoration(
                                  hintText: 'Write a message...',
                                  filled: true,
                                  fillColor: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.65),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide.none,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide.none,
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: BorderSide(
                                      color: AppColors.lavenderDark.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      if (_recording) ...[
                        IconButton(
                          tooltip: 'Cancel recording',
                          onPressed: _cancelVoiceRecording,
                          icon: const Icon(Icons.close),
                        ),
                        IconButton.filled(
                          tooltip: 'Send voice message',
                          onPressed: _sending
                              ? null
                              : _stopAndSendVoiceRecording,
                          icon: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send),
                        ),
                      ] else ...[
                        IconButton(
                          tooltip: 'Record voice message',
                          onPressed: _sending ? null : _startVoiceRecording,
                          icon: const Icon(Icons.mic_none),
                        ),
                        const SizedBox(width: 4),
                        IconButton.filled(
                          tooltip: 'Send message',
                          onPressed: _sending ? null : _send,
                          icon: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );

            return ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: Row(
                children: [
                  if (!isCompact) contactsPanel(),
                  Expanded(child: thread),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _VoiceMessagePlayer extends StatefulWidget {
  final String url;
  final Color textColor;

  const _VoiceMessagePlayer({required this.url, required this.textColor});

  @override
  State<_VoiceMessagePlayer> createState() => _VoiceMessagePlayerState();
}

class _VoiceMessagePlayerState extends State<_VoiceMessagePlayer> {
  late final AudioPlayer _player;
  StreamSubscription<PlayerState>? _stateSubscription;
  PlayerState _playerState = PlayerState.stopped;
  String? _error;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _stateSubscription = _player.onPlayerStateChanged.listen((state) {
      if (mounted) setState(() => _playerState = state);
    });
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    try {
      if (_playerState == PlayerState.playing) {
        await _player.pause();
      } else {
        await _player.play(UrlSource(widget.url));
      }
      if (mounted) setState(() => _error = null);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: _playerState == PlayerState.playing
              ? 'Pause voice message'
              : 'Play voice message',
          onPressed: _togglePlayback,
          icon: Icon(
            _playerState == PlayerState.playing
                ? Icons.pause_circle_filled
                : Icons.play_circle_fill,
            color: widget.textColor,
            size: 32,
          ),
        ),
        Text('Voice message', style: TextStyle(color: widget.textColor)),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Tooltip(
              message: _error!,
              child: Icon(Icons.error_outline, color: widget.textColor),
            ),
          ),
      ],
    );
  }
}

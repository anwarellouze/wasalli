import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'format.dart';
import 'models.dart';
import 'session.dart';
import 'widgets.dart';

enum ChatRole { client, driver }

class OrderChatScreen extends StatefulWidget {
  const OrderChatScreen({
    super.key,
    required this.orderId,
    required this.role,
    required this.otherPartyName,
  });

  final int orderId;
  final ChatRole role;
  final String otherPartyName;

  @override
  State<OrderChatScreen> createState() => _OrderChatScreenState();
}

class _OrderChatScreenState extends State<OrderChatScreen> {
  final _message = TextEditingController();
  final _scroll = ScrollController();
  Timer? _timer;
  List<OrderMessageDto> _messages = [];
  String? _error;
  bool _loading = true;
  bool _fetching = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final api = context.read<WasalliApi>();
      final messages = widget.role == ChatRole.client
          ? await api.clientMessages(widget.orderId)
          : await api.driverMessages(widget.orderId);
      if (!mounted) return;
      final shouldScroll = messages.length > _messages.length;
      setState(() {
        _messages = messages;
        _error = null;
        _loading = false;
      });
      if (shouldScroll) _scrollToLatest();
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = errorMessage(error);
          _loading = false;
        });
      }
    } finally {
      _fetching = false;
    }
  }

  Future<void> _send() async {
    final body = _message.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final api = context.read<WasalliApi>();
      if (widget.role == ChatRole.client) {
        await api.sendClientMessage(widget.orderId, body);
      } else {
        await api.sendDriverMessage(widget.orderId, body);
      }
      if (!mounted) return;
      _message.clear();
      await _load();
      _scrollToLatest();
    } catch (error) {
      if (mounted) showSnack(context, errorMessage(error), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<Session>().userId;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.otherPartyName),
            Text('Commande #${widget.orderId}',
                style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_error != null)
            MaterialBanner(
              content: Text(_error!),
              actions: [
                TextButton(onPressed: _load, child: const Text('Réessayer'))
              ],
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? const EmptyState(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'Début de la conversation',
                        message:
                            'Écrivez au livreur ou au client pour coordonner la livraison.',
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final own = message.senderId == userId;
                          final color = Theme.of(context).colorScheme;
                          return Align(
                            alignment: own
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.sizeOf(context).width * 0.78),
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: own ? color.primary : color.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: own
                                    ? null
                                    : Border.all(color: color.outlineVariant),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(message.body,
                                      style: TextStyle(
                                          color: own
                                              ? Colors.white
                                              : color.onSurface)),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatDateTime(message.sentAt),
                                    style: TextStyle(
                                      color: own
                                          ? Colors.white70
                                          : color.onSurfaceVariant,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _message,
                      maxLength: 1000,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Votre message…',
                        counterText: '',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Envoyer',
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

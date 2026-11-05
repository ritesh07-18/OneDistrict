import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class AdminSupportInboxView extends StatefulWidget {
  const AdminSupportInboxView({super.key});

  @override
  State<AdminSupportInboxView> createState() => _AdminSupportInboxViewState();
}

class _AdminSupportInboxViewState extends State<AdminSupportInboxView> {
  final _store = TestHomeStore.instance;
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _threadScrollController = ScrollController();
  String _selectedStatusFilter = 'All';
  String _searchQuery = '';
  TestSupportChat? _selectedChat;

  @override
  void dispose() {
    _replyController.dispose();
    _threadScrollController.dispose();
    super.dispose();
  }

  void _sendAdminReply(TestSupportChat chat) {
    final text = _replyController.text.trim();
    if (text.isEmpty) return;

    _store.sendAdminSupportReply(
      chatId: chat.id,
      replyText: text,
      adminUser: 'Founder Admin',
    );

    _replyController.clear();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_threadScrollController.hasClients) {
        _threadScrollController.animateTo(
          _threadScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final chats = _store.supportChats;

        final filteredChats = chats.where((c) {
          final matchesStatus = _selectedStatusFilter == 'All' ||
              c.status.toLowerCase() == _selectedStatusFilter.toLowerCase();
          final q = _searchQuery.toLowerCase();
          final matchesSearch = _searchQuery.isEmpty ||
              c.userName.toLowerCase().contains(q) ||
              c.userPhone.contains(q) ||
              (c.bookingId ?? '').toLowerCase().contains(q);
          return matchesStatus && matchesSearch;
        }).toList();

        // Default selected chat
        if (_selectedChat == null && filteredChats.isNotEmpty) {
          _selectedChat = filteredChats.first;
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left Chat Inbox List Panel
            SizedBox(
              width: 320,
              child: Container(
                color: TestColors.white,
                child: Column(
                  children: [
                    // Search & Status Header
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Support Inbox', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.black)),
                              DropdownButton<String>(
                                value: _selectedStatusFilter,
                                underline: const SizedBox.shrink(),
                                items: const [
                                  DropdownMenuItem(value: 'All', child: Text('All Chats', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                  DropdownMenuItem(value: 'open', child: Text('Open', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                  DropdownMenuItem(value: 'resolved', child: Text('Resolved', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                ],
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedStatusFilter = val);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            onChanged: (val) => setState(() => _searchQuery = val),
                            decoration: InputDecoration(
                              hintText: 'Search customer name, phone, booking ID...',
                              prefixIcon: const Icon(Icons.search, size: 18, color: TestColors.navy),
                              filled: true,
                              fillColor: TestColors.background,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: TestColors.cardBorder),

                    // Chat List
                    Expanded(
                      child: filteredChats.isEmpty
                          ? const Center(child: Text('No support chats found.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)))
                          : ListView.builder(
                              itemCount: filteredChats.length,
                              itemBuilder: (context, index) {
                                final chat = filteredChats[index];
                                final isSelected = _selectedChat?.id == chat.id;

                                return Container(
                                  color: isSelected ? TestColors.navy.withValues(alpha: 0.08) : Colors.transparent,
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                    onTap: () {
                                      setState(() => _selectedChat = chat);
                                      _store.markChatReadByAdmin(chat.id);
                                    },
                                    leading: CircleAvatar(
                                      backgroundColor: TestColors.navy,
                                      child: Text(chat.userName.isNotEmpty ? chat.userName[0].toUpperCase() : 'C', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                                    ),
                                    title: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(child: Text(chat.userName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13), overflow: TextOverflow.ellipsis)),
                                        if (chat.unreadAdminCount > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                                            child: Text('${chat.unreadAdminCount}', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)),
                                          ),
                                      ],
                                    ),
                                    subtitle: Text(
                                      chat.lastMessage,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11, color: TestColors.textMuted),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1, color: TestColors.cardBorder),

            // Right Conversation Detail Panel
            Expanded(
              child: _selectedChat == null
                  ? const Center(child: Text('Select a conversation from the left to view messages.'))
                  : Column(
                      children: [
                        // Chat Header & Linked Booking Info
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: TestColors.white,
                            border: Border(bottom: BorderSide(color: TestColors.cardBorder)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_selectedChat!.userName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: TestColors.black)),
                                  Text('${_selectedChat!.userPhone} • ${_selectedChat!.bookingId != null ? "Booking ID: ${_selectedChat!.bookingId}" : "General Customer Query"}', style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
                                ],
                              ),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _selectedChat!.status == 'open' ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _selectedChat!.status.toUpperCase(),
                                      style: TextStyle(
                                        color: _selectedChat!.status == 'open' ? const Color(0xFFB45309) : const Color(0xFF15803D),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  OutlinedButton(
                                    onPressed: () {
                                      final newStatus = _selectedChat!.status == 'open' ? 'resolved' : 'open';
                                      _store.toggleChatStatus(_selectedChat!.id, newStatus);
                                    },
                                    style: OutlinedButton.styleFrom(foregroundColor: TestColors.navy),
                                    child: Text(_selectedChat!.status == 'open' ? 'Mark Resolved' : 'Reopen Chat', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Message Thread Stream
                        Expanded(
                          child: ListView.builder(
                            controller: _threadScrollController,
                            padding: const EdgeInsets.all(20),
                            itemCount: _selectedChat!.messages.length,
                            itemBuilder: (context, index) {
                              final msg = _selectedChat!.messages[index];
                              final isAdmin = msg.senderType == 'admin';

                              return Align(
                                alignment: isAdmin ? Alignment.centerRight : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.45),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: isAdmin ? TestColors.navy : TestColors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: isAdmin ? null : Border.all(color: TestColors.cardBorder),
                                    boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 4, offset: Offset(0, 2))],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(msg.senderName, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: isAdmin ? const Color(0xFFCBD5E1) : TestColors.navy)),
                                      const SizedBox(height: 2),
                                      Text(
                                        msg.messageText,
                                        style: TextStyle(fontSize: 13, color: isAdmin ? Colors.white : TestColors.black, height: 1.3),
                                      ),
                                      const SizedBox(height: 4),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}',
                                          style: TextStyle(fontSize: 9.5, color: isAdmin ? const Color(0xFFCBD5E1) : TestColors.textMuted),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                        // Admin Reply Bar
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: TestColors.white,
                            border: Border(top: BorderSide(color: TestColors.cardBorder)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _replyController,
                                  onSubmitted: (_) => _sendAdminReply(_selectedChat!),
                                  decoration: InputDecoration(
                                    hintText: 'Type admin reply to ${_selectedChat!.userName}...',
                                    filled: true,
                                    fillColor: TestColors.background,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton.icon(
                                onPressed: () => _sendAdminReply(_selectedChat!),
                                icon: const Icon(Icons.send_rounded, size: 16),
                                label: const Text('Send Reply', style: TextStyle(fontWeight: FontWeight.w800)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TestColors.navy,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

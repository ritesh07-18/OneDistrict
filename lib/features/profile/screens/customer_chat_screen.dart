import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class CustomerChatScreen extends StatefulWidget {
  final String? initialBookingId;

  const CustomerChatScreen({super.key, this.initialBookingId});

  @override
  State<CustomerChatScreen> createState() => _CustomerChatScreenState();
}

class _CustomerChatScreenState extends State<CustomerChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String? _selectedBookingId;

  @override
  void initState() {
    super.initState();
    _selectedBookingId = widget.initialBookingId;
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;

    TestHomeStore.instance.sendCustomerSupportMessage(
      messageText: text,
      bookingId: _selectedBookingId,
    );

    _msgController.clear();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = TestHomeStore.instance;

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final messages = store.customerSupportMessages;
        final bookings = store.bookings;

        return Scaffold(
          backgroundColor: TestColors.background,
          appBar: AppBar(
            backgroundColor: TestColors.navy,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('OneDistrict Live Chat Support', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                Text(
                  _selectedBookingId != null ? 'Linked to Booking: $_selectedBookingId' : 'Official Support Team (9 AM - 8 PM IST)',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFCBD5E1)),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              // Optional Booking Selector Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: const BoxDecoration(
                  color: TestColors.white,
                  border: Border(bottom: BorderSide(color: TestColors.cardBorder)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.confirmation_number_outlined, size: 18, color: TestColors.navy),
                    const SizedBox(width: 8),
                    const Text('Link Query to Booking:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TestColors.black)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButton<String?>(
                        value: _selectedBookingId,
                        isExpanded: true,
                        underline: const SizedBox.shrink(),
                        hint: const Text('Select active booking (optional)', style: TextStyle(fontSize: 11.5, color: TestColors.textMuted)),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('General Enquiry', style: TextStyle(fontSize: 12))),
                          ...bookings.map((b) => DropdownMenuItem<String?>(
                                value: b.id,
                                child: Text('${b.id} - ${b.serviceName}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                              )),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedBookingId = val);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Chat Message Stream List
              Expanded(
                child: messages.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.chat_bubble_outline_rounded, size: 52, color: TestColors.textMuted),
                            SizedBox(height: 12),
                            Text('How can we help you today?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TestColors.black)),
                            SizedBox(height: 4),
                            Text('Type your question below to connect with OneDistrict support.', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final msg = messages[index];
                          final isCustomer = msg.senderType == 'customer';

                          return Align(
                            alignment: isCustomer ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: isCustomer ? TestColors.navy : TestColors.white,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(14),
                                  topRight: const Radius.circular(14),
                                  bottomLeft: Radius.circular(isCustomer ? 14 : 2),
                                  bottomRight: Radius.circular(isCustomer ? 2 : 14),
                                ),
                                border: isCustomer ? null : Border.all(color: TestColors.cardBorder),
                                boxShadow: const [
                                  BoxShadow(color: Color(0x0A000000), blurRadius: 4, offset: Offset(0, 2)),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (!isCustomer) ...[
                                    Text(msg.senderName, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: TestColors.navy)),
                                    const SizedBox(height: 2),
                                  ],
                                  Text(
                                    msg.messageText,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isCustomer ? Colors.white : TestColors.black,
                                      height: 1.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}',
                                        style: TextStyle(fontSize: 9.5, color: isCustomer ? const Color(0xFFCBD5E1) : TestColors.textMuted),
                                      ),
                                      if (isCustomer) ...[
                                        const SizedBox(width: 4),
                                        Icon(
                                          msg.isRead ? Icons.done_all_rounded : Icons.check_rounded,
                                          size: 13,
                                          color: msg.isRead ? Colors.lightBlueAccent : const Color(0xFFCBD5E1),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // Bottom Send Input Bar
              Container(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 10,
                  bottom: MediaQuery.of(context).padding.bottom + 10,
                ),
                decoration: const BoxDecoration(
                  color: TestColors.white,
                  border: Border(top: BorderSide(color: TestColors.cardBorder)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgController,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: 'Type your support message...',
                          hintStyle: const TextStyle(fontSize: 13, color: TestColors.textMuted),
                          filled: true,
                          fillColor: TestColors.background,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: TestColors.navy,
                      child: IconButton(
                        icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                        onPressed: _sendMessage,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

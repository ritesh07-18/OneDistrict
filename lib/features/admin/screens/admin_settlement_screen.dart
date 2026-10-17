import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/features/admin/screens/admin_payout_statement_screen.dart';
import 'package:onedistrict/features/admin/test_tools.dart';
import 'package:onedistrict/features/admin/widgets/admin_test_tools_card.dart';

/// Admin-only money surface: how every rupee of an order splits between the
/// platform, the store and the delivery partner, plus the store payout cycle.
class AdminSettlementScreen extends StatefulWidget {
  const AdminSettlementScreen({super.key});

  @override
  State<AdminSettlementScreen> createState() => _AdminSettlementScreenState();
}

class _AdminSettlementScreenState extends State<AdminSettlementScreen> {
  int _days = 30;
  bool _loading = true;
  String _error = '';
  Map<String, dynamic> _summary = const {};
  Map<String, dynamic> _settings = const {};
  List _byStore = const [];
  List _byPartner = const [];
  List _orders = const [];
  List _payouts = const [];
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final to = DateTime.now();
      final from = to.subtract(Duration(days: _days));
      final results = await Future.wait([
        GroceryService.fetchSettlementSummary(from: from, to: to),
        GroceryService.fetchSettlementSettings(),
        GroceryService.fetchSettlementByStore(from: from, to: to),
        GroceryService.fetchSettlementByPartner(from: from, to: to),
        GroceryService.fetchSettlementOrders(from: from, to: to),
        GroceryService.fetchStorePayouts(),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as Map<String, dynamic>;
        _settings = results[1] as Map<String, dynamic>;
        _byStore = results[2] as List;
        _byPartner = results[3] as List;
        _orders = results[4] as List;
        _payouts = results[5] as List;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userErrorMessage(e);
      });
    }
  }

  num _n(Map m, String k) => (m[k] as num?) ?? 0;

  String _money(dynamic v) {
    final n = (v as num?) ?? 0;
    return '\u20B9${n.toStringAsFixed(2)}';
  }

  String _dt(dynamic v) {
    if (v == null) return '';
    final s = v.toString();
    return s.length >= 10 ? s.substring(0, 10) : s;
  }

  Future<void> _toggleCod(bool value) async {
    try {
      final res = await GroceryService.setCodEnabled(value);
      if (!mounted) return;
      setState(() =>
          _settings = {..._settings, 'cod_enabled': res});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(value ? 'COD enabled' : 'COD disabled')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userErrorMessage(e))));
    }
  }

  Future<void> _updateGateway({double? pct, String? bearer}) async {
    try {
      await GroceryService.updateSettlementConfig(
        gatewayFeePct: pct,
        gatewayFeeBearer: bearer,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userErrorMessage(e))));
    }
  }

  Future<void> _runPayouts() async {
    try {
      final res = await GroceryService.runStorePayouts();
      if (!mounted) return;
      final dry = res['dry_run'] == true;
      final stores = res['stores'] ?? 0;
      final total = res['total_amount'] ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(
            '${dry ? 'Dry run: ' : ''}$stores store payout(s), total ${_money(total)}')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userErrorMessage(e))));
    }
  }

  Future<void> _payoutAction(String action, int id) async {
    try {
      if (action == 'approve') {
        await GroceryService.approveStorePayout(id);
      } else if (action == 'paid') {
        await GroceryService.markStorePayoutPaid(id);
      } else {
        await GroceryService.cancelStorePayout(id);
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userErrorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('transactions_settlement')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: tr('retry'),
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final d in const [7, 30, 90])
                  ChoiceChip(
                    label: Text('${d}d'),
                    selected: _days == d,
                    onSelected: (_) {
                      setState(() => _days = d);
                      _load();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error.isNotEmpty)
              _errorView(tr)
            else ...[
              _summaryCards(),
              const SizedBox(height: 16),
              _settingsCard(),
              const SizedBox(height: 16),
              _tabs(),
              const SizedBox(height: 8),
              if (_tab == 0) _storeList(),
              if (_tab == 1) _partnerList(),
              if (_tab == 2) _orderList(),
              if (_tab == 3) _payoutList(),
              if (kGroceryTestToolsEnabled) ...[
                const SizedBox(height: 16),
                AdminTestToolsCard(onCleared: _load),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _errorView(String Function(String) tr) => Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Center(
          child: Column(
            children: [
              const Icon(Icons.error_outline, size: 44, color: Colors.grey),
              const SizedBox(height: 10),
              Text(_error, style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: Text(tr('retry')),
              ),
            ],
          ),
        ),
      );

  Widget _summaryCards() {
    final revenue = _n(_summary, 'customer_revenue');
    final companyNet = _n(_summary, 'company_net');
    final storeShare = _n(_summary, 'store_share');
    final partnerShare = _n(_summary, 'partner_share');
    final gateway = _n(_summary, 'gateway_fees');
    final orders = _n(_summary, 'orders').toInt();
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: 'Customer Revenue',
                value: _money(revenue),
                icon: Icons.currency_rupee,
                color: const Color(0xFF2563EB),
                subtitle: '$orders orders',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                title: 'Company Net',
                value: _money(companyNet),
                icon: Icons.account_balance_wallet_outlined,
                color: companyNet >= 0
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFEF4444),
                subtitle: 'After gateway & payouts',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: 'Store Share',
                value: _money(storeShare),
                icon: Icons.storefront_outlined,
                color: const Color(0xFF6B7280),
                subtitle: 'Goods, net of commission',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                title: 'Partner Payout',
                value: _money(partnerShare),
                icon: Icons.delivery_dining_outlined,
                color: const Color(0xFF9333EA),
                subtitle: 'Delivery earnings',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: 'Gateway Fees',
                value: _money(gateway),
                icon: Icons.credit_card_outlined,
                color: const Color(0xFFF59E0B),
                subtitle: 'Online payments only',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _settingsCard() {
    final codEnabled = _settings['cod_enabled'] == true;
    final pct = (_settings['gateway_fee_pct'] as num?)?.toDouble() ?? 0;
    final bearer = (_settings['gateway_fee_bearer'] ?? 'company').toString();
    return _SectionCard(
      title: 'Settings',
      icon: Icons.tune,
      child: Column(
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: codEnabled,
            onChanged: _toggleCod,
            title: const Text('Cash on Delivery'),
            subtitle: Text(codEnabled
                ? 'COD orders are accepted'
                : 'COD disabled — customers must pay online'),
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Gateway fee'),
            subtitle: Text('${pct.toStringAsFixed(2)}% borne by $bearer'),
            trailing: DropdownButton<String>(
              value: bearer == 'customer' ? 'customer' : 'company',
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 'company', child: Text('Company')),
                DropdownMenuItem(value: 'customer', child: Text('Customer')),
              ],
              onChanged: (v) {
                if (v != null) _updateGateway(bearer: v);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    const labels = ['By Store', 'By Partner', 'Orders', 'Store Payouts'];
    return Wrap(
      spacing: 8,
      children: [
        for (var i = 0; i < labels.length; i++)
          ChoiceChip(
            label: Text(labels[i]),
            selected: _tab == i,
            onSelected: (_) => setState(() => _tab = i),
          ),
      ],
    );
  }

  Widget _storeList() {
    if (_byStore.isEmpty) return const _Empty('No store activity in this window');
    return _SectionCard(
      title: 'Store settlements',
      icon: Icons.storefront_outlined,
      child: Column(
        children: [
          for (final s in _byStore)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text((s['store_name'] ?? 'Store').toString()),
              subtitle: Text(
                  '${(s['orders'] ?? 0)} orders · share ${_money(s['store_share'])}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_money(s['customer_revenue']),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('revenue',
                      style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _partnerList() {
    if (_byPartner.isEmpty) return const _Empty('No delivery activity in this window');
    return _SectionCard(
      title: 'Partner earnings',
      icon: Icons.delivery_dining_outlined,
      child: Column(
        children: [
          for (final p in _byPartner)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text((p['partner_name'] ?? 'Partner').toString()),
              subtitle: Text('${(p['deliveries'] ?? 0)} deliveries'),
              trailing: Text(_money(p['partner_share']),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }

  Widget _orderList() {
    if (_orders.isEmpty) return const _Empty('No orders in this window');
    return _SectionCard(
      title: 'Order ledger',
      icon: Icons.receipt_long_outlined,
      child: Column(
        children: [
          for (final o in _orders.take(100))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                  'Order #${o['order_id']} · ${(o['store_name'] ?? '').toString()}'),
              subtitle: Text(
                  '${_dt(o['created_at'])} · ${(o['payment_method'] ?? '').toString()} · net ${_money(o['company_net'])}'),
              trailing: Text(_money(o['customer_total']),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }

  Widget _payoutList() {
    return _SectionCard(
      title: 'Store payouts',
      icon: Icons.payments_outlined,
      trailing: FilledButton.icon(
        onPressed: _runPayouts,
        icon: const Icon(Icons.play_arrow, size: 18),
        label: const Text('Run payouts'),
      ),
      child: _payouts.isEmpty
          ? const _Empty('No payouts generated yet')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in _payouts)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                (p['store_name'] ?? 'Store').toString(),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(_money(p['total_amount']),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            IconButton(
                              tooltip: 'Statement',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.description_outlined,
                                  size: 20, color: Color(0xFF2563EB)),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AdminPayoutStatementScreen(
                                    payout: Map<String, dynamic>.from(p),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${_dt(p['period_start'])} → ${_dt(p['period_end'])}',
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey[600]),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              (p['status'] ?? '').toString(),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[700],
                                  fontWeight: FontWeight.w600),
                            ),
                            ..._payoutActions(p),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  List<Widget> _payoutActions(Map p) {
    final id = (p['id'] as num?)?.toInt();
    if (id == null) return const [];
    final status = (p['status'] ?? '').toString();
    if (status == 'pending') {
      return [
        IconButton(
          tooltip: 'Approve',
          icon: const Icon(Icons.check_circle_outline, color: Color(0xFF16A34A)),
          onPressed: () => _payoutAction('approve', id),
        ),
        IconButton(
          tooltip: 'Cancel',
          icon: const Icon(Icons.cancel_outlined, color: Color(0xFFEF4444)),
          onPressed: () => _payoutAction('cancel', id),
        ),
      ];
    }
    if (status == 'approved') {
      return [
        IconButton(
          tooltip: 'Mark paid',
          icon: const Icon(Icons.done_all, color: Color(0xFF2563EB)),
          onPressed: () => _payoutAction('paid', id),
        ),
      ];
    }
    return const [];
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: const Color(0xFF2563EB)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(fontSize: 12.5, color: Colors.grey[600])),
                const SizedBox(height: 2),
                Text(value,
                    style: TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold, color: color)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(fontSize: 11, color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(text, style: TextStyle(color: Colors.grey[600])),
      ),
    );
  }
}

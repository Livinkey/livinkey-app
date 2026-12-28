import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/api_service.dart';
import '../../services/session_manager.dart';
import '../../utils/constants.dart';
import '../../widgets/common/snackbar_helper.dart';

/// Checkout flow for a tenant:
///
///  1. REQUEST   - choose a leaving date at least one month away and send the request.
///  2. WAIT      - the property team approves or rejects it (a rejection comes with a reason).
///  3. CHECK OUT - only after approval, on/after the approved leaving date and with no dues, the tenant
///                 checks out here. The security deposit is returned by the property team (any payment method).
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const Color _red = Color(0xFFE53935);
  static const Color _amber = Color(0xFFFFA726);

  final ApiService _api = ApiService();
  final TextEditingController _reason = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  String? _error;

  String _state = 'none'; // none | pending | approved | rejected
  Map<String, dynamic>? _request;
  bool _canCheckout = false;
  List<String> _blockers = const [];
  DateTime? _minLeaving;
  DateTime? _picked;
  double _due = 0;
  int _unpaidBills = 0;
  double _deposit = 0;
  bool _securityShared = false;
  bool _securityReturned = false;
  String? _pg;
  String? _room;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- data

  double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

  DateTime? _date(dynamic v) {
    if (v == null) return null;
    final s = v.toString();
    if (s.isEmpty) return null;
    return DateTime.tryParse(s.length >= 10 ? s.substring(0, 10) : s);
  }

  String _fmt(DateTime? d) => d == null ? '—' : DateFormat('d MMM yyyy').format(d);
  String _money(double v) => '₹${NumberFormat('#,##,##0.##', 'en_IN').format(v)}';

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final res = await _api.getCheckoutStatus();
    if (!mounted) return;
    if (res['success'] == true && res['data'] is Map) {
      final d = Map<String, dynamic>.from(res['data'] as Map);
      final policy = d['policy'] is Map ? Map<String, dynamic>.from(d['policy'] as Map) : <String, dynamic>{};
      final stay = d['stay'] is Map ? Map<String, dynamic>.from(d['stay'] as Map) : <String, dynamic>{};
      final dues = d['dues'] is Map ? Map<String, dynamic>.from(d['dues'] as Map) : <String, dynamic>{};
      setState(() {
        _state = (d['state'] ?? 'none').toString();
        _request = d['request'] is Map ? Map<String, dynamic>.from(d['request'] as Map) : null;
        _canCheckout = d['can_checkout'] == true;
        _blockers = (d['blockers'] is List) ? (d['blockers'] as List).map((e) => e.toString()).toList() : const [];
        _minLeaving = _date(policy['min_leaving_date']);
        if (_picked != null && _minLeaving != null && _picked!.isBefore(_minLeaving!)) _picked = null;
        _due = _num(dues['outstanding_amount']);
        _unpaidBills = _num(dues['unpaid_bills']).toInt();
        _deposit = _num(stay['security_fee']);
        _securityShared = stay['security_shared'] == true;
        _securityReturned = stay['security_returned'] == true;
        _pg = stay['pg_name']?.toString();
        _room = stay['room_number']?.toString();
        _loading = false;
        _error = null;
      });
    } else {
      setState(() {
        _error = (res['message'] ?? 'Could not load your checkout details.').toString();
        _loading = false;
      });
    }
  }

  // ---------------------------------------------------------------- actions

  Future<void> _pickDate() async {
    final min = _minLeaving ?? DateTime.now().add(const Duration(days: 30));
    final picked = await showDatePicker(
      context: context,
      initialDate: _picked ?? min,
      firstDate: min,
      lastDate: min.add(const Duration(days: 365 * 2)),
      helpText: 'Choose your leaving date',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(primary: kLivinkeyGreen, onPrimary: Colors.black, surface: Color(0xFF161616)),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _picked = picked);
  }

  Future<void> _sendRequest() async {
    if (_picked == null) {
      SnackbarHelper.showError(context, 'Please choose your leaving date first.');
      return;
    }
    setState(() => _busy = true);
    final res = await _api.requestCheckout(
      leavingDate: DateFormat('yyyy-MM-dd').format(_picked!),
      reason: _reason.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      _reason.clear();
      _picked = null;
      SnackbarHelper.showSuccess(context, (res['message'] ?? 'Checkout request sent.').toString());
      await _load(silent: true);
    } else {
      SnackbarHelper.showError(context, (res['message'] ?? 'Could not send your request.').toString());
      if (res['code'] == 'REQUEST_EXISTS') await _load(silent: true);
    }
  }

  Future<void> _withdraw() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161616),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Withdraw request?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Text(
          _state == 'approved'
              ? 'Your approved checkout will be cancelled and you will keep your room. You can send a new request any time.'
              : 'Your request will be cancelled and you will keep your room. You can send a new request any time.',
          style: TextStyle(color: Colors.white.withOpacity(0.75), height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Keep it', style: TextStyle(color: Colors.white.withOpacity(0.6)))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: _red, foregroundColor: Colors.white, elevation: 0),
            child: const Text('Withdraw', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    final res = await _api.cancelCheckoutRequest();
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      SnackbarHelper.showSuccess(context, (res['message'] ?? 'Request withdrawn.').toString());
    } else {
      SnackbarHelper.showError(context, (res['message'] ?? 'Could not withdraw your request.').toString());
    }
    await _load(silent: true);
  }

  Future<void> _confirmAndCheckout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _ConfirmCheckoutDialog(),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final res = await _api.completeCheckout();
    if (!mounted) return;
    setState(() => _busy = false);

    if (res['success'] == true) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF161616),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: const Column(
            children: [
              Icon(Icons.check_circle_rounded, color: kLivinkeyGreen, size: 54),
              SizedBox(height: 12),
              Text('Checked out', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ],
          ),
          content: Text(
            (res['message'] ?? 'You have checked out successfully.').toString(),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withOpacity(0.7), height: 1.4),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(backgroundColor: kLivinkeyGreen, foregroundColor: Colors.black, elevation: 0),
              child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
      await SessionManager().logout();
    } else {
      SnackbarHelper.showError(context, (res['message'] ?? 'Could not complete your checkout.').toString());
      await _load(silent: true);
    }
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kLivinkeyBlack,
      appBar: AppBar(title: const Text('Check out')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kLivinkeyGreen))
          : _error != null
              ? _errorView()
              : RefreshIndicator(
                  color: kLivinkeyGreen,
                  onRefresh: () => _load(silent: true),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      _header(),
                      const SizedBox(height: 14),
                      if (_state == 'pending') ..._pendingView(),
                      if (_state == 'approved') ..._approvedView(),
                      if (_state == 'none' || _state == 'rejected') ..._requestView(),
                    ],
                  ),
                ),
    );
  }

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 48, color: Colors.white.withOpacity(0.3)),
              const SizedBox(height: 14),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withOpacity(0.7))),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _load,
                style: OutlinedButton.styleFrom(foregroundColor: kLivinkeyGreen, side: const BorderSide(color: kLivinkeyGreen)),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );

  BoxDecoration _card({Color? tint}) => BoxDecoration(
        color: (tint ?? Colors.white).withOpacity(tint == null ? 0.04 : 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: (tint ?? Colors.white).withOpacity(tint == null ? 0.07 : 0.3)),
      );

  Widget _header() => Container(
        padding: const EdgeInsets.all(16),
        decoration: _card(),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.orange.withOpacity(0.14), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.logout_rounded, color: Colors.orange),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              [if ((_pg ?? '').isNotEmpty) _pg!, if ((_room ?? '').isNotEmpty) 'Room $_room'].join(' · '),
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ]),
      );

  Widget _depositNote() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kLivinkeyGreen.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kLivinkeyGreen.withOpacity(0.2)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.payments_rounded, color: kLivinkeyGreen),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _securityReturned
                  ? 'The security for your room has already been returned.'
                  : _deposit > 0
                      ? '${_securityShared ? 'Your room\'s security of ${_money(_deposit)} (one amount for the whole room, returned once)' : 'Your security deposit of ${_money(_deposit)}'} will be returned by the property team after you check out, by cash, UPI, bank transfer or another method.'
                      : 'No security deposit is recorded for your stay.',
              style: TextStyle(color: Colors.white.withOpacity(0.85), height: 1.4, fontSize: 13),
            ),
          ),
        ]),
      );

  // -- state: none / rejected ------------------------------------------------

  List<Widget> _requestView() {
    final min = _minLeaving;
    final rejected = _state == 'rejected' && _request != null;
    return [
      if (rejected) ...[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _card(tint: _red),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.cancel_rounded, color: _red),
              SizedBox(width: 10),
              Expanded(child: Text('Your last request was not approved', style: TextStyle(color: _red, fontWeight: FontWeight.w800, fontSize: 15))),
            ]),
            const SizedBox(height: 10),
            Text('Reason from the property team:', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
            const SizedBox(height: 4),
            Text((_request!['decision_note'] ?? '—').toString(), style: const TextStyle(color: Colors.white, height: 1.4)),
            const SizedBox(height: 6),
            Text('You can send a new request below.', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12.5)),
          ]),
        ),
        const SizedBox(height: 14),
      ],
      Container(
        padding: const EdgeInsets.all(18),
        decoration: _card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('HOW CHECKOUT WORKS', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          _step('1', 'Request at least 1 month before your leaving date.'),
          _step('2', 'The property team reviews it and approves or declines. You get a notification either way.'),
          _step('3', 'Once approved, you check out here on or after your leaving date, with no dues pending.'),
          _step('4', 'Your security deposit is returned by cash, UPI, bank transfer or another method.'),
        ]),
      ),
      const SizedBox(height: 14),
      _depositNote(),
      const SizedBox(height: 18),
      Text('Leaving date', style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 12, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      InkWell(
        onTap: _busy ? null : _pickDate,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: (_picked == null ? Colors.white : kLivinkeyGreen).withOpacity(_picked == null ? 0.1 : 0.6)),
          ),
          child: Row(children: [
            Icon(Icons.event_rounded, color: _picked == null ? Colors.white54 : kLivinkeyGreen),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _picked == null ? 'Choose a date' : _fmt(_picked),
                style: TextStyle(color: _picked == null ? Colors.white54 : Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white38),
          ]),
        ),
      ),
      if (min != null)
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text('Earliest date you can choose: ${_fmt(min)}', style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 12)),
        ),
      const SizedBox(height: 14),
      TextField(
        controller: _reason,
        maxLength: 300,
        maxLines: 2,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: 'Reason for leaving (optional)',
          labelStyle: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
          counterStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
          filled: true,
          fillColor: Colors.white.withOpacity(0.05),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kLivinkeyGreen)),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          onPressed: _busy ? null : _sendRequest,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
              : const Icon(Icons.send_rounded),
          label: Text(_busy ? 'Sending…' : 'Send checkout request', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          style: ElevatedButton.styleFrom(
            backgroundColor: kLivinkeyGreen,
            foregroundColor: Colors.black,
            disabledBackgroundColor: Colors.white.withOpacity(0.08),
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
    ];
  }

  // -- state: pending --------------------------------------------------------

  List<Widget> _pendingView() {
    final r = _request ?? const <String, dynamic>{};
    return [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: _card(tint: _amber),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.hourglass_top_rounded, color: _amber),
            SizedBox(width: 10),
            Text('Waiting for approval', style: TextStyle(color: _amber, fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
          const SizedBox(height: 14),
          _kv('Requested leaving date', _fmt(_date(r['requested_leaving_date']))),
          if ((r['tenant_reason'] ?? '').toString().isNotEmpty) _kv('Your reason', r['tenant_reason'].toString()),
          const SizedBox(height: 4),
          Text(
            'The property team will review your request. You will get a notification as soon as they decide.',
            style: TextStyle(color: Colors.white.withOpacity(0.7), height: 1.4, fontSize: 13),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      _depositNote(),
      const SizedBox(height: 18),
      _withdrawButton('Withdraw request'),
    ];
  }

  // -- state: approved -------------------------------------------------------

  List<Widget> _approvedView() {
    final r = _request ?? const <String, dynamic>{};
    final leaving = _date(r['approved_leaving_date']);
    final tooEarly = _blockers.contains('LEAVING_DATE_NOT_REACHED');
    final hasDues = _blockers.contains('DUES_PENDING') || _due > 0.005;
    final now = DateTime.now();
    final days = leaving == null ? 0 : leaving.difference(DateTime(now.year, now.month, now.day)).inDays;
    final note = (r['decision_note'] ?? '').toString();

    return [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: _card(tint: kLivinkeyGreen),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.verified_rounded, color: kLivinkeyGreen),
            SizedBox(width: 10),
            Text('Checkout approved', style: TextStyle(color: kLivinkeyGreen, fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
          const SizedBox(height: 14),
          _kv('Leaving date', _fmt(leaving)),
          if (tooEarly && days > 0) _kv('Starts in', days == 1 ? '1 day' : '$days days'),
          if (note.isNotEmpty) _kv('Note from the team', note),
        ]),
      ),
      const SizedBox(height: 14),
      _depositNote(),
      if (hasDues) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _card(tint: const Color(0xFFEF5350)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.error_outline_rounded, color: Color(0xFFEF5350)),
              const SizedBox(width: 10),
              Text('${_money(_due)} still due', style: const TextStyle(color: Color(0xFFEF5350), fontSize: 16, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 8),
            Text(
              'You have $_unpaidBills unpaid ${_unpaidBills == 1 ? 'bill' : 'bills'}. Please clear your dues from the Payments tab before you check out.',
              style: TextStyle(color: Colors.white.withOpacity(0.7), height: 1.4, fontSize: 13),
            ),
          ]),
        ),
      ],
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _point('Checking out ends your stay and frees your bed.'),
          _point('You will be signed out and can no longer use this app.'),
          _point('Check out on your leaving date, after returning your room key.'),
        ]),
      ),
      const SizedBox(height: 18),
      SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          onPressed: (_busy || !_canCheckout) ? null : _confirmAndCheckout,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.logout_rounded),
          label: Text(
            _busy
                ? 'Checking out…'
                : tooEarly
                    ? 'Available from ${_fmt(leaving)}'
                    : hasDues
                        ? 'Clear dues to check out'
                        : 'Check out',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _red,
            foregroundColor: Colors.white,
            disabledBackgroundColor: Colors.white.withOpacity(0.08),
            disabledForegroundColor: Colors.white.withOpacity(0.4),
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
      const SizedBox(height: 8),
      _withdrawButton('Changed your mind? Withdraw'),
    ];
  }

  // -- bits ------------------------------------------------------------------

  Widget _withdrawButton(String label) => Center(
        child: TextButton(
          onPressed: _busy ? null : _withdraw,
          child: Text(label, style: TextStyle(color: Colors.white.withOpacity(0.6), fontWeight: FontWeight.w600)),
        ),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
          const SizedBox(height: 2),
          Text(v, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700, height: 1.3)),
        ]),
      );

  Widget _step(String n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: kLivinkeyGreen.withOpacity(0.16), shape: BoxShape.circle),
            child: Text(n, style: const TextStyle(color: kLivinkeyGreen, fontSize: 12, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: Colors.white.withOpacity(0.78), height: 1.4, fontSize: 13.5))),
        ]),
      );

  Widget _point(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: kLivinkeyGreen, shape: BoxShape.circle)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: TextStyle(color: Colors.white.withOpacity(0.78), height: 1.4, fontSize: 13.5))),
          ],
        ),
      );
}

class _ConfirmCheckoutDialog extends StatefulWidget {
  const _ConfirmCheckoutDialog();

  @override
  State<_ConfirmCheckoutDialog> createState() => _ConfirmCheckoutDialogState();
}

class _ConfirmCheckoutDialogState extends State<_ConfirmCheckoutDialog> {
  final TextEditingController _c = TextEditingController();
  bool get _ok => _c.text.trim().toUpperCase() == 'CHECKOUT';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF161616),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: Colors.white.withOpacity(0.08))),
      title: const Row(children: [
        Icon(Icons.warning_amber_rounded, color: Colors.orange),
        SizedBox(width: 10),
        Expanded(child: Text('Check out for good?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18))),
      ]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You are about to end your stay. You will be signed out immediately.',
            style: TextStyle(color: Colors.white.withOpacity(0.75), height: 1.4),
          ),
          const SizedBox(height: 14),
          Text('Type CHECKOUT to confirm', style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12)),
          const SizedBox(height: 6),
          TextField(
            controller: _c,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: Colors.white, letterSpacing: 2, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withOpacity(0.12))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withOpacity(0.12))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.orange)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Stay', style: TextStyle(color: Colors.white.withOpacity(0.6), fontWeight: FontWeight.w600)),
        ),
        ElevatedButton(
          onPressed: _ok ? () => Navigator.pop(context, true) : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE53935),
            foregroundColor: Colors.white,
            disabledBackgroundColor: Colors.white.withOpacity(0.08),
            elevation: 0,
          ),
          child: const Text('Check out', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

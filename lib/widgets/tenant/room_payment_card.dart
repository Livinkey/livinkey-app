// lib/widgets/tenant/room_payment_card.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../models/bill_model.dart';
import '../../services/api_service.dart';
import '../../services/upi_payment_service.dart';
import '../../utils/constants.dart';
import '../common/snackbar_helper.dart';
import 'upi_app_sheet.dart';

String _inr(double v) =>
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: v == v.roundToDouble() ? 0 : 2).format(v);

/// Shown after a split bill: lets one roommate pay every share at once.
class RoomPaymentCard extends StatelessWidget {
  final RoomPayment payment;
  final Future<void> Function() onSubmitted;

  const RoomPaymentCard({super.key, required this.payment, required this.onSubmitted});

  @override
  Widget build(BuildContext context) {
    final title = [
      'Room ${payment.roomNumber ?? ''}'.trim(),
      if (payment.billingMonth != null) payment.billingMonth!,
    ].join(' · ');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLivinkeyGreen.withOpacity(0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.groups_rounded, color: kLivinkeyGreen, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
          ),
        ]),
        const SizedBox(height: 10),
        for (final s in payment.shares)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(
                child: Text(s.isMe ? '${s.tenantName} (you)' : s.tenantName,
                    style: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 13)),
              ),
              Text(s.dueAmount > 0 ? _inr(s.dueAmount) : 'Paid',
                  style: TextStyle(
                      color: s.dueAmount > 0 ? Colors.white : kLivinkeyGreen,
                      fontSize: 13,
                      fontWeight: FontWeight.w700)),
            ]),
          ),
        const SizedBox(height: 10),
        if (!payment.canPay)
          Text(payment.reason ?? 'This room payment is not available right now.',
              style: const TextStyle(color: Color(0xFFFFA726), fontSize: 12))
        else
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: kLivinkeyGreen, foregroundColor: Colors.black),
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: const Color(0xFF141414),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
                builder: (_) => _RoomPaySheet(payment: payment, onSubmitted: onSubmitted),
              ),
              icon: const Icon(Icons.payments_rounded, size: 18),
              label: Text('Pay for whole room · ${_inr(payment.totalDue)}'),
            ),
          ),
      ]),
    );
  }
}

class _RoomPaySheet extends StatefulWidget {
  final RoomPayment payment;
  final Future<void> Function() onSubmitted;

  const _RoomPaySheet({required this.payment, required this.onSubmitted});

  @override
  State<_RoomPaySheet> createState() => _RoomPaySheetState();
}

class _RoomPaySheetState extends State<_RoomPaySheet> {
  final ApiService _api = ApiService();
  String? _screenshot;
  bool _busy = false;

  RoomPayment get p => widget.payment;

  Future<void> _openUpi() async {
    setState(() => _busy = true);
    final response = await _api.generatePaymentQR(scope: 'room', billId: p.billId, amount: p.totalDue);
    if (!mounted) return;
    setState(() => _busy = false);
    if (response['success'] != true) {
      SnackbarHelper.showError(context, response['message']?.toString() ?? 'Unable to open a payment app');
      return;
    }
    final query = UpiPaymentService.queryFrom(response['data']?['upi_link']?.toString());
    if (query == null) {
      SnackbarHelper.showError(context, 'UPI payment is not available. Please use the bank details below.');
      return;
    }
    await UpiAppSheet.show(context, upiQuery: query, amountLabel: _inr(p.totalDue));
  }

  Future<void> _pickScreenshot() async {
    try {
      final file = await ImagePicker().pickImage(
          source: ImageSource.gallery, imageQuality: 80, maxWidth: 1024, maxHeight: 1024);
      if (file == null) return;
      final value = kIsWeb ? 'data:image/jpeg;base64,${base64Encode(await file.readAsBytes())}' : file.path;
      if (mounted) setState(() => _screenshot = value);
    } catch (_) {
      if (mounted) SnackbarHelper.showError(context, 'Failed to pick image');
    }
  }

  Future<void> _submit() async {
    if (_screenshot == null) {
      SnackbarHelper.showError(context, 'Please upload a payment screenshot');
      return;
    }
    setState(() => _busy = true);
    final response = await _api.submitPaymentProof(
      billId: p.billId,
      paymentScope: 'room',
      paymentTargetBillId: p.billId,
      amountPaid: p.totalDue,
      paymentScreenshot: _screenshot!,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (response['success'] == true) {
      SnackbarHelper.showSuccess(context, 'Room payment submitted for verification.');
      Navigator.pop(context);
      await widget.onSubmitted();
    } else {
      SnackbarHelper.showError(context, response['message']?.toString() ?? 'Failed to submit proof');
    }
  }

  Widget _detail(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        SizedBox(width: 110, child: Text(label, style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 12))),
        Expanded(child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.copy_rounded, size: 16, color: Colors.white.withOpacity(0.5)),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            SnackbarHelper.showSuccess(context, '$label copied');
          },
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Pay for the whole room · ${_inr(p.totalDue)}',
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('This clears every roommate\'s share once the property team verifies it.',
              style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 12)),
          const SizedBox(height: 14),
          _detail('UPI ID', p.upiId),
          _detail('Account holder', p.accountHolder),
          _detail('Bank', p.bankName),
          _detail('Account no.', p.accountNumber),
          _detail('IFSC', p.ifscCode),
          const SizedBox(height: 12),
          if (p.upiId != null && p.upiId!.trim().isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _openUpi,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Pay with a UPI app'),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _pickScreenshot,
              icon: Icon(_screenshot == null ? Icons.upload_file_rounded : Icons.check_circle_rounded, size: 18),
              label: Text(_screenshot == null ? 'Attach payment screenshot' : 'Screenshot attached · change'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kLivinkeyGreen, foregroundColor: Colors.black),
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Submit proof', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ),
    );
  }
}

import 'package:livinkey/models/auth_models.dart';

class BillModel {
  final int id;
  final int tenantId;
  final String? billingMonth;
  final DateTime? periodFrom;
  final DateTime? periodTill;
  final double rentAmount;
  /// False when this bill was deliberately sent without rent (e.g. already paid).
  final bool rentIncluded;
  final String? rentNote;
  final double electricityAmount;
  final double? electricityUnits;

  /// Meter readings (set when the bill was made from meter readings).
  /// A two-meter PG has a main meter and an inverter meter.
  final bool dualMeter;
  final double? previousReading;
  final double? currentReading;
  final double? mainUnits;
  final double? inverterPreviousReading;
  final double? inverterCurrentReading;
  final double? inverterUnits;
  final double maintenanceAmount;
  final double otherCharges;
  final String? otherChargesNote;
  final double totalAmount;
  final double paidAmount;
  final double fineAmount;
  final String status;
  final String? paymentQr;
  final String? partialPaymentQr;
  final String? adminQr;
  final String? paymentBankName;
  final String? paymentAccountHolderName;
  final String? paymentAccountNumber;
  final String? paymentIfscCode;
  final String? paymentUpiId;
  final String? paymentDetailsSource;
  final String? paymentDetailsQr;
  final String? electricityMeterImage;
  final String? electricityMeterImage2;
  final DateTime sentAt;
  final DateTime validUntil;
  final String? tenantName;
  final String? tenantEmail;
  final String? tenantPhone;
  final String? pgName;
  final String? roomNumber;
  final double dueAmount;
  final bool isOverdue;
  final bool hasVerifiedPartial;
  final bool hasPendingPaymentProof;
  final double totalOutstanding;
  final List<OutstandingBill> outstandingBills;
  final List<RoomPayment> roomPayments;

  BillModel({
    required this.id,
    required this.tenantId,
    this.billingMonth,
    this.periodFrom,
    this.periodTill,
    required this.rentAmount,
    this.rentIncluded = true,
    this.rentNote,
    required this.electricityAmount,
    this.electricityUnits,
    this.dualMeter = false,
    this.previousReading,
    this.currentReading,
    this.mainUnits,
    this.inverterPreviousReading,
    this.inverterCurrentReading,
    this.inverterUnits,
    required this.maintenanceAmount,
    required this.otherCharges,
    this.otherChargesNote,
    required this.totalAmount,
    required this.paidAmount,
    required this.fineAmount,
    required this.status,
    this.paymentQr,
    this.partialPaymentQr,
    this.adminQr,
    this.paymentBankName,
    this.paymentAccountHolderName,
    this.paymentAccountNumber,
    this.paymentIfscCode,
    this.paymentUpiId,
    this.paymentDetailsSource,
    this.paymentDetailsQr,
    this.electricityMeterImage,
    this.electricityMeterImage2,
    required this.sentAt,
    required this.validUntil,
    this.tenantName,
    this.tenantEmail,
    this.tenantPhone,
    this.pgName,
    this.roomNumber,
    this.dueAmount = 0,
    this.isOverdue = false,
    this.hasVerifiedPartial = false,
    this.hasPendingPaymentProof = false,
    this.totalOutstanding = 0,
    this.outstandingBills = const [],
    this.roomPayments = const [],
  });

  /// True when at least one meter image is attached.
  bool get hasMeterImages =>
      (electricityMeterImage != null && electricityMeterImage!.isNotEmpty) ||
      (electricityMeterImage2 != null && electricityMeterImage2!.isNotEmpty);

  /// Ordered list of available meter image URLs (1 or 2).
  List<String> get meterImageUrls {
    final list = <String>[];
    if (electricityMeterImage != null && electricityMeterImage!.isNotEmpty) {
      list.add(electricityMeterImage!);
    }
    if (electricityMeterImage2 != null && electricityMeterImage2!.isNotEmpty) {
      list.add(electricityMeterImage2!);
    }
    return list;
  }

  double get previousOutstanding =>
      (totalOutstanding - dueAmount).clamp(0, double.infinity);

  static double _toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  static DateTime? _toDate(dynamic v) {
    if (v == null) return null;
    try {
      return DateTime.parse(v.toString());
    } catch (_) {
      return null;
    }
  }

  factory BillModel.fromJson(Map<String, dynamic> json) {
    return BillModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      tenantId: json['tenant_id'] is int
          ? json['tenant_id'] as int
          : int.tryParse('${json['tenant_id']}') ?? 0,
      billingMonth: json['billing_month']?.toString(),
      periodFrom: _toDate(json['period_from']),
      periodTill: _toDate(json['period_till']),
      rentAmount: _toDouble(json['rent_amount']),
      rentIncluded: !(json['rent_included'] == false || json['rent_included'] == 0),
      rentNote: json['rent_note']?.toString(),
      electricityAmount: _toDouble(json['electricity_amount']),
      electricityUnits: json['units_consumed'] == null
          ? null
          : _toDouble(json['units_consumed']),
      dualMeter: json['meter_mode']?.toString() == 'dual' &&
          json['inverter_current_reading'] != null,
      previousReading: json['previous_reading'] == null
          ? null
          : _toDouble(json['previous_reading']),
      currentReading: json['current_reading'] == null
          ? null
          : _toDouble(json['current_reading']),
      mainUnits:
          json['main_units'] == null ? null : _toDouble(json['main_units']),
      inverterPreviousReading: json['inverter_previous_reading'] == null
          ? null
          : _toDouble(json['inverter_previous_reading']),
      inverterCurrentReading: json['inverter_current_reading'] == null
          ? null
          : _toDouble(json['inverter_current_reading']),
      inverterUnits: json['inverter_units'] == null
          ? null
          : _toDouble(json['inverter_units']),
      maintenanceAmount: _toDouble(json['maintenance_amount']),
      otherCharges: _toDouble(json['other_charges']),
      otherChargesNote: json['other_charges_note']?.toString(),
      totalAmount: _toDouble(json['total_amount']),
      paidAmount: _toDouble(json['paid_amount']),
      fineAmount: _toDouble(json['fine_amount']),
      status: json['status']?.toString() ?? 'unpaid',
      paymentQr: json['payment_qr']?.toString(),
      partialPaymentQr: json['partial_payment_qr']?.toString(),
      adminQr: json['admin_qr']?.toString(),
      paymentBankName: json['payment_bank_name']?.toString(),
      paymentAccountHolderName: json['payment_account_holder_name']?.toString(),
      paymentAccountNumber: json['payment_account_number']?.toString(),
      paymentIfscCode: json['payment_ifsc_code']?.toString(),
      paymentUpiId: json['payment_upi_id']?.toString(),
      paymentDetailsSource: json['payment_details_source']?.toString(),
      paymentDetailsQr: json['payment_details_qr']?.toString(),
      electricityMeterImage: json['electricity_meter_image']?.toString(),
      electricityMeterImage2: json['electricity_meter_image_2']?.toString(),
      sentAt: DateTime.tryParse(json['sent_at']?.toString() ?? '') ?? DateTime.now(),
      validUntil: DateTime.tryParse(json['valid_until']?.toString() ?? '') ?? DateTime.now(),
      tenantName: json['tenant_name']?.toString(),
      tenantEmail: json['tenant_email']?.toString(),
      tenantPhone: json['tenant_phone']?.toString(),
      pgName: json['pg_name']?.toString(),
      roomNumber: json['room_number']?.toString(),
      dueAmount: _toDouble(json['due_amount'] ?? json['total_due']),
      isOverdue: json['is_overdue'] == true || json['is_overdue'] == 1 || json['is_overdue'] == '1',
      hasVerifiedPartial: json['has_verified_partial'] == true || json['has_verified_partial'] == 1 || json['has_verified_partial'] == '1',
      hasPendingPaymentProof: json['has_pending_payment_proof'] == true || json['has_pending_payment_proof'] == 1 || json['has_pending_payment_proof'] == '1',
      totalOutstanding: _toDouble(json['total_outstanding'] ?? json['total_outstanding_amount']),
      roomPayments: (json['room_payments'] is List)
          ? (json['room_payments'] as List)
              .whereType<Map>()
              .map((item) => RoomPayment.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
      outstandingBills: (json['outstanding_bills'] is List)
          ? (json['outstanding_bills'] as List)
              .whereType<Map>()
              .map((item) => OutstandingBill.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
    );
  }
}


class RoomShare {
  final String tenantName;
  final bool isMe;
  final double dueAmount;

  const RoomShare({required this.tenantName, required this.isMe, required this.dueAmount});
}

/// Every roommate's share of one split bill, payable together.
class RoomPayment {
  final int billId;
  final String? billingMonth;
  final String? roomNumber;
  final double totalDue;
  final bool canPay;
  final String? reason;
  final String? upiId;
  final String? accountHolder;
  final String? bankName;
  final String? accountNumber;
  final String? ifscCode;
  final List<RoomShare> shares;

  const RoomPayment({
    required this.billId,
    this.billingMonth,
    this.roomNumber,
    required this.totalDue,
    required this.canPay,
    this.reason,
    this.upiId,
    this.accountHolder,
    this.bankName,
    this.accountNumber,
    this.ifscCode,
    this.shares = const [],
  });

  factory RoomPayment.fromJson(Map<String, dynamic> json) {
    return RoomPayment(
      billId: int.tryParse('${json['bill_id']}') ?? 0,
      billingMonth: json['billing_month']?.toString(),
      roomNumber: json['room_number']?.toString(),
      totalDue: BillModel._toDouble(json['total_due']),
      canPay: json['can_pay'] == true,
      reason: json['reason']?.toString(),
      upiId: json['upi_id']?.toString(),
      accountHolder: json['account_holder']?.toString(),
      bankName: json['bank_name']?.toString(),
      accountNumber: json['account_number']?.toString(),
      ifscCode: json['ifsc_code']?.toString(),
      shares: (json['shares'] is List)
          ? (json['shares'] as List)
              .whereType<Map>()
              .map((s) => RoomShare(
                    tenantName: s['tenant_name']?.toString() ?? 'Roommate',
                    isMe: s['is_me'] == true,
                    dueAmount: BillModel._toDouble(s['due_amount']),
                  ))
              .toList()
          : const [],
    );
  }
}

class OutstandingBill {
  final int id;
  final String? billingMonth;
  final double totalAmount;
  final double fineAmount;
  final double paidAmount;
  final double dueAmount;
  final String status;
  final String? roomNumber;

  const OutstandingBill({
    required this.id,
    this.billingMonth,
    required this.totalAmount,
    required this.fineAmount,
    required this.paidAmount,
    required this.dueAmount,
    required this.status,
    this.roomNumber,
  });

  factory OutstandingBill.fromJson(Map<String, dynamic> json) {
    return OutstandingBill(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      billingMonth: json['billing_month']?.toString(),
      totalAmount: BillModel._toDouble(json['total_amount']),
      fineAmount: BillModel._toDouble(json['fine_amount']),
      paidAmount: BillModel._toDouble(json['paid_amount']),
      dueAmount: BillModel._toDouble(json['due_amount']),
      status: json['status']?.toString() ?? 'unpaid',
      roomNumber: json['room_number']?.toString(),
    );
  }
}

class PaymentHistory {
  final UserModel? tenant;
  final List<PaymentRecord> onlinePayments;
  final List<PaymentRecord> cashPayments;
  final List<PaymentRecord> paymentProofs;

  PaymentHistory({
    this.tenant,
    this.onlinePayments = const [],
    this.cashPayments = const [],
    this.paymentProofs = const [],
  });

  factory PaymentHistory.fromJson(Map<String, dynamic> json) {
    return PaymentHistory(
      tenant: json['tenant'] != null ? UserModel.fromJson(json['tenant']) : null,
      onlinePayments: json['online_payments'] is List
          ? (json['online_payments'] as List)
              .map((p) => PaymentRecord.fromJson(Map<String, dynamic>.from(p as Map)))
              .toList()
          : [],
      cashPayments: json['cash_payments'] is List
          ? (json['cash_payments'] as List)
              .map((p) => PaymentRecord.fromJson(Map<String, dynamic>.from(p as Map)))
              .toList()
          : [],
      paymentProofs: json['payment_proofs'] is List
          ? (json['payment_proofs'] as List)
              .map((p) => PaymentRecord.fromJson(Map<String, dynamic>.from(p as Map)))
              .toList()
          : [],
    );
  }
}

class PaymentRecord {
  final int id;
  final int billId;
  final double amount;
  final String paymentMethod;
  final String? transactionId;
  final String status;
  final DateTime createdAt;
  final String? type;
  final double? billTotal;
  final String? adminNotes;
  final bool isPartial;
  final double? dueBeforePayment;
  final double? dueAfterPayment;
  final String? paymentScope;
  final String? paidByName;

  PaymentRecord({
    required this.id,
    required this.billId,
    required this.amount,
    required this.paymentMethod,
    this.transactionId,
    required this.status,
    required this.createdAt,
    this.type,
    this.billTotal,
    this.adminNotes,
    this.isPartial = false,
    this.dueBeforePayment,
    this.dueAfterPayment,
    this.paymentScope,
    this.paidByName,
  });

  factory PaymentRecord.fromJson(Map<String, dynamic> json) {
    return PaymentRecord(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      billId: json['bill_id'] is int
          ? json['bill_id'] as int
          : int.tryParse('${json['bill_id']}') ?? 0,
      amount: (json['amount'] is num)
          ? (json['amount'] as num).toDouble()
          : (json['amount_paid'] is num)
              ? (json['amount_paid'] as num).toDouble()
              : double.tryParse('${json['amount'] ?? json['amount_paid'] ?? 0}') ?? 0,
      paymentMethod: json['payment_method']?.toString() ??
          json['_gateway']?.toString() ??
          'online',
      transactionId: json['transaction_id']?.toString(),
      status: json['status']?.toString() ?? 'pending',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
      type: json['_type']?.toString() ?? json['type']?.toString(),
      billTotal: json['bill_total'] != null
          ? ((json['bill_total'] is num)
              ? (json['bill_total'] as num).toDouble()
              : double.tryParse('${json['bill_total']}'))
          : null,
      adminNotes: json['admin_notes']?.toString() ?? json['notes']?.toString(),
      paymentScope: json['payment_scope']?.toString(),
      paidByName: json['paid_by_name']?.toString(),
      isPartial: json['is_partial'] == true || json['is_partial'] == 1 || json['is_partial'] == '1',
      dueBeforePayment: json['due_before_payment'] != null ? ((json['due_before_payment'] is num) ? (json['due_before_payment'] as num).toDouble() : double.tryParse('${json['due_before_payment']}')) : null,
      dueAfterPayment: json['due_after_payment'] != null ? ((json['due_after_payment'] is num) ? (json['due_after_payment'] as num).toDouble() : double.tryParse('${json['due_after_payment']}')) : null,
    );
  }
}

/// One meter reading (previous + current) with its photos.
class MeterReading {
  final int billId;
  final String? billingMonth;
  final double? previous;
  final double? current;
  final double? units;
  final double? inverterPrevious;
  final double? inverterCurrent;
  final List<String> images;

  const MeterReading({
    required this.billId,
    this.billingMonth,
    this.previous,
    this.current,
    this.units,
    this.inverterPrevious,
    this.inverterCurrent,
    this.images = const [],
  });

  bool get dualMeter => inverterCurrent != null;

  static double? _num(dynamic v) => v == null ? null : double.tryParse('$v');

  factory MeterReading.fromJson(Map<String, dynamic> json) => MeterReading(
        billId: int.tryParse('${json['bill_id']}') ?? 0,
        billingMonth: json['billing_month']?.toString(),
        previous: _num(json['previous_reading']),
        current: _num(json['current_reading']),
        units: _num(json['units']),
        inverterPrevious: _num(json['inverter_previous_reading']),
        inverterCurrent: _num(json['inverter_current_reading']),
        images: (json['images'] is List)
            ? (json['images'] as List).map((e) => '$e').where((e) => e.startsWith('http')).toList()
            : const [],
      );
}

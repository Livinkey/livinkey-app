// lib/widgets/tenant/meter_history_section.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/bill_model.dart';
import '../../utils/constants.dart';

/// The latest meter readings (up to four), each with previous and current values
/// and photos. One column on phones, two on wider screens.
class MeterHistorySection extends StatelessWidget {
  final List<MeterReading> readings;
  final int? currentBillId;
  final void Function(String url, String label) onOpenPhoto;

  const MeterHistorySection({
    super.key,
    required this.readings,
    required this.onOpenPhoto,
    this.currentBillId,
  });

  static String _n(double? v) =>
      v == null ? '–' : NumberFormat('#,##,##0.##', 'en_IN').format(v);

  static String _month(String? m) {
    final d = m == null ? null : DateTime.tryParse('$m-01');
    return d == null ? (m ?? 'Bill') : DateFormat('MMMM yyyy').format(d);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(color: kLivinkeyGreen, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Meter Readings',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          readings.length == 1
              ? 'Your latest electricity reading.'
              : 'Your last ${readings.length} electricity readings, newest first.',
          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            const gap = 12.0;
            final columns = box.maxWidth >= 560 ? 2 : 1;
            final width = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (var i = 0; i < readings.length; i++)
                  SizedBox(width: width, child: _card(readings[i], latest: i == 0)),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _card(MeterReading r, {required bool latest}) {
    final onBill = currentBillId != null && r.billId == currentBillId;
    final tag = onBill ? 'This bill' : (latest ? 'Latest' : null);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tag != null ? kLivinkeyGreen.withOpacity(0.35) : Colors.white.withOpacity(0.07),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: kLivinkeyGreen, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(_month(r.billingMonth),
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              if (tag != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: kLivinkeyGreen.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(tag,
                      style: const TextStyle(color: kLivinkeyGreen, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (r.current == null)
            Text('Photo only, no numbers were entered.',
                style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12))
          else ...[
            _row('', 'Previous', 'Current', header: true),
            _row(r.dualMeter ? 'Main' : 'Meter', _n(r.previous), _n(r.current)),
            if (r.dualMeter) _row('Inverter', _n(r.inverterPrevious), _n(r.inverterCurrent)),
            if (r.units != null) ...[
              Divider(color: Colors.white.withOpacity(0.08), height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text('Units used',
                        style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12.5)),
                  ),
                  Text(_n(r.units),
                      style: const TextStyle(color: kLivinkeyGreen, fontSize: 14, fontWeight: FontWeight.w800)),
                ],
              ),
            ],
          ],
          if (r.images.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < r.images.length; i++) _photo(r, i),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String prev, String cur, {bool header = false}) {
    final style = header
        ? TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 11)
        : const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700);
    Widget cell(String v) => Expanded(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(v, style: style),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12.5)),
          ),
          cell(prev),
          const SizedBox(width: 8),
          cell(cur),
        ],
      ),
    );
  }

  Widget _photo(MeterReading r, int i) {
    final label = '${_month(r.billingMonth)} · photo ${i + 1}';
    return Semantics(
      button: true,
      label: 'Open meter photo, $label',
      child: GestureDetector(
        onTap: () => onOpenPhoto(r.images[i], label),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            r.images[i],
            width: 84,
            height: 84,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 84,
              height: 84,
              color: Colors.white10,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined, color: Colors.white54),
            ),
          ),
        ),
      ),
    );
  }
}

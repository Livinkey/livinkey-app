import 'package:flutter/material.dart';

import '../../screens/tenant/agreements_screen.dart';
import '../../utils/constants.dart';

/// Tells the tenant where the agreement PDF comes from and how to upload it.
/// Open until an agreement is uploaded, then folded to one tappable line.
class AgreementGuideCard extends StatefulWidget {
  const AgreementGuideCard({super.key, required this.uploaded, required this.onUpload});

  final bool uploaded;
  final VoidCallback onUpload;

  @override
  State<AgreementGuideCard> createState() => _AgreementGuideCardState();
}

class _AgreementGuideCardState extends State<AgreementGuideCard> {
  late bool _open = !widget.uploaded;

  static const _steps = [
    ['Open Agreements', 'Tap the button below, or go to Menu, then Agreements.'],
    ['Accept your agreement', 'Read it and tap "Accept Agreement". Skip this if already accepted.'],
    ['Save the PDF', 'Tap the green PDF icon next to the accepted status, then save the file to your phone (usually in Downloads).'],
    ['Upload that file here', 'Come back to Documents, tap "Upload PDF" and pick the file you saved. PDF only, up to 5 MB.'],
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF15211C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLivinkeyGreen.withOpacity(.6), width: 1.4),
      ),
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.description_rounded, color: kLivinkeyGreen, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.uploaded ? 'Agreement uploaded. Where to find it' : 'Which agreement should I upload?',
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: Colors.white70),
                  ],
                ),
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Upload the PDF of your Livinkey Tenant Agreement. Here is how to get it:',
                    style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  for (var i = 0; i < _steps.length; i++) _step(i),
                  const SizedBox(height: 4),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AgreementsScreen()),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Open Agreements'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kLivinkeyGreen,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                  if (!widget.uploaded) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: widget.onUpload,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Upload PDF'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kLivinkeyGreen,
                        side: const BorderSide(color: kLivinkeyGreen),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _step(int i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: kLivinkeyGreen,
            child: Text('${i + 1}', style: const TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_steps[i][0], style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(_steps[i][1], style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

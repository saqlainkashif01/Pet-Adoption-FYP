import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

String formatPkrAmount(int amount) {
  final str = amount.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < str.length; i++) {
    if (i > 0 && (str.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(str[i]);
  }
  return 'PKR ${amount < 0 ? '-' : ''}${buffer.toString()}';
}

String? validateAdoptionFeeSelection(
  bool? isFree,
  String feeText, {
  bool isVerifiedNgo = true,
}) {
  if (!isVerifiedNgo) {
    return null;
  }
  if (isFree == null) {
    return 'Please select Free Adoption or specify a Care Fee in PKR';
  }
  if (!isFree) {
    final parsed = int.tryParse(feeText.trim());
    if (parsed == null || parsed <= 0) {
      return 'Please select Free Adoption or specify a Care Fee in PKR';
    }
  }
  return null;
}

class AdoptionFeeSection extends StatelessWidget {
  final bool? isFree;
  final ValueChanged<bool> onModeChanged;
  final TextEditingController feeController;
  final bool enabled;
  final bool isVerifiedNgo;

  const AdoptionFeeSection({
    super.key,
    required this.isFree,
    required this.onModeChanged,
    required this.feeController,
    this.enabled = true,
    this.isVerifiedNgo = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVerifiedNgo) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFAF6F0),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFE67E00).withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.volunteer_activism_outlined,
                    size: 18,
                    color: Color(0xFF3D1B00),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Rehoming Terms: ',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF3D1B00),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Text(
                      'Free Adoption (PKR 0)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Individual rehoming is free on PetMatch AI. Care fees are reserved for verified NGOs.',
                style: TextStyle(
                  fontSize: 12,
                  color: const Color(0xFF3D1B00).withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return FormField<bool?>(
      key: ValueKey('adoption_fee_${isFree ?? "unset"}'),
      initialValue: isFree,
      validator: (_) => validateAdoptionFeeSelection(
        isFree,
        feeController.text,
        isVerifiedNgo: isVerifiedNgo,
      ),
      builder: (field) {
        final hasError = field.hasError;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 4),
                child: Text(
                  'Rehoming Terms',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF3D1B00),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'Verified NGOs may list a Care Fee to recover vaccination, medical, and shelter costs',
                  style: TextStyle(
                    fontSize: 12,
                    color: const Color(0xFF3D1B00).withValues(alpha: 0.75),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _FeePillButton(
                      label: 'Free Adoption (PKR 0)',
                      icon: Icons.volunteer_activism_outlined,
                      selected: isFree == true,
                      hasError: hasError && isFree == null,
                      enabled: enabled,
                      onTap: () {
                        onModeChanged(true);
                        field.didChange(true);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _FeePillButton(
                      label: 'Care Fee (PKR)',
                      icon: Icons.payments_outlined,
                      selected: isFree == false,
                      hasError: hasError && isFree == null,
                      enabled: enabled,
                      onTap: () {
                        onModeChanged(false);
                        field.didChange(false);
                      },
                    ),
                  ),
                ],
              ),
              if (isFree == false) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 50,
                  child: TextFormField(
                    controller: feeController,
                    enabled: enabled,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => field.didChange(isFree),
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF3D1B00),
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Adoption Fee (PKR) *',
                      hintStyle: const TextStyle(
                        color: Colors.black45,
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(
                        Icons.payments_outlined,
                        color: Color(0xFF5C3419),
                        size: 20,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: Colors.grey),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide(
                          color: hasError
                              ? const Color(0xFFC62828)
                              : Colors.grey.shade400,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(
                          color: Color(0xFF5C3419),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (hasError) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Text(
                    field.errorText!,
                    style: const TextStyle(
                      color: Color(0xFFC62828),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FeePillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool hasError;
  final bool enabled;
  final VoidCallback onTap;

  const _FeePillButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.hasError,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(28),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF6C85F) : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: selected
                ? const Color(0xFF5C3419)
                : (hasError ? const Color(0xFFC62828) : Colors.grey.shade400),
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected
                  ? const Color(0xFF3D1B00)
                  : const Color(0xFF5C3419),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected
                      ? const Color(0xFF3D1B00)
                      : const Color(0xFF5C3419),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdoptionFeeBadge extends StatelessWidget {
  final bool isFree;
  final int adoptionFeePkr;
  final bool fullLabel;

  const AdoptionFeeBadge({
    super.key,
    required this.isFree,
    required this.adoptionFeePkr,
    this.fullLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    final zeroFee = isFree || adoptionFeePkr <= 0;
    final bgColor =
        zeroFee ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0);
    final textColor =
        zeroFee ? const Color(0xFF2E7D32) : const Color(0xFF3D1B00);
    final label = zeroFee
        ? 'Free Adoption'
        : (fullLabel
            ? 'Adoption Care Fee: ${formatPkrAmount(adoptionFeePkr)}'
            : formatPkrAmount(adoptionFeePkr));

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: fullLabel ? 10 : 7,
        vertical: fullLabel ? 5 : 2.5,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: zeroFee
              ? const Color(0xFF2E7D32).withValues(alpha: 0.28)
              : const Color(0xFF3D1B00).withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            zeroFee ? Icons.volunteer_activism : Icons.payments_outlined,
            size: fullLabel ? 14 : 11,
            color: textColor,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: fullLabel ? 12.5 : 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

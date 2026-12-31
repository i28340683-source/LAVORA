import 'package:flutter/material.dart';

/// Flutter translation of the reusable LAVORA name badge styling.
class NameBadge extends StatelessWidget {
  const NameBadge({
    super.key,
    required this.name,
    required this.role,
    this.isVip = false,
  });

  final String name;
  final String role;
  final bool isVip;

  @override
  Widget build(BuildContext context) {
    final isAdmin = const {'owner', 'superAdmin', 'admin', 'deputyAdmin'}
        .contains(role);
    final colors = isAdmin
        ? const [Color(0xFF8A6A1F), Color(0xFFE8C37A), Color(0xFF8A6A1F)]
        : isVip
            ? const [Color(0xFF5B21B6), Color(0xFFEC4899)]
            : const [Color(0xFF173D30), Color(0xFF245B48)];

    return Container(
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isAdmin || isVip
              ? const Color(0xFFE8C37A)
              : const Color(0xFF648B72),
          width: 1,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 7, offset: Offset(0, 2)),
        ],
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: isAdmin ? const Color(0xFF211506) : Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

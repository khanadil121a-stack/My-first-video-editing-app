import 'package:flutter/material.dart';

class BarActionFace extends StatelessWidget {
  final IconData icon;
  final String label;
  const BarActionFace({super.key, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 10)),
        ],
      ),
    );
  }
}

class BarAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const BarAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: BarActionFace(icon: icon, label: label),
    );
  }
}

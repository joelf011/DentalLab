import 'package:flutter/material.dart';

class PaginaAtualizavel extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;

  const PaginaAtualizavel({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: child,
    );
  }
}
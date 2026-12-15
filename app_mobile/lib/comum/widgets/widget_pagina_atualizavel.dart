import 'package:flutter/material.dart';

class PaginaAtualizavel extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;

  const PaginaAtualizavel({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  Future<void> _atualizar(BuildContext context) async {
    try {
      await onRefresh();
    } on Exception {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível atualizar. Tente novamente.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(onRefresh: () => _atualizar(context), child: child);
  }
}

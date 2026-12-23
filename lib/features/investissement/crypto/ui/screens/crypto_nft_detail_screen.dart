import 'package:flutter/material.dart';

import '../../application/crypto_controller.dart';
import 'crypto_skin_detail_screen.dart';

class CryptoNftDetailScreen extends StatelessWidget {
  const CryptoNftDetailScreen({
    super.key,
    required this.controller,
    required this.id,
  });

  final CryptoController controller;
  final String id;

  @override
  Widget build(BuildContext context) =>
      CryptoCollectibleView(controller: controller, id: id);
}

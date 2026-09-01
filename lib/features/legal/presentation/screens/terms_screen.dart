import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../legal_documents.dart';
import '../widgets/legal_document_view.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms & Conditions'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
        ),
      ),
      body: const LegalDocumentView(document: kTermsAndConditions),
    );
  }
}

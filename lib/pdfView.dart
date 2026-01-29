import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

class PDFViewerPage extends StatelessWidget {
  final File file;
  const PDFViewerPage({super.key, required this.file});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(file.path.split('/').last),
        backgroundColor: Colors.redAccent,
      ),
      body: PdfViewPinch(
        controller: PdfControllerPinch(
          document: PdfDocument.openFile(file.path),
        ),
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:test3/pdfView.dart';
import 'package:simplest_document_scanner/simplest_document_scanner.dart';

class Homepage extends StatefulWidget {
  const Homepage({super.key});

  @override
  State<Homepage> createState() => _HomepageState();
}

class _HomepageState extends State<Homepage> with SingleTickerProviderStateMixin {
  List<File> pdfFiles = [];
  List<File> favoriteFiles = [];
  List<File> historyFiles = []; // History list
  List<File> filteredPdfFiles = []; // Filtered list for search
  bool isLoading = false;

  late TabController _tabController;
  String searchQuery = "";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this); // 3 tabs: All, Favorites, History
    loadPDFFiles();
  }

  // Request storage permission
  Future<bool> requestStoragePermission() async {
    if (Platform.isAndroid) {
      if (await Permission.manageExternalStorage.isPermanentlyDenied) {
        openAppSettings();
        return false;
      }
      PermissionStatus status = await Permission.manageExternalStorage.request();
      return status.isGranted;
    }
    return true;
  }

  // Load PDFs from accessible directories
  Future<void> loadPDFFiles() async {
    setState(() {
      isLoading = true;
    });

    bool permissionGranted = await requestStoragePermission();
    if (!permissionGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Storage permission is required.")),
        );
      }
      setState(() {
        isLoading = false;
      });
      return;
    }

    List<File> files = [];
    try {
      List<Directory> allowedDirs = [
        Directory('/storage/emulated/0/Download'),
        Directory('/storage/emulated/0/Documents'),
        Directory('/storage/emulated/0/Pictures'),
      ];

      for (Directory dir in allowedDirs) {
        if (await dir.exists()) {
          files.addAll(await getPDFFilesFromDirectory(dir));
        }
      }
    } catch (e) {
      print("Error loading PDFs: $e");
    }

    if (mounted) {
      setState(() {
        pdfFiles = files;
        filteredPdfFiles = files;
        isLoading = false;
      });
    }
  }

  // Recursive function to scan directories for PDF files
  Future<List<File>> getPDFFilesFromDirectory(Directory dir) async {
    List<File> pdfList = [];
    try {
      await for (FileSystemEntity entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.pdf')) {
          pdfList.add(entity);
        }
      }
    } catch (e) {
      print("Error scanning directory ${dir.path}: $e");
    }
    return pdfList;
  }

  // Toggle favorite
  void toggleFavorite(File file) {
    setState(() {
      if (favoriteFiles.contains(file)) {
        favoriteFiles.remove(file);
      } else {
        favoriteFiles.add(file);
      }
    });
  }

  // Add file to history
  void addToHistory(File file) {
    setState(() {
      if (!historyFiles.contains(file)) {
        historyFiles.insert(0, file); // latest first
      }
    });
  }

  // Handle search input
  void filterSearch(String query) {
    List<File> filtered = pdfFiles
        .where((file) => file.path.split('/').last.toLowerCase().contains(query.toLowerCase()))
        .toList();

    setState(() {
      searchQuery = query;
      filteredPdfFiles = filtered;
    });
  }

  Widget buildPDFList(List<File> files, {bool searchable = false}) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    } else if (files.isEmpty) {
      return const Center(child: Text("No PDFs found"));
    } else {
      return Column(
        children: [
          if (searchable)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextField(
                decoration: InputDecoration(
                  labelText: "Search PDFs",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: filterSearch,
              ),
            ),
          Expanded(
            child: ListView.builder(
              itemCount: files.length,
              itemBuilder: (context, index) {
                File file = files[index];
                bool isFavorite = favoriteFiles.contains(file);

                return ListTile(
                  leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
                  title: Text(file.path.split('/').last),
                  subtitle: Text(
                    file.parent.path,
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    icon: Icon(
                      isFavorite ? Icons.heart_broken : Icons.heart_broken,
                      color: isFavorite ? Colors.red : null,
                    ),
                    onPressed: () => toggleFavorite(file),
                  ),
                  onTap: () {
                    addToHistory(file); // Add to history when opened

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PDFViewerPage(file: file),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.redAccent,
        title: const Text("PDF History & Favorites"),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          tabs: const [
            Tab(text: "All PDFs"),
            Tab(text: "Favorites"),
            Tab(text: "History"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          buildPDFList(filteredPdfFiles, searchable: true), // All PDFs
          buildPDFList(favoriteFiles), // Favorites
          buildPDFList(historyFiles), // History
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          try {
            final scannedDoc = await SimplestDocumentScanner.scanDocuments(
              options: const DocumentScannerOptions(
                returnPdf: true,
                returnJpegs: false,
                maxPages: 1,
              ),
            );

            if (scannedDoc != null && scannedDoc.hasPdf) {
              final bytes = scannedDoc.pdfBytes!;
              final outputPath =
                  '/storage/emulated/0/Download/scanned_${DateTime.now().millisecondsSinceEpoch}.pdf';
              final file = File(outputPath);
              await file.writeAsBytes(bytes);

              setState(() {
                pdfFiles.add(file);
                filteredPdfFiles.add(file);
              });

              addToHistory(file); // Auto add scanned file to history
            }
          } catch (e) {
            print("Scan failed: $e");
          }
        },
        child: const Icon(Icons.camera_alt),
      ),
    );
  }
}

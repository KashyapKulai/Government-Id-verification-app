import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:printing/printing.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

void main() {
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: VerifyDocScreen(),
  ));
}

class VerifyDocScreen extends StatefulWidget {
  @override
  _VerifyDocScreenState createState() => _VerifyDocScreenState();
}

class _VerifyDocScreenState extends State<VerifyDocScreen> {
  String? _extractedText;
  String _enteredNumber = '';
  String? _result;
  bool _isLoading = false;

  Future<void> _pickFile() async {
    setState(() {
      _isLoading = true;
      _result = null;
      _extractedText = null;
    });

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
    );

    if (result != null && result.files.isNotEmpty) {
      final file = File(result.files.single.path!);
      final ext = p.extension(file.path).toLowerCase();

      if (ext == '.pdf') {
        final pdfBytes = await file.readAsBytes();
        final pageImage = await Printing.raster(pdfBytes, pages: [0]).first;
        final image = await pageImage.toImage();
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        final imageBytes = byteData!.buffer.asUint8List();

        final tempDir = await getTemporaryDirectory();
        final imgPath = p.join(tempDir.path, 'page.png');
        final imgFile = File(imgPath)..writeAsBytesSync(imageBytes);
        await _performOCR(imgFile);
      } else {
        await _performOCR(file);
      }
    }

    setState(() => _isLoading = false);
  }

  Future<void> _performOCR(File file) async {
    final inputImage = InputImage.fromFile(file);
    final recognizer = TextRecognizer();
    final RecognizedText result = await recognizer.processImage(inputImage);
    await recognizer.close();

    setState(() {
      _extractedText = result.text;
    });
  }

  void _verifyNumber() {
    if (_enteredNumber.isEmpty || _extractedText == null) {
      setState(() => _result = 'Please upload a document and enter the number');
      return;
    }

    final cleanedExtractedText = _extractedText!.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final cleanedEntered = _enteredNumber.replaceAll(RegExp(r'\s+'), '').toUpperCase();

    // PAN regex (e.g., ABCDE1234F)
    final panReg = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');
    // Aadhaar regex (12-digit number)
    final aadhaarReg = RegExp(r'^\d{12}$');
    // DL regex (e.g., MH1220241234567)
    final dlReg = RegExp(r'^[A-Z]{2}\d{2}\d{4}\d{7}$');

    bool isValidFormat = panReg.hasMatch(cleanedEntered) || 
                        aadhaarReg.hasMatch(cleanedEntered) || 
                        dlReg.hasMatch(cleanedEntered);

    if (!isValidFormat) {
      setState(() => _result = 'Entered number format is invalid');
      return;
    }

    final match = cleanedExtractedText.contains(cleanedEntered);
    setState(() => _result = match ? 'Number matches document' : 'Number does not match');
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('PAN/Aadhaar Verifier')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: Icon(Icons.upload_file),
              label: Text('Upload Image or PDF'),
              onPressed: _isLoading ? null : _pickFile,
            ),
            SizedBox(height: 20),
            TextField(
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Enter PAN or Aadhaar Number',
              ),
              onChanged: (val) => _enteredNumber = val,
            ),
            SizedBox(height: 20),
            ElevatedButton(
              child: Text('Verify'),
              onPressed: _verifyNumber,
            ),
            if (_isLoading)
              Center(child: CircularProgressIndicator()),
            if (_result != null) ...[
              SizedBox(height: 20),
              Text(_result!, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ],
        ),
      ),
    );
  }
}

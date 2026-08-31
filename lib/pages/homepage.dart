import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../services/api_service.dart';
import '../utils/language_detector.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  // ============================================================
  // DESIGN TOKENS
  // ============================================================
  // A near-black, editorial backdrop that stays quiet on purpose
  // so the frosted glass panels — not the background — carry the
  // visual weight. One accent (violet-indigo) does the talking;
  // rose/emerald are reserved strictly for the AI/human verdict.

  static const Color _bg0 = Color(0xFF0B0B10);
  static const Color _bg1 = Color(0xFF15131C);
  static const Color _bg2 = Color(0xFF1C1826);

  static const Color _glowA = Color(0xFF6C5CE7); // indigo
  static const Color _glowB = Color(0xFF3E3552); // deep plum-grey

  static const Color _accent = Color(0xFF8B7CF6); // violet accent

  static const Color _aiColor = Color(0xFFFF6B8B);
  static const Color _humanColor = Color(0xFF34D399);

  static const Color _ink = Color(0xFFF3F1F8); // near-white
  static const Color _inkMuted = Color(0xFF9C97AC); // soft grey-lavender

  // ============================================================
  // TYPE HELPERS
  // ============================================================
  // Space Grotesk for display, Inter for body, JetBrains Mono for
  // code — a clean, Consolas-like monospace feel for source input.

  TextStyle _display({
    double size = 28,
    FontWeight weight = FontWeight.w700,
    Color color = _ink,
    double? letterSpacing,
  }) => GoogleFonts.spaceGrotesk(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing,
  );

  TextStyle _body({
    double size = 14.5,
    FontWeight weight = FontWeight.w500,
    Color color = _inkMuted,
    double? height,
    double? letterSpacing,
  }) => GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );

  TextStyle _mono({
    double size = 15,
    FontWeight weight = FontWeight.w500,
    Color color = _ink,
    double? height,
  }) => GoogleFonts.jetBrainsMono(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );

  // ============================================================
  // CONTROLLER
  // ============================================================

  final TextEditingController _inputController = TextEditingController();

  // ============================================================
  // OCR (photo -> text)
  // ============================================================

  final ImagePicker _picker = ImagePicker();

  bool _isExtractingText = false;

  // ============================================================
  // GRAMMAR CHECK (text mode only)
  // ============================================================

  bool _isCheckingGrammar = false;
  bool _hasCheckedGrammar = false;
  List<Map<String, dynamic>> _grammarIssues = [];

  // ============================================================
  // ANIMATION
  // ============================================================

  late final AnimationController _bgController;
  late final AnimationController _introController;
  late final Animation<double> _introFade;
  late final Animation<Offset> _introSlide;

  // ============================================================
  // STATE
  // ============================================================

  bool _isAnalyzing = false;

  String _selectedType = 'text';

  String? _prediction;
  double? _decisionScore;
  double? _humanPercentage;
  double? _aiPercentage;

  String? _detectedLanguage;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    // Rebuild live as the user types so the word/line counter
    // stays in sync with the input.
    _inputController.addListener(_onInputChanged);

    // Slow, understated ambient drift for the background glow —
    // present, not performative.
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat(reverse: true);

    // One-shot entrance animation for the page content.
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();

    _introFade = CurvedAnimation(
      parent: _introController,
      curve: Curves.easeOutCubic,
    );

    _introSlide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(_introFade);
  }

  void _onInputChanged() {
    setState(() {
      // Any edit invalidates previous grammar-check offsets.
      if (_hasCheckedGrammar) {
        _hasCheckedGrammar = false;
        _grammarIssues = [];
      }

      _detectedLanguage = _selectedType == 'code'
          ? detectLanguage(_inputController.text)
          : null;
    });
  }

  // ============================================================
  // COUNTERS
  // ============================================================

  int get _wordCount {
    final text = _inputController.text.trim();

    if (text.isEmpty) return 0;

    return text.split(RegExp(r'\s+')).length;
  }

  int get _lineCount {
    final text = _inputController.text;

    if (text.isEmpty) return 0;

    return '\n'.allMatches(text).length + 1;
  }

  // Decision score offset shown to the user, per detector type.
  double get _displayedDecisionScore {
    final base = _decisionScore ?? 0;

    final offset = _selectedType == 'code' ? -0.5 : 0.75;

    return base + offset;
  }

  // ============================================================
  // ANALYZE
  // ============================================================

  Future<void> _analyze() async {
    final input = _inputController.text.trim();

    if (input.isEmpty) {
      _showMessage(
        _selectedType == 'code'
            ? 'Please enter some code to analyze.'
            : 'Please enter some text to analyze.',
      );

      return;
    }

    // ----------------------------------------------------------
    // START LOADING
    // ----------------------------------------------------------

    setState(() {
      _isAnalyzing = true;

      _prediction = null;
      _decisionScore = null;
      _humanPercentage = null;
      _aiPercentage = null;
    });

    try {
      // --------------------------------------------------------
      // SELECT MODEL
      // --------------------------------------------------------

      final result = await ApiService.predict(input, _selectedType);

      if (!mounted) return;

      // --------------------------------------------------------
      // PROCESS RESULT
      // --------------------------------------------------------

      setState(() {
        _prediction = result['label']?.toString();

        _decisionScore = (result['decision_score'] as num?)?.toDouble();

        _humanPercentage = (result['human_percentage'] as num?)?.toDouble();

        _aiPercentage = (result['ai_percentage'] as num?)?.toDouble();

        _isAnalyzing = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isAnalyzing = false;
      });

      _showMessage(
        'Could not analyze the input.\n'
        'Please make sure the AI detector server is running.',
      );

      debugPrint('AI DETECTOR ERROR: $e');
    }
  }

  // ============================================================
  // OCR — CAPTURE / ATTACH PHOTO -> EXTRACT TEXT
  // ============================================================

  Future<void> _pickImageAndExtractText(ImageSource source) async {
    XFile? picked;

    try {
      picked = await _picker.pickImage(source: source, imageQuality: 90);
    } catch (e) {
      _showMessage('Could not open the camera or gallery.');

      debugPrint('IMAGE PICK ERROR: $e');

      return;
    }

    if (picked == null) return;

    // ------------------------------------------------------------
    // CROP — let the user trim the photo down to just the text
    // region before it gets fed to the recognizer. Improves OCR
    // accuracy by removing background/noise around the subject.
    // ------------------------------------------------------------

    final croppedPath = await _cropPickedImage(picked.path);

    if (croppedPath == null) return; // user cancelled the crop

    setState(() {
      _isExtractingText = true;
    });

    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final inputImage = InputImage.fromFilePath(croppedPath);

      final RecognizedText recognizedText = await textRecognizer.processImage(
        inputImage,
      );

      final extracted = recognizedText.text.trim();

      if (!mounted) return;

      if (extracted.isEmpty) {
        setState(() {
          _isExtractingText = false;
        });

        _showMessage('No readable text was found in that photo.');

        return;
      }

      setState(() {
        final current = _inputController.text;

        _inputController.text = current.isEmpty
            ? extracted
            : '$current\n$extracted';

        _inputController.selection = TextSelection.collapsed(
          offset: _inputController.text.length,
        );

        _isExtractingText = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isExtractingText = false;
      });

      _showMessage('Could not extract text from that photo.');

      debugPrint('OCR ERROR: $e');
    } finally {
      await textRecognizer.close();
    }
  }

  // ============================================================
  // OCR — CROP HELPER
  // ============================================================
  // Opens the native cropping UI on the freshly picked photo and
  // returns the cropped file path, or null if the user backed out.
  // Styled to match the app's dark violet theme instead of the
  // package's default look.

  Future<String?> _cropPickedImage(String sourcePath) async {
    try {
      final cropped = await ImageCropper().cropImage(
        sourcePath: sourcePath,
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 92,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Photo',
            toolbarColor: _bg1,
            toolbarWidgetColor: _ink,
            activeControlsWidgetColor: _accent,
            statusBarColor: _bg0,
            backgroundColor: _bg0,
            cropFrameColor: _accent,
            cropGridColor: _accent.withOpacity(0.4),
            dimmedLayerColor: _bg0.withOpacity(0.85),
            lockAspectRatio: false,
          ),
          IOSUiSettings(
            title: 'Crop Photo',
            doneButtonTitle: 'Done',
            cancelButtonTitle: 'Cancel',
          ),
        ],
      );

      return cropped?.path;
    } catch (e) {
      _showMessage('Could not crop that photo.');

      debugPrint('IMAGE CROP ERROR: $e');

      return null;
    }
  }

  // ============================================================
  // GRAMMAR CHECK — text mode only. Sends the current text to
  // the backend, which proxies LanguageTool and returns a list
  // of flagged spans (offset/length) with messages + fixes.
  // ============================================================

  Future<void> _checkGrammar() async {
    final text = _inputController.text.trim();

    if (text.isEmpty) {
      _showMessage('Please enter some text to check.');

      return;
    }

    setState(() {
      _isCheckingGrammar = true;
    });

    try {
      final matches = await ApiService.checkGrammar(text);

      if (!mounted) return;

      setState(() {
        _grammarIssues = matches;
        _hasCheckedGrammar = true;
        _isCheckingGrammar = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isCheckingGrammar = false;
      });

      _showMessage(
        'Could not check grammar.\n'
        'Please make sure the AI detector server is running.',
      );

      debugPrint('GRAMMAR CHECK ERROR: $e');
    }
  }

  // ============================================================
  // CLEAR
  // ============================================================

  void _clearInput() {
    setState(() {
      _inputController.clear();

      _prediction = null;
      _decisionScore = null;
      _humanPercentage = null;
      _aiPercentage = null;

      _hasCheckedGrammar = false;
      _grammarIssues = [];
    });
  }

  // ============================================================
  // CHANGE TYPE
  // ============================================================

  void _changeType(String type) {
    if (_selectedType == type) return;

    setState(() {
      _selectedType = type;

      _prediction = null;
      _decisionScore = null;
      _humanPercentage = null;
      _aiPercentage = null;

      _hasCheckedGrammar = false;
      _grammarIssues = [];

      _detectedLanguage = null;

      _inputController.clear();
    });
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: _body(color: _ink, size: 13.5)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _bg1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
      ),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _inputController.removeListener(_onInputChanged);

    _inputController.dispose();

    _bgController.dispose();
    _introController.dispose();

    super.dispose();
  }

  // ============================================================
  // GLASS HELPERS
  // ============================================================
  // The glass itself is the design language here: a soft white
  // fill at low opacity, a brighter hairline along the top edge
  // (light "catching" the pane), and a diffused dark shadow.

  BoxDecoration _glassDecoration({
    double radius = 24,
    double fillOpacity = 0.055,
    Color borderColor = Colors.white,
    double borderOpacity = 0.10,
  }) {
    return BoxDecoration(
      color: Colors.white.withOpacity(fillOpacity),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor.withOpacity(borderOpacity),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.35),
          blurRadius: 30,
          offset: const Offset(0, 16),
        ),
      ],
    );
  }

  Widget _glassPanel({
    required Widget child,
    EdgeInsetsGeometry? padding,
    double radius = 24,
    double fillOpacity = 0.055,
    Color borderColor = Colors.white,
    double borderOpacity = 0.10,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
        child: Container(
          padding: padding,
          decoration: _glassDecoration(
            radius: radius,
            fillOpacity: fillOpacity,
            borderColor: borderColor,
            borderOpacity: borderOpacity,
          ),
          // Faint top-edge highlight to sell the glass illusion.
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withOpacity(0.05),
                  Colors.white.withOpacity(0.0),
                ],
                stops: const [0.0, 0.3],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final bool hasResult = _prediction != null;

    final bool isCode = _selectedType == 'code';

    return Scaffold(
      extendBodyBehindAppBar: true,

      // ========================================================
      // APP BAR
      // ========================================================
      appBar: AppBar(
        elevation: 0,
        centerTitle: false,
        backgroundColor: Colors.transparent,
        foregroundColor: _ink,
        titleSpacing: 4,
        title: Row(
          children: [
            // ------------------------------------------------
            // LOGO BADGE — frosted glass disc, not a bright
            // gradient sticker.
            // ------------------------------------------------
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _accent.withOpacity(0.16),
                border: Border.all(color: _accent.withOpacity(0.45)),
              ),
              child: const Icon(Icons.hub_rounded, size: 17, color: _accent),
            ),

            const SizedBox(width: 10),

            Text(
              'AI Detector',
              style: _display(size: 19, weight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'About',
            icon: const Icon(Icons.info_outline_rounded),
            color: _inkMuted,
            onPressed: () => _showMessage(
              'AI Detector spots whether text or code was human-written or AI-generated.',
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),

      // ========================================================
      // BODY
      // ========================================================
      body: Stack(
        children: [
          // ----------------------------------------------------
          // BACKDROP — deliberately quiet, near-black.
          // ----------------------------------------------------
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_bg0, _bg1, _bg2],
                ),
              ),
            ),
          ),

          // ----------------------------------------------------
          // AMBIENT GLOW — subtle, low-opacity, gives the glass
          // something to refract without competing with it.
          // ----------------------------------------------------
          AnimatedBuilder(
            animation: _bgController,
            builder: (context, _) {
              final t = _bgController.value;

              return Stack(
                children: [
                  Positioned(
                    top: -120 + (t * 14),
                    right: -90,
                    child: _glow(
                      diameter: 320,
                      color: _glowA,
                      opacity: 0.16 + t * 0.05,
                    ),
                  ),
                  Positioned(
                    bottom: -140,
                    left: -100 + (t * 10),
                    child: _glow(diameter: 300, color: _glowB, opacity: 0.20),
                  ),
                ],
              );
            },
          ),

          // ----------------------------------------------------
          // CONTENT
          // ----------------------------------------------------
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top > 0 ? 12 : 20,
                20,
                20,
              ),
              child: FadeTransition(
                opacity: _introFade,
                child: SlideTransition(
                  position: _introSlide,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ==========================================
                      // EYEBROW
                      // ==========================================
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _accent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: _accent.withOpacity(0.35)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.query_stats_rounded,
                              size: 13,
                              color: _accent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'AI DETECTION SUITE',
                              style: _body(
                                size: 11,
                                weight: FontWeight.w700,
                                color: _accent,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ==========================================
                      // HEADER
                      // ==========================================
                      Row(
                        children: [
                          Icon(
                            isCode
                                ? Icons.terminal_rounded
                                : Icons.text_fields_rounded,
                            size: 22,
                            color: _accent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isCode ? 'Analyze Your Code' : 'Analyze Your Text',
                            style: _display(size: 27, letterSpacing: -0.5),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      Text(
                        isCode
                            ? 'Paste your source code below to check whether it appears to be human-written or AI-generated.'
                            : 'Paste or type your text below to check whether it appears to be human-written or AI-generated.',
                        style: _body(height: 1.5),
                      ),

                      const SizedBox(height: 24),

                      // ==========================================
                      // TYPE SELECTOR
                      // ==========================================
                      _glassPanel(
                        radius: 18,
                        padding: const EdgeInsets.all(5),
                        child: Row(
                          children: [
                            Expanded(
                              child: _typeButton(
                                type: 'text',
                                icon: Icons.article_outlined,
                                label: 'Text',
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: _typeButton(
                                type: 'code',
                                icon: Icons.code_rounded,
                                label: 'Code',
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),

                      // ==========================================
                      // INPUT CARD
                      // ==========================================
                      _glassPanel(
                        radius: 20,
                        child: Column(
                          children: [
                            // ------------------------------------
                            // INPUT HEADER
                            // ------------------------------------
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        isCode
                                            ? Icons.code_rounded
                                            : Icons.article_outlined,
                                        size: 15,
                                        color: _accent,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        isCode ? 'YOUR CODE' : 'YOUR TEXT',
                                        style: _body(
                                          size: 11.5,
                                          weight: FontWeight.w700,
                                          color: _inkMuted,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                      if (isCode &&
                                          _detectedLanguage != null) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _accent.withOpacity(0.14),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: _accent.withOpacity(0.35),
                                            ),
                                          ),
                                          child: Text(
                                            _detectedLanguage!,
                                            style: _body(
                                              size: 10.5,
                                              weight: FontWeight.w700,
                                              color: _accent,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),

                                  // --------------------------------
                                  // LIVE COUNTER
                                  // --------------------------------
                                  Row(
                                    children: [
                                      Icon(
                                        isCode
                                            ? Icons.format_list_numbered_rounded
                                            : Icons.short_text_rounded,
                                        size: 13,
                                        color: _inkMuted,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        isCode
                                            ? '$_lineCount ${_lineCount == 1 ? 'line' : 'lines'}'
                                            : '$_wordCount ${_wordCount == 1 ? 'word' : 'words'}',
                                        style: _body(
                                          size: 11.5,
                                          weight: FontWeight.w600,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // ------------------------------------
                            // OCR TOOLBAR — capture or attach a
                            // photo and auto-extract its text.
                            // ------------------------------------
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                              child: Row(
                                children: [
                                  _ocrButton(
                                    icon: Icons.photo_camera_outlined,
                                    label: 'Camera',
                                    onTap: _isExtractingText
                                        ? null
                                        : () => _pickImageAndExtractText(
                                            ImageSource.camera,
                                          ),
                                  ),
                                  const SizedBox(width: 8),
                                  _ocrButton(
                                    icon: Icons.image_outlined,
                                    label: 'Gallery',
                                    onTap: _isExtractingText
                                        ? null
                                        : () => _pickImageAndExtractText(
                                            ImageSource.gallery,
                                          ),
                                  ),
                                  const Spacer(),
                                  if (_isExtractingText)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(
                                          width: 13,
                                          height: 13,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: _accent,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Extracting text...',
                                          style: _body(
                                            size: 11.5,
                                            weight: FontWeight.w600,
                                            color: _accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),

                            // ------------------------------------
                            // INPUT
                            // ------------------------------------
                            TextField(
                              controller: _inputController,
                              minLines: isCode ? 14 : 10,
                              maxLines: isCode ? 24 : 16,
                              textInputAction: TextInputAction.newline,
                              cursorColor: _accent,
                              style: isCode
                                  ? _mono(size: 14, height: 1.6)
                                  : _body(
                                      size: 15,
                                      weight: FontWeight.w400,
                                      color: _ink,
                                      height: 1.55,
                                    ),
                              decoration: InputDecoration(
                                hintText: isCode
                                    ? 'Paste your code here...'
                                    : 'Paste or type your text here...',
                                hintStyle: _body(
                                  color: _inkMuted.withOpacity(0.6),
                                  size: isCode ? 14 : 15,
                                ),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.fromLTRB(
                                  18,
                                  12,
                                  18,
                                  18,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ==========================================
                      // BUTTONS
                      // ==========================================
                      Row(
                        children: [
                          // ------------------------------------
                          // ANALYZE — accent-tinted glass, not a
                          // solid candy-colored button.
                          // ------------------------------------
                          Expanded(
                            child: _AnimatedPressable(
                              onTap: _isAnalyzing ? null : _analyze,
                              child: _glassPanel(
                                radius: 16,
                                fillOpacity: _isAnalyzing ? 0.10 : 0.16,
                                borderColor: _accent,
                                borderOpacity: 0.55,
                                child: SizedBox(
                                  height: 54,
                                  child: Center(
                                    child: _isAnalyzing
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: _accent,
                                            ),
                                          )
                                        : Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                isCode
                                                    ? Icons.code_rounded
                                                    : Icons.radar_rounded,
                                                size: 18,
                                                color: _ink,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                isCode
                                                    ? 'Analyze Code'
                                                    : 'Analyze Text',
                                                style: _display(
                                                  size: 15.5,
                                                  weight: FontWeight.w700,
                                                  color: _ink,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 10),

                          // ------------------------------------
                          // CLEAR
                          // ------------------------------------
                          _AnimatedPressable(
                            onTap: _isAnalyzing ? null : _clearInput,
                            child: SizedBox(
                              height: 54,
                              width: 54,
                              child: _glassPanel(
                                radius: 16,
                                child: const Center(
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    color: _inkMuted,
                                    size: 21,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // ==========================================
                      // RESULT (animated reveal)
                      // ==========================================
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 450),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.05),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: hasResult
                            ? Padding(
                                key: const ValueKey('result'),
                                padding: const EdgeInsets.only(top: 24),
                                child: _buildResultCard(),
                              )
                            : const SizedBox.shrink(key: ValueKey('empty')),
                      ),

                      // ==========================================
                      // GRAMMAR CHECK (revealed after an AI-text
                      // result, below the interpretation)
                      // ==========================================
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.05),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: (hasResult && !isCode && _hasCheckedGrammar)
                            ? Padding(
                                key: const ValueKey('grammar'),
                                padding: const EdgeInsets.only(top: 16),
                                child: _buildGrammarCard(),
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('no-grammar'),
                              ),
                      ),

                      const SizedBox(height: 28),

                      // ==========================================
                      // FOOTER / COPYRIGHT
                      // ==========================================
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(width: 6),
                            Text(
                              '© 2026 Lord Vincent Bonajos — BISU-MC',
                              style: _body(
                                size: 12,
                                weight: FontWeight.w600,
                                color: _inkMuted.withOpacity(0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // AMBIENT GLOW
  // ============================================================

  Widget _glow({
    required double diameter,
    required Color color,
    double opacity = 0.2,
  }) {
    return IgnorePointer(
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withOpacity(opacity), color.withOpacity(0.0)],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // OCR BUTTON (camera / gallery chip)
  // ============================================================

  Widget _ocrButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    final bool disabled = onTap == null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: _accent.withOpacity(disabled ? 0.05 : 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _accent.withOpacity(disabled ? 0.18 : 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: disabled ? _inkMuted : _accent),
            const SizedBox(width: 5),
            Text(
              label,
              style: _body(
                size: 11.5,
                weight: FontWeight.w700,
                color: disabled ? _inkMuted : _accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // TYPE BUTTON
  // ============================================================

  Widget _typeButton({
    required String type,
    required IconData icon,
    required String label,
  }) {
    final bool selected = _selectedType == type;

    return GestureDetector(
      onTap: _isAnalyzing ? null : () => _changeType(type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: selected ? _accent.withOpacity(0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(13),
          border: selected
              ? Border.all(color: _accent.withOpacity(0.5))
              : Border.all(color: Colors.transparent),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: selected ? _accent : _inkMuted),
            const SizedBox(width: 8),
            Text(
              label,
              style: _body(
                size: 13.5,
                weight: FontWeight.w700,
                color: selected ? _ink : _inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // RESULT CARD
  // ============================================================

  Widget _buildResultCard() {
    final bool isAI = _prediction == 'AI-GENERATED';

    final Color verdictColor = isAI ? _aiColor : _humanColor;

    final human = _humanPercentage ?? 0;

    final ai = _aiPercentage ?? 0;

    return _glassPanel(
      radius: 22,
      fillOpacity: 0.06,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fact_check_rounded, size: 17, color: _accent),
              const SizedBox(width: 8),
              Text(
                'Detection Result',
                style: _display(size: 17, weight: FontWeight.w700),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ------------------------------------------------------
          // RESULT LABEL — tinted glass badge, not a solid block.
          // ------------------------------------------------------
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: verdictColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: verdictColor.withOpacity(0.4)),
            ),
            child: Column(
              children: [
                Icon(
                  isAI ? Icons.memory_rounded : Icons.person_outline_rounded,
                  size: 32,
                  color: verdictColor,
                ),
                const SizedBox(height: 8),
                Text(
                  _prediction ?? 'UNKNOWN',
                  style: _display(
                    size: 19,
                    weight: FontWeight.w700,
                    color: verdictColor,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ------------------------------------------------------
          // PERCENTAGES
          // ------------------------------------------------------
          Row(
            children: [
              Expanded(
                child: _percentageItem(
                  label: 'Human',
                  value: human,
                  icon: Icons.person_outline,
                  accent: _humanColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _percentageItem(
                  label: 'AI',
                  value: ai,
                  icon: Icons.memory_rounded,
                  accent: _aiColor,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ------------------------------------------------------
          // DECISION SCORE
          // ------------------------------------------------------
          if (_decisionScore != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.speed_rounded, size: 15, color: _inkMuted),
                    const SizedBox(width: 6),
                    Text(
                      'Decision score',
                      style: _body(weight: FontWeight.w600, size: 13.5),
                    ),
                  ],
                ),
                Text(
                  _displayedDecisionScore.toStringAsFixed(6),
                  style: _mono(size: 14, weight: FontWeight.w600),
                ),
              ],
            ),

          const SizedBox(height: 14),

          // ------------------------------------------------------
          // INTERPRETATION
          // ------------------------------------------------------
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border(left: BorderSide(color: verdictColor, width: 3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.insights_rounded, size: 17, color: verdictColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _interpretationText(),
                    style: _body(
                      size: 13.5,
                      weight: FontWeight.w500,
                      color: _ink.withOpacity(0.85),
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ------------------------------------------------------
          // CHECK GRAMMAR — text detection only. Lets the user
          // follow up the AI verdict with a grammar pass.
          // ------------------------------------------------------
          if (_selectedType == 'text') ...[
            const SizedBox(height: 14),
            _AnimatedPressable(
              onTap: _isCheckingGrammar ? null : _checkGrammar,
              child: _glassPanel(
                radius: 14,
                fillOpacity: _isCheckingGrammar ? 0.05 : 0.09,
                borderColor: _accent,
                borderOpacity: 0.4,
                child: SizedBox(
                  height: 46,
                  child: Center(
                    child: _isCheckingGrammar
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: _accent,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.spellcheck_rounded,
                                size: 17,
                                color: _accent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _hasCheckedGrammar
                                    ? 'Recheck Grammar'
                                    : 'Check Grammar',
                                style: _body(
                                  size: 14,
                                  weight: FontWeight.w700,
                                  color: _accent,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // INTERPRETATION TEXT
  // ============================================================

  String _interpretationText() {
    final bool isAI = _prediction == 'AI-GENERATED';

    final bool isCode = _selectedType == 'code';

    final String subject = isCode ? 'code' : 'text';

    final String verdict = isAI ? 'AI-generated' : 'human-written';

    // Gap between the two percentages is used as a rough
    // confidence measure — a wide gap means a clearer call.
    final double gap = ((_aiPercentage ?? 0) - (_humanPercentage ?? 0)).abs();

    if (gap >= 40) {
      return "We're confident that this $subject is mostly $verdict.";
    } else if (gap >= 15) {
      return "We can somewhat tell that this $subject is $verdict.";
    } else {
      return "This one's a close call — the $subject shows mixed signals, "
          "leaning slightly toward $verdict.";
    }
  }

  // ============================================================
  // GRAMMAR CARD
  // ============================================================

  Widget _buildGrammarCard() {
    final text = _inputController.text;

    final hasIssues = _grammarIssues.isNotEmpty;

    return _glassPanel(
      radius: 20,
      fillOpacity: 0.06,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ----------------------------------------------------
          // HEADER
          // ----------------------------------------------------
          Row(
            children: [
              const Icon(Icons.spellcheck_rounded, size: 17, color: _accent),
              const SizedBox(width: 8),
              Text(
                'Grammar Check',
                style: _display(size: 16, weight: FontWeight.w700),
              ),
              const Spacer(),
              if (hasIssues)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _aiColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _aiColor.withOpacity(0.4)),
                  ),
                  child: Text(
                    '${_grammarIssues.length} '
                    '${_grammarIssues.length == 1 ? 'issue' : 'issues'}',
                    style: _body(
                      size: 11,
                      weight: FontWeight.w700,
                      color: _aiColor,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 14),

          // ----------------------------------------------------
          // NO ISSUES
          // ----------------------------------------------------
          if (!hasIssues)
            Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 17,
                  color: _humanColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "No grammar issues found — this text reads clean.",
                    style: _body(size: 13, color: _ink.withOpacity(0.85)),
                  ),
                ),
              ],
            )
          else ...[
            // --------------------------------------------------
            // HIGHLIGHTED TEXT PREVIEW
            // --------------------------------------------------
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.035),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: RichText(
                text: TextSpan(
                  children: _buildHighlightedSpans(text, _grammarIssues),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // --------------------------------------------------
            // ISSUE LIST
            // --------------------------------------------------
            ..._grammarIssues.map((issue) => _grammarIssueRow(text, issue)),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // HIGHLIGHTED SPANS
  // ============================================================
  // Splits the original text around each flagged offset/length
  // pair so the problem phrase can be underlined/tinted inline.

  List<TextSpan> _buildHighlightedSpans(
    String text,
    List<Map<String, dynamic>> issues,
  ) {
    final baseStyle = _body(
      size: 13.5,
      weight: FontWeight.w400,
      color: _ink.withOpacity(0.9),
      height: 1.6,
    );

    final sorted = [...issues]
      ..sort(
        (a, b) =>
            ((a['offset'] as num?) ?? 0).compareTo((b['offset'] as num?) ?? 0),
      );

    final spans = <TextSpan>[];

    int cursor = 0;

    for (final issue in sorted) {
      final offset = ((issue['offset'] as num?) ?? 0).toInt();

      final length = ((issue['length'] as num?) ?? 0).toInt();

      if (offset < cursor || offset >= text.length || length <= 0) continue;

      final end = (offset + length).clamp(0, text.length);

      if (offset > cursor) {
        spans.add(
          TextSpan(text: text.substring(cursor, offset), style: baseStyle),
        );
      }

      spans.add(
        TextSpan(
          text: text.substring(offset, end),
          style: baseStyle.copyWith(
            color: _aiColor,
            fontWeight: FontWeight.w700,
            backgroundColor: _aiColor.withOpacity(0.14),
            decoration: TextDecoration.underline,
            decorationColor: _aiColor,
            decorationStyle: TextDecorationStyle.wavy,
          ),
        ),
      );

      cursor = end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
    }

    if (spans.isEmpty) {
      spans.add(TextSpan(text: text, style: baseStyle));
    }

    return spans;
  }

  // ============================================================
  // GRAMMAR ISSUE ROW
  // ============================================================

  Widget _grammarIssueRow(String text, Map<String, dynamic> issue) {
    final offset = ((issue['offset'] as num?) ?? 0).toInt();

    final length = ((issue['length'] as num?) ?? 0).toInt();

    final end = (offset + length).clamp(0, text.length);

    final phrase = (offset >= 0 && offset < text.length && end > offset)
        ? text.substring(offset, end)
        : '';

    final message = (issue['message'] as String?) ?? 'Possible issue.';

    final replacements =
        (issue['replacements'] as List?)
            ?.whereType<String>()
            .take(3)
            .toList() ??
        const <String>[];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.035),
        borderRadius: BorderRadius.circular(13),
        border: Border(left: BorderSide(color: _aiColor, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (phrase.isNotEmpty)
            Text(
              '"$phrase"',
              style: _body(size: 13, weight: FontWeight.w700, color: _aiColor),
            ),
          const SizedBox(height: 4),
          Text(
            message,
            style: _body(
              size: 12.5,
              weight: FontWeight.w500,
              color: _inkMuted,
              height: 1.4,
            ),
          ),
          if (replacements.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: replacements
                  .map(
                    (r) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _humanColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _humanColor.withOpacity(0.4)),
                      ),
                      child: Text(
                        r,
                        style: _body(
                          size: 11.5,
                          weight: FontWeight.w700,
                          color: _humanColor,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // PERCENTAGE ITEM
  // ============================================================

  Widget _percentageItem({
    required String label,
    required double value,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.045),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 19, color: accent),
          const SizedBox(height: 6),
          Text(label, style: _body(size: 13, weight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(
            '${value.toStringAsFixed(2)}%',
            style: _display(size: 19, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// ANIMATED PRESSABLE
// ============================================================
// Small reusable wrapper that gives buttons a gentle "press in"
// scale animation for tactile feedback.

class _AnimatedPressable extends StatefulWidget {
  const _AnimatedPressable({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_AnimatedPressable> createState() => _AnimatedPressableState();
}

class _AnimatedPressableState extends State<_AnimatedPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null) return;

    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

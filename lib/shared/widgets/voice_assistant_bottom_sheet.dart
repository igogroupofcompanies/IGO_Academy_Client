import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';
import '../../core/router/route_names.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class VoiceAssistantBottomSheet extends StatefulWidget {
  const VoiceAssistantBottomSheet({super.key, this.onSearchCommand});

  final Function(String query)? onSearchCommand;

  static void show(BuildContext context, {Function(String query)? onSearchCommand}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => VoiceAssistantBottomSheet(onSearchCommand: onSearchCommand),
    );
  }

  @override
  State<VoiceAssistantBottomSheet> createState() => _VoiceAssistantBottomSheetState();
}

class _VoiceAssistantBottomSheetState extends State<VoiceAssistantBottomSheet> with SingleTickerProviderStateMixin {
  late final stt.SpeechToText _speech;
  late final AnimationController _pulseController;
  
  bool _isListening = false;
  bool _speechEnabled = false;
  String _wordsSpoken = "";
  String _statusMessage = "Initializing Voice Assistant...";

  /// Closes the sheet and returns to Home if nothing is said within this window.
  static const Duration _idleTimeout = Duration(seconds: 15);
  Timer? _idleTimer;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    
    _initSpeech();
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _speech.stop();
    _pulseController.dispose();
    super.dispose();
  }

  /// (Re)starts the "no speech" countdown. If it elapses with nothing spoken,
  /// close the assistant and go Home.
  void _startIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleTimeout, () {
      if (!mounted) return;
      if (_wordsSpoken.trim().isNotEmpty) return; // user spoke — let it resolve
      _speech.stop();
      context.go(RouteNames.home);
      Navigator.of(context).maybePop();
    });
  }

  Future<void> _initSpeech() async {
    try {
      final status = await Permission.microphone.status;
      
      if (status.isPermanentlyDenied) {
        setState(() {
          _statusMessage = "Microphone permission permanently denied.\nTap the mic icon to open Settings.";
        });
        return;
      }

      if (status.isDenied) {
        final requestStatus = await Permission.microphone.request();
        if (!requestStatus.isGranted) {
          setState(() {
            _statusMessage = "Microphone permission denied.\nTap the mic icon to open Settings.";
          });
          return;
        }
      }

      final speechAvailable = await _speech.initialize(
        onStatus: (status) {
          debugPrint('Speech status: $status');
          if (status == 'done' || status == 'notListening') {
            setState(() => _isListening = false);
            _processVoiceCommand(_wordsSpoken);
          }
        },
        onError: (errorNotification) {
          debugPrint('Speech error: $errorNotification');
          setState(() {
            _statusMessage = "Speech recognition error: ${errorNotification.errorMsg}";
            _isListening = false;
          });
        },
      );

      setState(() {
        _speechEnabled = speechAvailable;
        if (speechAvailable) {
          _statusMessage = "Tap the mic and speak";
          _startListening();
        } else {
          _statusMessage = "Speech engine not available on this device";
        }
      });
    } catch (e) {
      setState(() {
        _statusMessage = "Error initializing speech engine";
      });
    }
  }

  void _startListening() async {
    final status = await Permission.microphone.status;
    if (!status.isGranted) {
      openAppSettings();
      return;
    }
    if (!_speechEnabled) return;
    
    setState(() {
      _wordsSpoken = "";
      _statusMessage = "Listening...";
      _isListening = true;
    });
    _startIdleTimer();

    await _speech.listen(
      onResult: (result) {
        if (result.recognizedWords.trim().isNotEmpty) {
          _idleTimer?.cancel(); // the user is speaking
        }
        setState(() {
          _wordsSpoken = result.recognizedWords;
          if (result.finalResult) {
            _isListening = false;
            _processVoiceCommand(result.recognizedWords);
          }
        });
      },
    );
  }

  void _stopListening() async {
    _idleTimer?.cancel();
    await _speech.stop();
    setState(() => _isListening = false);
  }

  void _processVoiceCommand(String rawCommand) {
    final command = rawCommand.toLowerCase().trim();
    if (command.isEmpty) return;
    _idleTimer?.cancel();

    // Command patterns
    if (command.contains("open profile") || command == "profile") {
      context.go(RouteNames.profile);
      Navigator.pop(context);
    } else if (command.contains("go home") || command == "home" || command.contains("open home") || command == "dashboard") {
      context.go(RouteNames.home);
      Navigator.pop(context);
    } else if (command.contains("open settings") || command == "settings" || command == "preferences") {
      context.push(RouteNames.settings);
      Navigator.pop(context);
    } else if (command.contains("open certificate") || command == "certificates") {
      context.push(RouteNames.certificates);
      Navigator.pop(context);
    } else if (command.startsWith("search ")) {
      final query = rawCommand.substring(7);
      _executeSearch(query);
    } else {
      // Default to search
      _executeSearch(rawCommand);
    }
  }

  void _executeSearch(String query) {
    final trimmed = query.trim();
    if (widget.onSearchCommand != null) {
      widget.onSearchCommand!(trimmed);
    } else {
      // Carry the spoken query to the search screen via a query parameter.
      context.go('${RouteNames.search}?q=${Uri.encodeComponent(trimmed)}');
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Voice Assistant',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _statusMessage,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          // Main Listening Visualizer
          Center(
            child: GestureDetector(
              onTap: () {
                if (_isListening) {
                  _stopListening();
                } else {
                  _startListening();
                }
              },
              child: AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final scale = 1.0 + (_isListening ? _pulseController.value * 0.25 : 0.0);
                  return Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isListening
                          ? AppColors.primary.withValues(alpha: 0.15)
                          : Colors.grey.shade100,
                    ),
                    alignment: Alignment.center,
                    child: Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isListening ? AppColors.primary : Colors.grey.shade300,
                          boxShadow: _isListening
                              ? [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(alpha: 0.4),
                                    blurRadius: 15,
                                    spreadRadius: 2,
                                  )
                                ]
                              : [],
                        ),
                        child: Icon(
                          _isListening ? Icons.mic : Icons.mic_none,
                          color: _isListening ? Colors.white : Colors.grey.shade600,
                          size: 32,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          
          if (_wordsSpoken.isNotEmpty) ...[
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade100),
              ),
              child: Text(
                _wordsSpoken,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),
        ],
        ),
      ),
    );
  }
}

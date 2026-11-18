import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:logger/logger.dart';
import 'package:intl/intl.dart';
import 'package:petadoption/models/log_data.dart';

class LoggingService {
  Logger? _logger;
  late Directory _logDir;
  late File _currentLogFile;
  String _currentLogDate = DateTime.now().toString();
  bool _isInitialized = false;

  Future<void> init() async {
    try {
      _logger = Logger(
        filter: ProductionFilter(),
        printer:
        PrettyPrinter(printEmojis: false, colors: false, methodCount: 0),
        level: Level.info,
      );

      if (kIsWeb) {
        _currentLogDate = _getCurrentDate();
        _isInitialized = true;
        return;
      }
      _logDir = await getDirectory();
      _currentLogDate = _getCurrentDate();
      _currentLogFile = File('${_logDir.path}/log_$_currentLogDate.txt');
      await _createLogFileIfNeeded();

      _logger = Logger(
        filter: ProductionFilter(),
        printer:
        PrettyPrinter(printEmojis: false, colors: false, methodCount: 0),
        level: Level.info,
        output: FileOutput(_currentLogFile),
      );

      _isInitialized = true;
      _logger?.i("[INFO] | Logging service initialized successfully");
    } catch (e) {
      debugPrint("Error initializing LoggingService: ${e.toString()}");
      _isInitialized = false;
      _logger = Logger(printer: PrettyPrinter(methodCount: 0));
    }
  }

  void logInfo(String message) {
    if (!_isInitialized) {
      debugPrint("[INFO] (fallback): $message");
      return;
    }
    try {
      _checkDateChange();
      _logger?.i(
          "[INFO] | ${DateFormat('hh:mm:ss').format(DateTime.now())} | $message");
    } catch (e) {
      debugPrint("[INFO] (error): $message - $e");
    }
  }

  void logVti(String message) {
    if (!_isInitialized) {
      debugPrint("[VTI] (fallback): $message");
      return;
    }
    try {
      _checkDateChange();
      _logger?.i(
          "[VTI] | ${DateFormat('hh:mm:ss').format(DateTime.now())} | $message");
    } catch (e) {
      debugPrint("[VTI] (error): $message - $e");
    }
  }

  void logCC(String message, {bool request = true}) {
    if (!_isInitialized) {
      debugPrint("[CC] (fallback): $message");
      return;
    }
    try {
      _checkDateChange();
      if (request) {
        _logger?.i(
            "[CC->Request] | ${DateFormat('hh:mm:ss').format(DateTime.now())} | $message");
      } else {
        _logger?.i(
            "[CC->Response] | ${DateFormat('hh:mm:ss').format(DateTime.now())} | $message");
      }
    } catch (e) {
      debugPrint("[CC] (error): $message - $e");
    }
  }

  void logWarning(String message) {
    if (!_isInitialized) {
      debugPrint("[WARNING] (fallback): $message");
      return;
    }
    try {
      _checkDateChange();
      _logger?.w(
          "[WARNING] | ${DateFormat('hh:mm:ss').format(DateTime.now())} | $message");
    } catch (e) {
      debugPrint("[WARNING] (error): $message - $e");
    }
  }

  void logError(String message, [dynamic error, StackTrace? stackTrace]) {
    if (!_isInitialized) {
      debugPrint("[ERROR] (fallback): $message");
      if (error != null) debugPrint("Error: $error");
      return;
    }
    try {
      _checkDateChange();
      _logger?.e(
          "[ERROR] | ${DateFormat('hh:mm:ss').format(DateTime.now())} | $message",
          error: error,
          stackTrace: stackTrace);
    } catch (e) {
      debugPrint("[ERROR] (error): $message - $e");
    }
  }

  void _checkDateChange() {
    if (kIsWeb) return;
    final currentDate = _getCurrentDate();
    if (currentDate != _currentLogDate) {
      _currentLogDate = currentDate;
      _currentLogFile = File('${_logDir.path}/log_$_currentLogDate.txt');
      _createLogFileIfNeeded();
      _logger = Logger(
        filter: ProductionFilter(),
        printer:
        PrettyPrinter(printEmojis: false, colors: false, methodCount: 0),
        level: Level.info,
        output: FileOutput(_currentLogFile),
      );
    }
  }

  Future<LogData?> getLogs() async {
    if (kIsWeb) return null;
    if (!_isInitialized) return null;

    try {
      final preData = DateFormat('yyyy-MM-dd')
          .format(DateTime.now().subtract(const Duration(days: 1)));
      var file = File('${_logDir.path}/log_$preData.txt');
      if (await file.exists()) {
        final fileStream = file.openRead();
        final contents = await fileStream.transform(utf8.decoder).join();
        return LogData(
            fileName: "log_$preData.txt", data: contents, date: preData);
      }
    } catch (e) {
      debugPrint("Error getting logs: $e");
    }
    return null;
  }

  Future<void> _createLogFileIfNeeded() async {
    try {
      if (!await _currentLogFile.exists()) {
        await _currentLogFile.create();
      }
    } catch (e) {
      debugPrint("Error creating log file: $e");
    }
  }

  String _getCurrentDate() {
    return DateFormat('yyyy-MM-dd').format(DateTime.now());
  }

  Future<Directory> getDirectory() async {
    try {
      var directory = await getApplicationDocumentsDirectory();
      if (Platform.isAndroid) {
        var externalDirectory = await getExternalStorageDirectory();
        if (externalDirectory != null) {
          directory = externalDirectory;
        }
      }
      return directory;
    } catch (e) {
      debugPrint("Error getting directory: $e");
      return await getTemporaryDirectory();
    }
  }
}

class FileOutput extends LogOutput {
  final File _file;

  FileOutput(this._file);

  @override
  void output(OutputEvent event) {
    try {
      final buffer = StringBuffer();
      for (var line in event.lines) {
        buffer.writeln(line);
      }
      _file.writeAsStringSync(buffer.toString(), mode: FileMode.append);
    } catch (e) {
      debugPrint("FileOutput error: $e");
    }
  }
}

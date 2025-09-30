// lib/nats_service.dart

import 'dart:convert';

import 'dart:io' show File;

import 'package:flutter/services.dart' show rootBundle;

import 'package:nats_client/natslite/constants.dart';

import 'package:nats_client/natslite/nats.dart';

import 'package:nats_client/nats/credauth.dart';

typedef MessageHandler = void Function(String message);

typedef StatusHandler = void Function(Status status);

class NatsService {
  Nats? _conn;

  bool _connected = false;

  MessageHandler? _onMessage;

  /// isConnected getter

  bool get isConnected => _connected && _conn != null;

  Future<void> connect({
    required String server,

    String? credsAssetPath,

    String? credsFilePath,

    MessageHandler? onMessage,

    StatusHandler? onStatusChange,
  }) async {
    _onMessage = onMessage;

    String? credsContent;

    try {
      if (credsFilePath != null && File(credsFilePath).existsSync()) {
        credsContent = await File(credsFilePath).readAsString();
      } else if (credsAssetPath != null) {
        credsContent = await rootBundle.loadString(credsAssetPath);
      }
    } catch (e) {
      print('Warnung: creds konnten nicht geladen werden: $e');
    }

    try {
      final authenticator = credsContent != null
          ? CredsAuthenticator(credsContent)
          : null;

      _conn = await Nats.connect(
        opts: {
          'servers': [server],
        },

        authenticator: authenticator,

        debug: true,

        statusCallback: (status, error) {
          print(
            'NATS status: $status ${error != null ? "- error: $error" : ""}',
          );

          if (status == Status.CONNECT) {
            _connected = true;

            onStatusChange?.call(status);
          } else if (status == Status.SOCKET_CLOSED ||
              status == Status.RECONNECTING ||
              status == Status.STALE_CONNECTION ||
              status == Status.ERROR) {
            _connected = false;

            onStatusChange?.call(status);
          } else {
            // Ping/Pong/OK etc. ignorieren

            print('Ignoriere Status-Event: $status');
          }
        },
      );

      _conn!.subscribe('flutter.message', (msg) {
        try {
          final text = utf8.decode(msg.data);

          _onMessage?.call(text);
        } catch (e) {
          print('Fehler beim Decodieren der Nachricht: $e');
        }
      });

      print('NATS: verbunden & subscription gesetzt');
    } catch (e) {
      _connected = false;

      print('Fehler beim Verbinden mit NATS: $e');

      rethrow;
    }
  }

  Future<void> publish(String subject, String message) async {
    if (!isConnected) {
      throw StateError('Nicht verbunden mit NATS. Rufe connect() zuerst auf.');
    }

    final bytes = utf8.encode(message);

    _conn!.publish(subject, bytes);
  }

  Future<void> close() async {
    if (_conn != null) {
      _conn!.close();

      _conn = null;

      _connected = false;
    }
  }
}

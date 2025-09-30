// lib/main.dart

import 'dart:io';

import 'package:flutter/material.dart';

import 'nats_service.dart';

import 'package:nats_client/natslite/constants.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: const NatsApp());
  }
}

class NatsApp extends StatefulWidget {
  const NatsApp({super.key});

  @override
  State<NatsApp> createState() => _NatsAppState();
}

class _NatsAppState extends State<NatsApp> {
  final NatsService _nats = NatsService();

  final TextEditingController _controller = TextEditingController();

  final List<String> _messages = [];

  bool _connecting = false;

  bool _connected = false;

  @override
  void initState() {
    super.initState();

    _initNats();
  }

  Future<void> _initNats() async {
    setState(() {
      _connecting = true;
    });

    try {
      final String serverUrl;

      // TLS-Verbindung für Windows, Linux und MacOS

      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        serverUrl = 'tls://connect.ngs.global:4222';
      } else {
        // WSS-Verbindung dementsprechend für Mobile

        serverUrl = 'wss://connect.ngs.global:443';
      }

      await _nats.connect(
        server: serverUrl,

        credsAssetPath: 'assets/NGS-Default-CLI.creds',

        onMessage: (msg) {
          setState(() {
            _messages.add(msg);
          });
        },

        onStatusChange: (status) {
          setState(() {
            _connected = status == Status.CONNECT;

            print('Status geändert main.dart: $_connected');
          });
        },
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verbindung zu NATS fehlgeschlagen: $e')),
      );
    } finally {
      setState(() {
        _connecting = false;
      });
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();

    if (text.isEmpty) return;

    if (!_nats.isConnected) {
      // Wenn nicht verbunden, gib Info und mache nichts

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nicht verbunden — Nachricht nicht gesendet'),
        ),
      );

      return;
    }

    try {
      // Hier: wir *zeigen die Nachricht erst* wenn wir sie per Subscription wieder empfangen haben.

      await _nats.publish('flutter.message', text);

      // NICHT: _messages.add(...); => nur Subscription fügt hinzu

      _controller.clear();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Fehler beim Senden: $e')));
    }
  }

  @override
  void dispose() {
    _nats.close();

    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NATS Synadia Demo')),

      body: Padding(
        padding: const EdgeInsets.all(12),

        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,

                    decoration: const InputDecoration(
                      hintText: 'Nachricht eingeben',
                    ),
                  ),
                ),

                IconButton(
                  icon: const Icon(Icons.send),

                  onPressed: (_connected && !_connecting) ? _send : null,
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                if (_connecting) const Text('Verbinde...'),

                if (!_connecting && _connected)
                  const Text('Verbunden mit NATS'),

                if (!_connecting && !_connected) const Text('Nicht verbunden'),
              ],
            ),

            const SizedBox(height: 10),

            Expanded(
              child: ListView.builder(
                itemCount: _messages.length,

                itemBuilder: (context, index) =>
                    ListTile(title: Text(_messages[index])),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:streamora/app/backup.dart';
import 'package:streamora/app/sync_host.dart';
import 'package:streamora/app/sync_link.dart';

/// Why the phone could not sync.
enum SyncProblem {
  /// The other device does not answer. Nothing has changed there.
  unreachable,

  /// The code is not the one on the screen.
  wrongCode,

  /// The other device uses another account.
  otherAccount,

  /// The app is older on this phone.
  oldPhone,

  /// The app is older on the other device.
  oldDevice,

  /// The other device could not do it. Nothing has changed there.
  failed,

  /// The data was sent and no answer came back.
  unknown,
}

/// Thrown when the phone could not sync.
class SyncException implements Exception {
  /// Creates the exception.
  const new(this.problem);

  /// What went wrong.
  final SyncProblem problem;

  @override
  String toString() => 'SyncException(${problem.name})';
}

/// Talks to the device that shows the code.
abstract interface class SyncClient {
  /// Reads what the other device holds. Throws [SyncException].
  Future<(SyncDevice, BackupData)> read(String accountKey);

  /// Ends the sync, leaving [backup] on the other device when there is one.
  /// Throws [SyncException].
  Future<void> finish(String accountKey, Backup? backup);
}

/// [SyncClient] over the home network.
class NetworkSyncClient implements SyncClient {
  /// Creates the client of [link].
  const new(this.link, {this.timeout = const Duration(seconds: 30)});

  /// The device that shows the code.
  final SyncLink link;

  /// How long to wait for each answer.
  final Duration timeout;

  @override
  Future<(SyncDevice, BackupData)> read(String accountKey) async {
    final Map<String, Object?> answer;
    try {
      answer = await _send({'op': 'read', 'account': accountKey});
    } on SyncException catch (error) {
      // Reading changes nothing, so there is nothing to be unsure about.
      if (error.problem != SyncProblem.unknown) rethrow;
      throw const SyncException(SyncProblem.unreachable);
    }
    try {
      final backup = Backup.decode(utf8.encode(answer['backup']! as String));
      if (backup.accountKey != accountKey) {
        throw const SyncException(SyncProblem.otherAccount);
      }
      return (
        SyncDevice.values.byName(answer['device']! as String),
        backup.data,
      );
    } on SyncException {
      rethrow;
    } on BackupException catch (error) {
      throw SyncException(
        error.problem == BackupProblem.newerVersion
            ? SyncProblem.oldPhone
            : SyncProblem.failed,
      );
    } on Object {
      throw const SyncException(SyncProblem.failed);
    }
  }

  @override
  Future<void> finish(String accountKey, Backup? backup) async {
    await _send({
      'op': 'finish',
      'account': accountKey,
      'backup': backup == null ? null : utf8.decode(backup.encode()),
    });
  }

  Future<Map<String, Object?>> _send(Map<String, Object?> message) async {
    final body = utf8.encode(await sealSync(link.code, message));
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final HttpClientRequest request;
      try {
        request = await client
            .postUrl(Uri.parse('${link.address}/sync'))
            .timeout(timeout);
      } on Object {
        throw const SyncException(SyncProblem.unreachable);
      }
      final int status;
      final Map<String, Object?>? answer;
      try {
        request
          ..followRedirects = false
          ..contentLength = body.length
          ..add(body);
        final response = await request.close().timeout(timeout);
        status = response.statusCode;
        answer = status == HttpStatus.ok
            ? await openSync(link.code, await _read(response).timeout(timeout))
            : null;
      } on Object {
        throw const SyncException(SyncProblem.unknown);
      }
      if (status == HttpStatus.forbidden) {
        throw const SyncException(SyncProblem.wrongCode);
      }
      if (status != HttpStatus.ok) {
        throw const SyncException(SyncProblem.failed);
      }
      switch (answer) {
        case null:
          throw const SyncException(SyncProblem.unknown);
        case {'error': 'account'}:
          throw const SyncException(SyncProblem.otherAccount);
        case {'error': 'version'}:
          throw const SyncException(SyncProblem.oldDevice);
        case {'error': _}:
          throw const SyncException(SyncProblem.failed);
        // The answer to another request, sent again by someone else.
        case {'op': final String op}
            when op != (message['op'] == 'read' ? 'data' : 'done'):
          throw const SyncException(SyncProblem.unknown);
      }
      return answer;
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _read(HttpClientResponse response) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (bytes.length + chunk.length > maxSyncMessageBytes) {
        throw const FormatException('too large');
      }
      bytes.add(chunk);
    }
    return utf8.decode(bytes.takeBytes());
  }
}

import 'package:streamora/app/backup.dart';
import 'package:streamora/app/sync_client.dart';
import 'package:streamora/app/sync_host.dart';
import 'package:streamora/app/sync_link.dart';

/// Link that opens the sync in the phone.
const syncTestLink = 'streamore://sync/192.168.1.40:43211/ABCDEFGHJKMN';

/// Stands in for the system: the test opens the links.
class FakeSyncLinks implements SyncLinks {
  String? waiting;
  void Function()? _handler;

  void open(String link) {
    waiting = link;
    _handler?.call();
  }

  @override
  Future<String?> take() async {
    final link = waiting;
    waiting = null;
    return link;
  }

  @override
  void listen(void Function()? handler) => _handler = handler;
}

/// Stands in for the device that shows the code.
class FakeSyncClient implements SyncClient {
  new(this.data, {this.device = SyncDevice.tv});

  final SyncDevice device;
  BackupData data;
  SyncProblem? readProblem;
  SyncProblem? finishProblem;

  /// What has been left on the other device; null when it was only told that
  /// it is over.
  final finished = <Backup?>[];

  @override
  Future<(SyncDevice, BackupData)> read(String accountKey) async {
    if (readProblem case final problem?) throw SyncException(problem);
    return (device, data);
  }

  @override
  Future<void> finish(String accountKey, Backup? backup) async {
    if (finishProblem case final problem?) throw SyncException(problem);
    finished.add(backup);
  }
}

/// Stands in for the local server: the test plays the phone.
class FakeSyncHost implements SyncHostSession {
  bool network = true;
  int starts = 0;
  int closes = 0;
  late SyncHostEvents events;

  Future<SyncHostSession?> start(SyncHostEvents events) async {
    starts++;
    this.events = events;
    return network ? this : null;
  }

  @override
  String get link => 'http://192.168.1.40:43211/#ABCDEFGHJKMN';

  @override
  Future<void> close() async => closes++;
}

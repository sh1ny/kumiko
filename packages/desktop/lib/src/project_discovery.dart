part of 'workbench_controller.dart';

/// The capacity notice replaces only the presentation, never the selection.
typedef NotOpened = ({
  String repository,
  ProjectListEntry entry,
  String reason,
});

const savedFolderLimitReason =
    'Kumiko keeps up to 64 saved folders, and all 64 are in use. '
    'Remove a project you no longer need, then try again.';

/// A virtual list shared by the saved members of a repository. Only the
/// cursor and first index of each visited page survive eviction. Page lengths
/// vary because the byte budget can be reached before the entry limit.
class ProjectPages {
  ProjectPages._(
    this._link,
    this.repository,
    this.kind,
    this._generation,
    this._changed,
  );

  final HostLink _link;
  final String repository;
  final ProjectListKind kind;
  final VoidCallback _changed;
  int? _generation;
  int _version = 0;
  int? get generation => _generation;

  final _starts = <({int index, String? cursor})>[(index: 0, cursor: null)];
  final _cached = <int, List<ProjectListEntry>>{};
  int _length = 0;
  bool _more = true;
  int? _wanted;
  Future<void>? _pending;
  String? _error;
  String? get error => _error;

  /// Includes one loading row at the end until the host reports end of list.
  int get itemCount => _length + (_more ? 1 : 0);

  int _pageOf(int index) {
    var lo = 0;
    var hi = _starts.length;
    while (lo + 1 < hi) {
      final mid = (lo + hi) ~/ 2;
      if (_starts[mid].index > index) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return lo;
  }

  /// Null for a loading or evicted row. Request [load] only for visible rows.
  ProjectListEntry? entryAt(int index) {
    if (index < 0 || index >= _length) return null;
    final page = _pageOf(index);
    return _cached[page]?[index - _starts[page].index];
  }

  bool _contains(ProjectListEntry entry) =>
      _cached.values.any((entries) => entries.contains(entry));

  void _reset(int? generation) {
    _version++;
    _generation = generation;
    _cached.clear();
    _starts.length = 1;
    _wanted = null;
    _length = 0;
    _more = generation != null;
    _error = null;
  }

  /// Coalesce scrolling to the last missing page while one request runs.
  /// A generation switch clears rows and demand, not the in-flight lock.
  Future<void> load(int index) {
    if (index < 0 || index >= itemCount || _error != null) {
      return Future.value();
    }
    final page = _pageOf(index);
    if (_cached.containsKey(page)) return Future.value();
    _wanted = page;
    return _pending ??= _drain();
  }

  Future<void> _drain() async {
    try {
      while (_wanted != null) {
        final page = _wanted!;
        _wanted = null;
        if (_cached.containsKey(page)) continue;
        final generation = _generation!;
        final version = _version;
        final params = ProjectListParams(
          repository: repository,
          generation: generation,
          kind: kind,
          cursor: _starts[page].cursor,
        );
        // Timing out a Future does not cancel the underlying request. Report
        // expiry now, but keep the one wire slot occupied until it settles.
        final deadline = Timer(const Duration(seconds: 5), () {
          if (_version != version) return;
          _version++;
          _wanted = null;
          _error = 'The project list timed out. Check again.';
          _changed();
        });
        try {
          final reply = await _link.projectList(params);
          if (version != _version) continue;
          if (reply.generation != generation) {
            throw RpcException(
              ErrorCode.staleGeneration,
              'The project changed. Check again.',
            );
          }
          if (page == _starts.length - 1 && _more) {
            _length += reply.entries.length;
            _more = reply.nextCursor != null;
            if (_more) _starts.add((index: _length, cursor: reply.nextCursor));
          }
          _cached.removeWhere((i, _) => (i - page).abs() > 1);
          _cached[page] = reply.entries;
        } on RpcException catch (e) {
          if (version != _version) continue;
          if (e.reason == ErrorCode.staleGeneration) _reset(generation);
          _error = e.message.isEmpty ? e.reason : e.message;
        } on ConnectionClosedException {
          if (version != _version) continue;
          _error = 'The host is gone.';
        } finally {
          deadline.cancel();
        }
        if (_error != null) _wanted = null;
        _changed();
      }
    } finally {
      _pending = null;
    }
  }
}

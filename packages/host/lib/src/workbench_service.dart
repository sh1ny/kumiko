import 'dart:async';

import 'package:host_protocol/host_protocol.dart';

import 'host_faults.dart';
import 'ledger.dart';
import 'store/store.dart';
import 'workbench_store.dart';
import 'workspace_service.dart';

/// Workbench layouts, panel preferences and workspace removal share a
/// single stored revision.
class WorkbenchService {
  WorkbenchService({
    required Store store,
    required this.ledger,
    required this.workspaces,
    required this.faults,
  }) : _surfaces = WorkbenchStore(store, ledger);

  final WorkbenchStore _surfaces;
  final Ledger ledger;
  final WorkspaceService workspaces;
  final HostFaults faults;

  /// Returns at once with every workspace *checking*; the checks run on and
  /// each ends in a `workspace/changed`. A selection naming a workspace that
  /// no longer exists loads as Scratch; the stored row is left as it is. See
  /// [WorkbenchStore.load] for the order surfaces are read in and when one is
  /// held back.
  WorkbenchLoadResult load() => _surfaces.load(
    workspaces.startLoadChecks(),
    cleanupRevision: ledger.revision,
  );

  ProjectPreferencesResult preferences(int revision) =>
      ProjectPreferencesResult(_surfaces.hiddenPanels(revision));

  /// Validates [params] and stores the whole snapshot under its revision, in
  /// one transaction, when that revision is above the stored one.
  ///
  /// A save that omits a surface deletes its row unless the row is marked
  /// unreadable. A marked row is never opened again; only a save that
  /// replaces it, or removal of its workspace, ends that.
  Future<WorkbenchSaveResult> save(WorkbenchSaveParams params) async {
    final document = _surfaces.validate(params, {
      for (final w in workspaces.rows()) w.id,
    });
    while (faults.layoutSaveHangs) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    ledger.inTransaction(() {
      if (faults.layoutSaveFails && params.revision > _surfaces.revision) {
        throw RpcException(
          ErrorCode.storeError,
          'injected layout save failure',
        );
      }
      _surfaces.write(
        document,
        params.revision,
        dismissNotice: params.dismissNotice,
        hiddenPanels: params.hiddenPanels,
      );
    });
    return WorkbenchSaveResult(params.revision);
  }

  /// Removes workspace [id] unless a readable surface of it is stored. Its
  /// unreadable surface, if any, goes with it. A selection naming [id] is
  /// cleared at the next revision, in the same transaction as the row
  /// deletion. Returns the layout revision.
  WorkspaceRemoveResult removeWorkspace(String id) {
    workspaces.requireRow(id);
    final revision = ledger.inTransaction(() {
      final revision = _surfaces.removeWorkspace(id);
      workspaces.deleteRow(id);
      return revision;
    });
    workspaces.forget(id);
    return WorkspaceRemoveResult(revision);
  }
}

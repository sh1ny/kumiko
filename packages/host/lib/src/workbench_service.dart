import 'dart:async';

import 'package:host_protocol/host_protocol.dart';

import 'host_faults.dart';
import 'ledger.dart';
import 'store/store.dart';
import 'workbench_store.dart';
import 'workspace_service.dart';

/// Workbench layouts, panel preferences and project removal share a
/// single stored revision.
class WorkbenchService {
  WorkbenchService({
    required Store store,
    required this.ledger,
    required this.workspaces,
    required this.faults,
    required this.inUse,
  }) : _surfaces = WorkbenchStore(store, ledger);

  final WorkbenchStore _surfaces;
  final Ledger ledger;
  final WorkspaceService workspaces;
  final HostFaults faults;
  final bool Function(String id) inUse;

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
      _surfaces.preferences(revision);

  /// Validates [params] and stores the whole snapshot under its revision, in
  /// one transaction, when that revision is above the stored one.
  ///
  /// A save that omits a surface deletes its row unless the row is marked
  /// unreadable. A marked row is never opened again; only a save that
  /// replaces it, or removal of its workspace, ends that.
  Future<WorkbenchSaveResult> save(WorkbenchSaveParams params) async {
    while (faults.layoutSaveHangs) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final document = _surfaces.validate(params, {
      for (final w in workspaces.rows()) w.id,
    });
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
        panelWidths: params.panelWidths,
      );
    });
    return WorkbenchSaveResult(params.revision);
  }

  /// No await separates the last membership and launch checks from commit.
  /// Only invalidate checks after commit: a failed delete leaves the whole
  /// group, including its published generation, usable.
  ProjectForgetResult forgetProject(ProjectForgetParams params) {
    final result = ledger.inTransaction(() {
      workspaces.requireForgetGroup(params);
      if (params.ids.any(inUse)) {
        throw RpcException(
          ErrorCode.workspaceInUse,
          'A terminal or chat is open or starting in this project.',
        );
      }
      return _surfaces.forgetProject(params);
    });
    workspaces.invalidateForgotten(result.removed);
    return result;
  }
}

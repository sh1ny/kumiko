import 'agent/agent_controller.dart';

/// One row's own requests and active chats. A folded group's summary is
/// derived from the hidden chats themselves, never another group's totals.
typedef ProjectStatus = ({int waiting, int working, FolderAgentStatus? status});

ProjectStatus summarizeChats(Iterable<AgentLink> chats, {bool folded = false}) {
  var waiting = 0;
  var working = 0;
  FolderAgentStatus? most;
  for (final chat in chats) {
    waiting += chat.waitingCount;
    final status = chat.folderStatus;
    if (status == null) continue;
    if (status == FolderAgentStatus.failed ||
        status == FolderAgentStatus.stoppedOrUnknown) {
      if (folded) continue;
    } else if (status != FolderAgentStatus.approval ||
        chat.workStatus != null) {
      working++;
    }
    if (most == null || status.index < most.index) most = status;
  }
  return (waiting: waiting, working: working, status: most);
}

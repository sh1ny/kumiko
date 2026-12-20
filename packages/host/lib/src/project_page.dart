import 'dart:convert';

import 'package:host_protocol/host_protocol.dart';

/// The cursor points into the complete Git listing, not the filtered view.
/// Its handle binds the offset to this repository, list and host connection.
ProjectListResult projectPage(
  ProjectListParams params,
  List<ProjectListEntry> entries, {
  ProjectListEntry? Function(ProjectListEntry)? present,
}) {
  final generation = params.generation;
  String cursorAt(int index) => '$index:$generation:${entries[index].handle}';
  var index = 0;
  final cursor = params.cursor;
  if (cursor != null) {
    final separator = cursor.indexOf(':');
    final offset = separator > 0
        ? int.tryParse(cursor.substring(0, separator))
        : null;
    if (offset == null ||
        offset <= 0 ||
        offset >= entries.length ||
        cursorAt(offset) != cursor) {
      throw RpcException(
        ErrorCode.staleGeneration,
        'Invalid project cursor. Check again.',
      );
    }
    index = offset;
  }

  final page = <ProjectListEntry>[];
  final encoder = JsonUtf8Encoder();
  var bytes = '{"generation":$generation,"entries":[]}'.length;
  String? nextCursor;
  while (index < entries.length && page.length < maxProjectPageEntries) {
    final source = entries[index];
    final entry = present == null ? source : present(source);
    if (entry == null) {
      index++;
      continue;
    }
    final next = index + 1;
    final size =
        encoder.convert(entry.toJson()).length + (page.isEmpty ? 0 : 1);
    final candidate = next == entries.length ? null : cursorAt(next);
    final continuation = candidate == null
        ? 0
        : ',"nextCursor":""'.length + jsonStringContentBytes(candidate);
    if (bytes + size + continuation > maxProjectPageBytes) {
      if (page.isEmpty) {
        throw RpcException(
          ErrorCode.targetUnavailable,
          'A Git entry exceeds the project page limit.',
        );
      }
      break;
    }
    bytes += size;
    nextCursor = candidate;
    page.add(entry);
    index = next;
  }
  return ProjectListResult(
    generation: generation,
    entries: page,
    nextCursor: index < entries.length ? nextCursor : null,
  );
}

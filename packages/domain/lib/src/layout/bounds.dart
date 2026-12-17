/// Resource bounds of the working-set document (design D11).
library;

/// Maximum number of tabs in a document.
const int maxTabs = 128;

/// Maximum number of panes in one tab.
const int maxPanesPerTab = 16;

/// Maximum number of panes in a document.
const int maxPanes = 128;

/// Maximum encoded size of a pane's `state` object, in UTF-8 bytes.
const int maxTabStateBytes = 4096;

/// Maximum encoded size of the whole document, in UTF-8 bytes (256 KiB).
const int maxDocumentBytes = 262144;

/// Maximum UTF-8 size of ids (tab, split, pane, workspace refs) and kinds.
const int maxIdBytes = 64;

/// Maximum UTF-8 size of a pane's `item`.
const int maxItemBytes = 4096;

/// Smallest allowed split ratio.
const double minSplitRatio = 0.1;

/// Largest allowed split ratio.
const double maxSplitRatio = 0.9;

/// The working-set document format read and written by [decodeLayout].
const int layoutFormat = 2;

/// The format of one surface's stored layout (ADR 0021).
const int surfaceLayoutFormat = 3;

/// Maximum encoded size of the whole workbench snapshot, every surface
/// together, in UTF-8 bytes (384 KiB, design D4).
const int maxWorkbenchBytes = 393216;

/// Maximum number of surfaces: 64 workspaces plus Scratch.
const int maxSurfaces = 65;

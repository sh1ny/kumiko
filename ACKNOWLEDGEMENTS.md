# Acknowledgements

## Applications studied

While designing Kumiko we studied the following open-source applications to
understand how existing tools approach similar problems: workspaces,
terminals, agent sessions, usage accounting, documents and task tracking.
Our design documents under `openspec/` cite them by name where they informed
a product or design decision, often to explain why Kumiko chose differently.

We studied them; we did not copy any part of their source code. They are not
dependencies of Kumiko, and Kumiko does not include, translate or port their
code.

| Application | Repository | Licence |
|---|---|---|
| Orca | <https://github.com/stablyai/orca> | MIT |
| T3 Code | <https://github.com/pingdotgg/t3code> | MIT |
| ItsAPlan | <https://github.com/croffasia/itsaplan> | AGPL-3.0-only |

Thanks to their authors for building in the open.

## Vendored third-party components

Kumiko vendors some third-party components under `third_party/`. Each keeps
its own licence, and each has a `KUMIKO.md` that records its source, licence
and any changes Kumiko makes to it.

The vendored `flutter_alacritty` package contains comments, written by its
upstream author, that credit Orca for terminal scrolling behaviour. Those
comments are part of the upstream package, and Kumiko leaves them unchanged.

## Flutter and Material

The desktop uses [Flutter 3.50.1](https://github.com/flutter/flutter/tree/3.50.1)
with bundled Dart 3.14.0. `flutter_localizations` ships with Flutter under
the [Flutter SDK licence](https://github.com/flutter/flutter/blob/3.50.1/LICENSE).

[`material_ui` 1.11.1](https://pub.dev/packages/material_ui/versions/1.11.1),
[`cupertino_ui` 1.1.7](https://pub.dev/packages/cupertino_ui/versions/1.1.7)
and [`listen` 1.0.1](https://pub.dev/packages/listen/versions/1.0.1) carry
the same licence:

```text
Copyright 2013 The Flutter Authors

Redistribution and use in source and binary forms, with or without modification,
are permitted provided that the following conditions are met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of Google Inc. nor the names of its
      contributors may be used to endorse or promote products derived from
      this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

Licences for [`intl` 0.20.3](https://pub.dev/packages/intl/versions/0.20.3)
and [`markdown` 7.3.1](https://pub.dev/packages/markdown/versions/7.3.1) in
the desktop, and [`crypto` 3.0.8](https://pub.dev/packages/crypto/versions/3.0.8)
in the host:

```text
Copyright 2015, the Dart project authors.
Copyright 2013, the Dart project authors.
Copyright 2012, the Dart project authors.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above
      copyright notice, this list of conditions and the following
      disclaimer in the documentation and/or other materials provided
      with the distribution.
    * Neither the name of Google LLC nor the names of its
      contributors may be used to endorse or promote products derived
      from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## Lattice fonts

The desktop bundles unmodified static fonts and their SIL Open Font
License 1.1 notices in [`packages/desktop/assets/fonts/`](packages/desktop/assets/fonts/).
It does not fetch fonts at runtime.

| Family | Source | SHA-256 |
|---|---|---|
| Inter 400/500/600/700 | [`Inter-4.1.zip`](https://github.com/rsms/inter/releases/tag/v4.1), `extras/ttf/` | Archive `9883fdd4a49d4fb66bd8177ba6625ef9a64aa45899767dde3d36aa425756b11e` |
| JetBrains Mono 400/600 | [`JetBrainsMono-2.304.zip`](https://github.com/JetBrains/JetBrainsMono/releases/tag/v2.304), `fonts/ttf/` | Archive `6f6376c6ed2960ea8a963cd7387ec9d76e3f629125bc33d1fdcd7eb7012f7bbf` |
| Shippori Mincho 600 | [Google Fonts `01fe2d3`](https://github.com/google/fonts/tree/01fe2d31ea04a7d2d294f0698c16544b63bbc87d/ofl/shipporimincho), `ShipporiMincho-SemiBold.ttf` | `bc7925544894a91466449adb73c6d943f50c3e53eb1c74d0673fe2dbafcd4d2d` |
| Shippori Mincho 700 | [Google Fonts `01fe2d3`](https://github.com/google/fonts/tree/01fe2d31ea04a7d2d294f0698c16544b63bbc87d/ofl/shipporimincho), `ShipporiMincho-Bold.ttf` | `63bc4eddc74793f671c3ab827c5175e773ffbe569d0bf50ee65375ea9e3bc286` |

## Agent skills

`.claude/skills/` and `.agents/skills/` include the official Dart and Flutter
agent skills, copied unchanged from these projects (installed through the
owner's PromptHub library). They guide coding agents working on this
repository; they are not part of Kumiko and do not ship with it.

| Skills | Repository | Licence |
|---|---|---|
| `dart-*` | <https://github.com/dart-lang/skills> | BSD-3-Clause |
| `flutter-*` | <https://github.com/flutter/agent-plugins> | BSD-3-Clause |

Their licence texts are in `.claude/licenses/` and `.agents/licenses/`.

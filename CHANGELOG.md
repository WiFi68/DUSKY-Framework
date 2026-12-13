# Changelog

## DUSKY Dialogue core and UI — 2026-12-13

- Added the client-side `DuskyDialogue` core for linked conversation nodes, branching choices, session lifecycle, and callbacks.
- Added `DuskyDialogueUI`, a runtime-generated responsive ScreenGui with speaker labels, optional portraits, typewriter text, continue/skip controls, and choice buttons.
- Integrated Dialogue with the DUSKY Text Engine and client bootstrap.
- Added Dialogue configuration and API documentation.
- Expanded the Public Alpha import model to 17 script instances.
- Static source and package checks only; Roblox Studio runtime and multiplayer validation remain pending.

## DUSKY Text Engine foundation — 2026-12-13

- Added the standalone client-side `DuskyTextEngine` module.
- Added immediate text assignment and Unicode-grapheme-aware typewriter playback for TextLabel, TextButton, and TextBox targets.
- Added per-target cancellation, playback status, wait support, configurable delays, and completion callbacks.
- Registered the module in the client bootstrap and added its default delay to both configuration copies.
- Updated the Public Alpha import model and documentation to include the new module.
- Static source review only; Roblox Studio runtime and clean-install testing remain pending.

## Public Alpha import package — 2026-12-12

- Added `dist/DUSKY-Public-Alpha.rbxmx`, a manual-import model containing the current 14 source scripts.
- Kept the server and client bootstrap scripts disabled in the imported model until they are moved into their intended Roblox services.
- Added `docs/INSTALLATION.md` with staging-folder, service-placement, and bootstrap-enabling instructions.
- Updated the README to link the import package and explain that Studio import/runtime verification is still pending.
- No framework source implementation or runtime behavior was changed.

## Public Alpha announcement — 2026-12-12

- Opened the current DUSKY source snapshot for public testing, experimentation, and community feedback.
- Clarified that the project is an alpha: APIs and installation guidance may change, and breaking changes are possible.
- Documented the planned Dialogue (with the DUSKY Text Engine) and Dynamic Time & Weather modules as future work, not current features.
- Added guidance for reporting issues and contributing.
- No framework source code or runtime behavior was changed for this announcement.

## Source formatting cleanup — 2026-12-12

- Cleaned indentation, spacing, and stale comments in both framework configuration copies.
- Wrapped long statements and notification test text in readable multiline expressions.
- Formatted the server compatibility proxy for easier inspection.
- Preserved the exported configuration values and the existing public/private sound-bank difference; no feature changes were intended.


## Initial public source snapshot — 2026-12-12

- Published the current Roblox Studio source export.
- Included client and server bootstraps, shared core/configuration, current client modules, the server Overhead Identity implementation, and compatibility copies present in the exported place.
- Added source-layout and known-limitation notes.
- No feature changes were made as part of this publication.

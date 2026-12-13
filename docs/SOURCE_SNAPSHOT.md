# Source snapshot notes

**Export date:** 2026-12-12  
**Source:** Roblox Studio Command Bar export supplied for the initial public source snapshot.  
**Export result:** 21 selected instances, 14 source-bearing scripts, 0 source-read failures.

## What was published

The files under `src/` preserve the exported instance hierarchy and script contents. The source was reconstructed from the 53 numbered console chunks and mapped to repository paths that mirror the Roblox services.

No module implementation was intentionally rewritten for this publication. The service hierarchy is represented in folders; the `.lua` suffix is only the repository file extension.

## Preserved structure

### Server compatibility proxy

The ModuleScript at `ReplicatedStorage.Dusky.ServerModules.OverheadIdentityServer` contains only a proxy that requires the private server implementation from:

`ServerScriptService.DuskyServerPrivate.ServerModules.OverheadIdentityServer`

Both are included because both exist in the exported place and the current server bootstrap loads the public compatibility ModuleScript.

### Configuration copies

The export contains three copies of `ModernBubbleChatConfig`:

- `ReplicatedStorage.Dusky.Shared.ModernBubbleChatConfig`
- `ReplicatedStorage.ModernBubbleChatConfig`
- `ServerScriptService.DuskyServerPrivate.Shared.ModernBubbleChatConfig`

Their source contents are identical in the supplied export. All three are retained.

The export also contains public and private copies of `DuskyConfig`. They are not byte-identical: the `Footsteps.SoundBank.Default` list contains one different entry:

- Public `ReplicatedStorage.Dusky.Shared.DuskyConfig`: `112000835797556` (commented as “Black Laboratory concrete 7”).
- Private `ServerScriptService.DuskyServerPrivate.Shared.DuskyConfig`: `90239756821422` (commented as “Concrete footstep (yrichgb)”).

Both copies are committed as exported. This publication does not decide which asset should be authoritative.

## Current feature boundaries

- Presence behavior (including Sleepy/Spectral and typing-related behavior) is part of the Overhead Identity modules in this snapshot. There is no separate Presence ModuleScript in the exported hierarchy.
- The notifications ModuleScript contains its own methods and Studio test panel. A finalized framework-wide public API is not documented here.
- Dynamic Footsteps depends on animation markers and configured Roblox audio asset IDs.
- The source export does not include the contents of Roblox packages/plugins, animation assets, uploaded audio files, or a packaged place file.

## Licensing and external assets

The repository MIT license covers the source code as distributed here. It does not grant ownership or reuse permission for Roblox audio assets referenced by asset IDs, fonts, or other third-party resources. Check their respective permissions before redistribution or use.

## Verification scope

The export log reported 14 scripts and zero source-read failures. The owner also observed the framework bootstrapping in their Studio test session. This is not equivalent to a clean-install test in a separate place, and the repository should be treated as a work-in-progress source snapshot.


## Repository follow-up — 2026-12-13

The original Studio export described above contained 14 source-bearing scripts. A later repository change added `ReplicatedStorage/Dusky/ClientModules/DuskyTextEngine` as a new client module and registered it in the client bootstrap. The manual-import model was rebuilt to contain 15 source scripts.

The Text Engine addition is a repository-authored follow-up, not part of the original Studio export. Its source has received static review but has not yet been executed in Roblox Studio. See [TEXT_ENGINE.md](TEXT_ENGINE.md) for the current alpha API.


## Dialogue follow-up — 2026-12-13

The repository development branch adds two client modules under `ReplicatedStorage/Dusky/ClientModules`:

- `DuskyDialogue`: conversation node flow, branching choices, and session lifecycle.
- `DuskyDialogueUI`: runtime-generated dialogue presentation, loaded by the core as a helper module.

The client bootstrap starts the Dialogue core after the Text Engine. The helper UI module is not independently registered in the bootstrap manifest. The import model contains 17 script instances after these additions. This is repository-authored development work and has not yet been run in Roblox Studio.

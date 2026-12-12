# DUSKY

**A modular, reusable framework for Roblox experiences.**

> **Current status: Work in progress.** This repository now contains a source snapshot from the Roblox Studio project. It is not yet a packaged or release-ready installation.

DUSKY is intended to provide reusable systems that developers can adapt to different Roblox experiences without tying the framework to one game genre.

\`\`\`text
 /\_/\\
( o.o )
 > ^ <
/|   |\\
(_|   |_)
 
D U S K Y
\`\`\`

## Included in this snapshot

| System | What is in the source |
|---|---|
| **Overhead Identity** | Client identity/overhead renderer and server-side authority for metadata and filtered chat presentation. |
| **Presence** | Sleepy, Spectral, typing, device, and region-related behavior currently lives inside the Overhead Identity modules; it is not a separate module yet. |
| **Dynamic Footsteps** | Client-side animation-marker-driven 3D footsteps, surface lookup, and configurable sound variants. |
| **Notifications** | Client-side toast notifications with animated presentation, typewriter text, overflow handling, queueing, cancellation, and a Studio test panel. |
| **Framework Core** | Separate client/server bootstraps, module startup contract, diagnostics, and status reporting. |

The framework configuration in this snapshot reports version **1.2.0**. That is the value in \`DuskyConfig\`; it is not a promise that this repository snapshot is a stable release.

## Source layout

The \`src\` directory mirrors the Roblox service hierarchy in the exported Studio place:

\`\`\`text
src/
├── ReplicatedStorage/
│   ├── Dusky/
│   │   ├── ClientModules/
│   │   │   ├── DuskyFootsteps.lua
│   │   │   ├── DuskyNotifications.lua
│   │   │   └── OverheadIdentityClient.lua
│   │   ├── ServerModules/
│   │   │   └── OverheadIdentityServer.lua
│   │   └── Shared/
│   │       ├── DuskyConfig.lua
│   │       ├── DuskyCore.lua
│   │       └── ModernBubbleChatConfig.lua
│   └── ModernBubbleChatConfig.lua
├── ServerScriptService/
│   ├── DuskyServer.lua
│   └── DuskyServerPrivate/
│       ├── ServerModules/
│       │   └── OverheadIdentityServer.lua
│       └── Shared/
│           ├── DuskyConfig.lua
│           ├── DuskyCore.lua
│           └── ModernBubbleChatConfig.lua
└── StarterPlayer/
    └── StarterPlayerScripts/
        └── DuskyClient.lua
\`\`\`

Important details about the current exported structure:

- \`ReplicatedStorage/Dusky/ServerModules/OverheadIdentityServer.lua\` is a compatibility proxy. The server implementation is under \`ServerScriptService/DuskyServerPrivate/ServerModules\`.
- \`ModernBubbleChatConfig.lua\` appears in multiple locations in the Studio place. The copies are retained in this snapshot because the current bootstraps and modules refer to those paths.
- The private and public \`DuskyConfig.lua\` copies differ by one default footstep sound ID. Both are preserved exactly as exported; see [Source snapshot notes](docs/SOURCE_SNAPSHOT.md).

## Installation

This repository currently provides source files, not a one-click Roblox Studio package. The paths under \`src\` correspond to Roblox services and instance names; preserve that hierarchy when assembling the project in Studio.

Do not treat this snapshot as a drop-in \`.rbxm\` or completed installer. Packaging, installation automation, and a verified clean-install guide have not been published yet.

## Configuration and integration

- Module settings are held in \`DuskyConfig.lua\`.
- Footstep animations need markers named \`Footstep\` (or the configured marker name), with an optional \`Left\` or \`Right\` parameter.
- Footstep audio IDs are references to Roblox assets. The MIT license on this repository does **not** grant rights to third-party audio assets; verify asset permissions before reusing them.
- Overhead Identity uses the separate \`ModernBubbleChatConfig\` for its appearance, animation, identity, presence, and server settings.
- The public game-facing API and installation workflow are still being consolidated. Avoid assuming that an internal module method is already exposed as a stable framework-wide API.

## Known limitations

- Presence is integrated into Overhead Identity rather than independently loadable.
- The server migration currently uses a compatibility proxy in ReplicatedStorage to reach the private server implementation.
- Duplicate configuration copies remain in the exported hierarchy; one pair of \`DuskyConfig\` files has a single differing sound-bank entry.
- The source snapshot has been exported and inspected, but it has not been independently tested as a clean installation in a separate Roblox place.
- No \`.rbxm\`, \`.rbxmx\`, Rojo project file, or automated installer is included yet.

See [docs/SOURCE_SNAPSHOT.md](docs/SOURCE_SNAPSHOT.md) for the export details and preserved caveats.

## License

The source code in this repository is provided under the [MIT License](LICENSE). Referenced Roblox assets and third-party resources remain subject to their own terms.

---

<p align="center">
  <strong>DUSKY</strong><br>
  <em>Built to be reused. Designed to be yours.</em>
</p>

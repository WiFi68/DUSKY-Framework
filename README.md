# DUSKY

**A modular, reusable framework for Roblox experiences.**

> **Work in progress:** This repository contains a source snapshot exported from the Roblox Studio project. It is not yet a packaged or release-ready installation.

DUSKY is designed to provide reusable systems that developers can adapt to different Roblox experiences, without tying the framework to a specific game or genre.

```text
    /\_/\\
   ( o.o )
    > ^ <
   /|   |\\
  (_|   |_)

  D U S K Y
```

## What's included

| System | Description |
| --- | --- |
| **Overhead Identity** | Client-side overhead renderer and server-side handling for identity metadata and filtered chat presentation. |
| **Presence** | Sleepy, Spectral, typing, device, and region-related behavior. These features currently live inside Overhead Identity; they are not a separate module yet. |
| **Dynamic Footsteps** | Client-side, animation-marker-driven 3D footsteps with surface detection and configurable sound variants. |
| **Notifications** | Client-side toast notifications with animated presentation, typewriter text, overflow handling, queueing, cancellation, and a Studio test panel. |
| **Framework Core** | Separate client/server bootstraps, a module startup contract, diagnostics, and status reporting. |

The framework configuration currently reports version **1.2.0** in `DuskyConfig`. This is the configuration's version value, not a declaration that this repository snapshot is a stable release.

## Repository structure

The `src/` directory mirrors the Roblox service hierarchy from the exported Studio place.

```text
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
```

### Notes about the exported structure

- `ReplicatedStorage/Dusky/ServerModules/OverheadIdentityServer.lua` is a compatibility proxy. The actual server implementation is located under `ServerScriptService/DuskyServerPrivate/ServerModules`.
- `ModernBubbleChatConfig.lua` exists in multiple locations in the Studio place. The copies are retained because the current bootstraps and modules refer to those paths.
- The public and private `DuskyConfig.lua` copies differ by one default footstep sound ID. Both versions are preserved exactly as exported. See [Source snapshot notes](docs/SOURCE_SNAPSHOT.md).

## Installation

This repository currently provides source files, not a one-click Roblox Studio package.

The paths under `src/` correspond to Roblox services and instance names. Preserve that hierarchy when assembling the project in Studio.

> **Important:** This is not a drop-in `.rbxm` package or a completed installer. Packaging, installation automation, and a verified clean-install guide have not been published yet.

## Configuration and integration

- Module settings are held in `DuskyConfig.lua`.
- Footstep animations need markers named `Footstep` (or the configured marker name). An optional `Left` or `Right` parameter can identify the foot.
- Footstep sound IDs reference Roblox assets. The repository's MIT license does **not** grant rights to third-party audio assets; verify the asset permissions before reusing them.
- Overhead Identity uses `ModernBubbleChatConfig` for its appearance, animation, identity, presence, and server settings.
- The public game-facing API and installation workflow are still being consolidated. Do not assume an internal module method is already a stable, framework-wide API.

## Known limitations

- Presence is integrated into Overhead Identity rather than being independently loadable.
- The server migration currently uses a compatibility proxy in `ReplicatedStorage` to reach the private server implementation.
- Duplicate configuration copies remain in the exported hierarchy. One public/private pair of `DuskyConfig` files has a single differing sound-bank entry.
- The source snapshot has been exported and inspected, but it has not been independently tested as a clean installation in a separate Roblox place.
- No `.rbxm`, `.rbxmx`, Rojo project file, or automated installer is included yet.

For more detail about the export and the caveats preserved in it, see [docs/SOURCE_SNAPSHOT.md](docs/SOURCE_SNAPSHOT.md).

## License

The source code in this repository is provided under the [MIT License](LICENSE). Referenced Roblox assets and other third-party resources remain subject to their own terms.

---

<p align="center">
  <strong>DUSKY</strong><br>
  <em>Built to be reused. Designed to be yours.</em>
</p>

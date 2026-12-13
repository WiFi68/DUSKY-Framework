# DUSKY

**A modular, reusable framework for Roblox experiences.**

> **Public Alpha:** DUSKY is open for testing, experimentation, and community feedback. Expect unfinished areas, changing APIs, and breaking changes as the framework develops.

DUSKY is designed to provide reusable systems that developers can adapt to different Roblox experiences, without tying the framework to a specific game or genre.

```text
    /\_/\
   ( o.o )
    > ^ <
   /|   |\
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
| **Text Engine** | Client-side text utilities with Unicode-aware, cancellable typewriter playback for existing GUI text objects. |
| **Dialogue** | Early client-side conversation core and runtime-generated UI with linked dialogue nodes, branching choices, and optional portraits. |
| **Framework Core** | Separate client/server bootstraps, a module startup contract, diagnostics, and status reporting. |

The framework configuration currently reports version **1.2.0** in `DuskyConfig`. This is the configuration's internal version value; it does not mean the Public Alpha is a stable release.

## Public Alpha status

This snapshot is being shared early so developers can explore the framework, try the current systems in their own test places, and report issues.

- **Ready to explore:** the systems listed above are present in the published source snapshot.
- **New foundation:** the standalone Text Engine and the first Dialogue core/UI implementation are included in this development branch. Studio runtime validation remains pending.
- **Still evolving:** module APIs, configuration, and installation guidance may change. Breaking changes are possible.
- **Not production-certified:** this source has not passed an independent clean-install test in a separate Roblox place.
- **Manual import is available:** [`dist/DUSKY-Public-Alpha.rbxmx`](dist/DUSKY-Public-Alpha.rbxmx) packages the current 17 source scripts. It is not a one-click installer; see the [installation guide](docs/INSTALLATION.md).

### Roadmap

- **Dialogue:** the initial client-side core and generated UI are implemented in this development branch. API hardening and Roblox Studio validation remain in progress.
- **Dynamic Time & Weather:** planned environment, world-time, and weather systems; implementation has not started.

### Feedback and contributions

Found a bug, unexpected behavior, or setup problem? Please [open an issue](https://github.com/WiFi68/DUSKY-Framework/issues) with:

- A clear description of what happened and what you expected.
- The Roblox Studio environment and relevant service/module paths.
- Steps to reproduce the problem, plus any relevant output from the Studio console.
- A small code snippet or place file only when it is safe and appropriate to share.

Ideas, documentation fixes, and focused pull requests are welcome. Please keep changes scoped and describe how you tested them. Avoid posting private information, account credentials, or assets you do not have permission to share. See [CONTRIBUTING.md](CONTRIBUTING.md) for the contribution guidelines.


## Repository structure

The `src/` directory mirrors the Roblox service hierarchy from the exported Studio place.

```text
src/
├── ReplicatedStorage/
│   ├── Dusky/
│   │   ├── ClientModules/
│   │   │   ├── DuskyTextEngine.lua
│   │   │   ├── DuskyDialogue.lua
│   │   │   ├── DuskyDialogueUI.lua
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

You can install the current snapshot either by assembling the source tree manually or by importing the [DUSKY Public Alpha model](dist/DUSKY-Public-Alpha.rbxmx) into Roblox Studio.

The model is a **manual-import package**. Insert it into Workspace, move the contents of its `ReplicatedStorage`, `ServerScriptService`, and `StarterPlayerScripts` staging folders into the matching real services, then enable the two bootstrap scripts. They are disabled in the package so they cannot start from the temporary staging hierarchy.

> **Important:** This is not a one-click installer. The model has been generated from the published source and has not yet been opened and tested in Roblox Studio. Follow the [step-by-step installation guide](docs/INSTALLATION.md), back up your place, and test in a separate development place first.

## Configuration and integration

- Module settings are held in `DuskyConfig.lua`.
- Footstep animations need markers named `Footstep` (or the configured marker name). An optional `Left` or `Right` parameter can identify the foot.
- Footstep sound IDs reference Roblox assets. The repository's MIT license does **not** grant rights to third-party audio assets; verify the asset permissions before reusing them.
- Overhead Identity uses `ModernBubbleChatConfig` for its appearance, animation, identity, presence, and server settings.
- The public game-facing API and installation workflow are still being consolidated. The Text Engine and Dialogue APIs are documented as initial alpha interfaces and may change.

## Known limitations

- Presence is integrated into Overhead Identity rather than being independently loadable.
- The server migration currently uses a compatibility proxy in `ReplicatedStorage` to reach the private server implementation.
- Duplicate configuration copies remain in the exported hierarchy. One public/private pair of `DuskyConfig` files has a single differing sound-bank entry.
- The source snapshot has been exported and inspected, but it has not been independently tested as a clean installation in a separate Roblox place.
- The `.rbxmx` package has not yet been opened and verified in Roblox Studio. No one-click installer or Rojo project file is included.

For setup, see [docs/INSTALLATION.md](docs/INSTALLATION.md). For the [Text Engine API](docs/TEXT_ENGINE.md) and [Dialogue API](docs/DIALOGUE.md), see their guides. For export details and preserved caveats, see [docs/SOURCE_SNAPSHOT.md](docs/SOURCE_SNAPSHOT.md).

## License

The source code in this repository is provided under the [MIT License](LICENSE). Referenced Roblox assets and other third-party resources remain subject to their own terms.

---

<p align="center">
  <strong>DUSKY</strong><br>
  <em>Built to be reused. Designed to be yours.</em>
</p>

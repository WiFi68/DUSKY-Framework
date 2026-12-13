# Installing the DUSKY Public Alpha

This repository includes two ways to explore the current source:

- The `src/` tree, which mirrors the source hierarchy from the exported Roblox Studio place.
- `dist/DUSKY-Public-Alpha.rbxmx`, an XML model package containing the same 17 source scripts.

The model package is a **manual-import package**, not a one-click installer. It contains 17 source scripts, including the DUSKY Text Engine and the Dialogue core/UI modules. You must place its contents into the corresponding Roblox services before enabling the bootstraps.

## Before you begin

1. Make a backup of your place.
2. Open the place in Roblox Studio.
3. Make sure Explorer and Properties are visible.
4. Check that you do not already have another DUSKY copy installed. Merge carefully rather than creating duplicate modules and configuration objects.

## Import the model

1. Download [DUSKY-Public-Alpha.rbxmx](../dist/DUSKY-Public-Alpha.rbxmx) from the repository.
2. In Roblox Studio, right-click Workspace in Explorer and choose **Insert from File**, then select the downloaded `.rbxmx` file. You can also drag the file into the Studio window if your Studio setup supports it.
3. A model named `DUSKY_Public_Alpha_Import` should appear. Expand it in Explorer.

The package contains three staging folders. They are placeholders, not the actual Roblox services.

## Move the contents into the real services

Move the **contents** of each staging folder, not the staging folder itself:

| Staging folder in the imported model | Move its children into |
| --- | --- |
| `ReplicatedStorage` | The actual `ReplicatedStorage` service |
| `ServerScriptService` | The actual `ServerScriptService` service |
| `StarterPlayerScripts` | `StarterPlayer > StarterPlayerScripts` |

Keep the inner DUSKY folders intact. For example, the package's `ReplicatedStorage/Dusky` folder should end up at `game.ReplicatedStorage.Dusky`.

After all three moves, the imported model should be empty. Delete the empty staging folders and `DUSKY_Public_Alpha_Import`.

## Enable the bootstraps

For safety, the two entry-point scripts are disabled in the import package so they cannot start while still inside the staging model.

After moving the contents to their final destinations:

1. Find `ServerScriptService/DuskyServer`.
2. Find `StarterPlayer/StarterPlayerScripts/DuskyClient`.
3. In Properties, set each script's `Disabled` property to `false`.

Do not enable them before moving them to the correct services. Their startup paths depend on the expected service hierarchy.

## Verify the hierarchy

Your final layout should match the hierarchy documented in the main [README](../README.md). In particular:

- `DuskyServer.lua` must be directly under `ServerScriptService`.
- `DuskyClient.lua` must be directly under `StarterPlayer/StarterPlayerScripts`.
- The private server implementation must remain under `ServerScriptService/DuskyServerPrivate`.
- The compatibility proxy under `ReplicatedStorage/Dusky/ServerModules` is intentional and should remain in place.

Open the Studio Output window and test in a separate development place before using the framework in a live experience. Review any errors and check the configuration and external audio asset permissions. The Text Engine API and examples are documented in [TEXT_ENGINE.md](TEXT_ENGINE.md), and the Dialogue core/UI API is documented in [DIALOGUE.md](DIALOGUE.md).

## Important alpha caveats

- This package contains the current 14 source scripts; it does not include a complete place, a plugin installer, or third-party Roblox audio assets.
- The package was generated from the repository's source files using the documented Roblox XML model structure. It has **not yet been opened and tested in Roblox Studio**. Treat Studio import and runtime verification as pending.
- The project has not passed an independent clean-install test in a separate Roblox place.
- The public and private `DuskyConfig.lua` copies preserve a one-entry sound-bank difference from the exported place. See [Source snapshot notes](SOURCE_SNAPSHOT.md).
- APIs and configuration may change during the Public Alpha. Back up your place and expect breaking changes.

The `.rbxmx` file is XML model data, not a one-click installer. See the [Roblox XML model format reference](https://dom.rojo.space/xml) for format details.

# Contributing to DUSKY

Thanks for helping test and improve DUSKY.

DUSKY is currently in **Public Alpha**. The framework is usable for exploration and testing, but APIs, configuration, and installation guidance may change. Breaking changes are possible.

## Reporting bugs

Please [open a GitHub issue](https://github.com/WiFi68/DUSKY-Framework/issues) and include as much of the following as you can:

- A clear summary of the problem.
- What you expected to happen and what actually happened.
- Steps to reproduce it in Roblox Studio.
- The relevant service paths and module names.
- Studio console output or error messages.
- Any relevant configuration changes.

A small reproduction place or code sample can help, but only share files and assets you have permission to distribute. Never include passwords, account credentials, private user data, or other secrets.

## Suggesting changes

Bug fixes, documentation improvements, and focused enhancements are welcome. Before starting a large change, open an issue to discuss the approach so effort is not spent on something that conflicts with the framework's direction.

For pull requests:

1. Keep the change focused and avoid unrelated formatting or feature changes.
2. Explain what changed and why.
3. Describe how you tested it. Be specific about whether it was checked in Studio or only reviewed statically.
4. Update documentation when behavior, configuration, or setup instructions change.
5. Do not add third-party assets unless their licenses and permissions allow redistribution.

## Testing expectations

A successful static review is not the same as a Roblox Studio runtime test. Please state exactly what you verified and avoid describing untested changes as tested.

The current repository does not include a packaged place, one-click installer, or verified clean-install workflow. Contributions that improve reproducibility and installation documentation are especially useful.

## Project direction

DUSKY is intended to remain a reusable, genre-independent Roblox framework. Contributions should favor reusable modules and clear boundaries rather than mechanics tied to a single game.

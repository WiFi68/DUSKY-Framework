# DUSKY

**A modular, reusable framework for Roblox experiences.**

DUSKY is an open-source framework designed to give Roblox developers a collection of flexible systems they can integrate into their own experiences. Its goal is simple: provide reusable building blocks without forcing developers into a particular game genre, structure, or design.

Whether you're building an exploration game, an action experience, a social hangout, or something entirely different, DUSKY is being developed to adapt to your project.

> **Project status:** DUSKY is currently a work in progress. The public repository is being prepared ahead of its initial source release. Features and APIs may change as development continues.

---

## Contents

- [Features](#features)
- [Planned systems](#planned-systems)
- [Framework design](#framework-design)
- [Project structure](#project-structure)
- [Installation](#installation)
- [Usage](#usage)
- [Documentation](#documentation)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

## Features

The following systems are part of DUSKY's current development scope. Their implementation, configuration options, and public APIs will be documented as the source is released and verified.

| System | Description | Status |
|---|---|---|
| **Overhead Identity** | Customizable player identity and overhead information. | In development |
| **Presence** | Player presence and activity-related functionality. | In development |
| **Dynamic Footsteps** | Surface-aware footstep audio synchronized with character animations. | In development |
| **Notifications** | Configurable animated notifications with presentation and queue management. | In development |

## Planned systems

These systems are part of the current roadmap and are not being presented as released features.

| System | Description | Status |
|---|---|---|
| **Dialogue** | A reusable dialogue system for displaying and managing dialogue content. | Planned |
| **DUSKY Text Engine** | An independent text-animation engine intended to support reusable text effects and animation behaviors. | Planned |
| **Dynamic Time & Weather** | Configurable environmental time cycles and dynamic weather behavior. | Planned |

The DUSKY Text Engine is intended to be useful beyond dialogue, allowing other DUSKY systems and developer projects to make use of text animation where appropriate.

## Framework design

DUSKY is being designed around a few core principles:

- **Modularity** — systems should be organized into distinct modules.
- **Reusability** — modules should work across different kinds of Roblox experiences.
- **Configurability** — developers should be able to adapt behavior and presentation to their projects.
- **Client/server separation** — client-side and server-side responsibilities should remain in their appropriate execution environments.
- **Fault isolation** — a failure in one module should be reported clearly and should not unnecessarily prevent unrelated modules from starting.
- **Centralized diagnostics** — startup states, disabled modules, and errors should be reported consistently.
- **Clear APIs** — systems should be understandable and straightforward to integrate.

DUSKY is a framework, not a game template. Individual experiences remain responsible for their own gameplay rules and for deciding how to use the systems.

## Project structure

The framework is being organized around separate client and server bootstraps, with shared startup and module-management conventions where appropriate.

The intended architecture includes:

- **Client bootstrap** — initializes client-side framework functionality.
- **Server bootstrap** — initializes server-side framework functionality.
- **Module registration** — provides a consistent way to register and manage systems.
- **Startup management** — coordinates module initialization.
- **Diagnostics** — centralizes startup reporting and error visibility.

The exact folder layout and public module interfaces will be documented alongside the verified source release. This section will be updated as the architecture becomes available in the repository.

## Installation

**Installation instructions are coming soon.**

DUSKY's distributable package and installation process are still being prepared. This repository should not yet be treated as a complete, release-ready installation package.

Once an installable release is available, this section will explain:

1. How to obtain the framework package.
2. Where its client and server components belong in Roblox Studio.
3. How to configure and enable modules.
4. How to verify that startup completed successfully.

## Usage

Public API examples will be added after the corresponding interfaces are finalized and verified.

For now, examples are intentionally omitted rather than documenting APIs that may change or may not yet be available in the public source.

## Documentation

Documentation will be expanded as systems are released. Planned documentation includes:

- Installation and setup.
- Framework architecture and lifecycle.
- Module overviews.
- Configuration references.
- Public API references.
- Integration examples.
- Troubleshooting and diagnostics.

## Roadmap

The roadmap reflects development direction, not a promise of release dates.

- [ ] Prepare the public repository and project documentation.
- [ ] Publish the initial verified framework source.
- [ ] Document the client and server bootstraps.
- [ ] Document module registration and startup diagnostics.
- [ ] Complete and document the current systems.
- [ ] Develop the Dialogue system and DUSKY Text Engine.
- [ ] Develop Dynamic Time & Weather.
- [ ] Publish installation and integration examples.

## Contributing

Contributions, suggestions, and bug reports will be welcome as the public source and contribution guidelines become available.

If you want to suggest an idea or report an issue, please use the repository's [Issues](../../issues) page.

Before opening a pull request, check the project documentation and contribution guidelines when they are published. Please avoid submitting changes that depend on undocumented internal behavior.

## License

DUSKY is intended to be distributed under the **MIT License**. See the [`LICENSE`](LICENSE) file in this repository for the exact terms.

---

<p align="center">
  <strong>DUSKY</strong><br>
  <em>Built to be reused. Designed to be yours.</em>
</p>

utsei/body is the Godot 4 (GDScript) 3D embodiment client for Utsei.
It connects to utsei/core over WebSocket and drives virtual characters
in real time from commands sent by utsei/nerve (MCP).

Structure:
```text
project.godot
scenes/main.tscn
shared/network/relay_client.gd
modules/core/character/character_controller.gd
```

Events:
```text
expression  { "name": "happy", "intensity": 0.8 }
motion      { "name": "wave", "duration": 2.0 }
look_at     { "x": 0.0, "y": 1.6, "z": 1.0 }
speak       { "text": "Hello!", "emotion": "happy" }
```

Run `make run` in the Core repo first, then `make run` here to start Body
and connect to the local relay. Use `make editor` to open the Godot project
and `make test` to run the headless animation checks.

`make build` exports Linux x86-64 by default. With matching Godot export
templates installed, override the target and output path as needed:

```sh
make build PRESET="Windows x86_64" EXPORT_PATH=builds/UtseiBody.exe
```

License: MIT

## Desktop releases

[Body checks](.github/workflows/checks.yml) run the headless animation tests
for pull requests targeting `main`. Pushes to `main` run those checks before
the [desktop workflow](.github/workflows/desktop.yml) publishes standalone
Windows and Linux executables plus separate macOS disk images for Apple
Silicon and Intel. Download them from
[GitHub Releases](https://github.com/utsei/body/releases).

On Linux, mark the download executable with
`chmod +x utsei-body-linux-x86_64`. On macOS, open the DMG and copy the app
to Applications. The macOS apps are signed ad hoc and lack Apple notarization.

Releases use semantic version tags such as `v1.0.0`. Before merging to
`main`, bump the version in `VERSION` for a new release. Use the patch
number for fixes, the minor number for compatible features, and the major
number for breaking changes. The release workflow skips versions that are
already tagged.

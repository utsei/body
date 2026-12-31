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

Quickstart:
```text
1. Start utsei/core locally (make run).
2. Open this folder in Godot 4.7 or newer (or run `godot --headless --import` once before CLI play).
3. Press Play (F5) to connect to ws://localhost:8080/ws.
```

License: MIT

## Desktop releases

The [desktop workflow](.github/workflows/desktop.yml) builds Windows x86-64,
Linux x86-64, macOS Apple Silicon, and macOS Intel. Pull requests targeting
`main` receive build artifacts. Pushes to `main` publish all four ZIPs on
[GitHub Releases](https://github.com/utsei/body/releases) after every build
passes. The workflow can also be run manually on `main`.

Extract the ZIP and keep the executable alongside its `.pck` on Windows
and Linux. The macOS ZIPs contain an ad hoc signed `.app` without Apple
notarization.

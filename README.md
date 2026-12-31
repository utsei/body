utsei/stage is the Godot 4 (GDScript) 3D embodiment client for Utsei.
It connects to utsei/relay over WebSocket and drives virtual characters
in real time from commands sent by utsei/link (MCP).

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
1. Start utsei/relay locally (make run).
2. Open this folder in Godot 4.3 or newer.
3. Press Play (F5) to connect to ws://localhost:8080/ws.
```

License: MIT

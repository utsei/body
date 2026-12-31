# utsei/stage

Godot 4 (**GDScript**) 3D embodiment client for **Utsei**. Connects to [`utsei/relay`](https://github.com/utsei/relay) via WebSocket and animates virtual characters in real time based on commands coming from [`utsei/link`](https://github.com/utsei/link) (MCP).

## Architecture

```
Claude / GPT / Gemini
        │  MCP (stdio)
        ▼
   utsei/link  (TypeScript)
        │  REST Control API
        ▼
   utsei/relay (Go Gateway)
        │  WebSocket Realtime API
        ▼
   utsei/stage (Godot 4 / GDScript)
```

## Project Structure

- `project.godot` — Godot 4 project configuration
- `scenes/main.tscn` — Starter 3D scene with camera, light, `RelayClient`, and `CharacterController`
- `scripts/relay_client.gd` — `WebSocketPeer` client that connects to `ws://localhost:8080/ws` and emits typed signals
- `scripts/character_controller.gd` — Handles `expression`, `motion`, `look_at`, and `speak` commands (attach your 3D model / `AnimationPlayer` here)

## Quickstart

1. Start [`utsei/relay`](https://github.com/utsei/relay) locally (`go run ./cmd/relay`).
2. Open this folder in **Godot 4.3+**.
3. Press **Play (F5)** to connect to `ws://localhost:8080/ws`.
4. Send a test command via `utsei/relay` or `utsei/link` and watch the Output log react.

## Supported Events

| Event `type` | Payload | Handler |
| --- | --- | --- |
| `expression` | `{ "name": "happy", "intensity": 0.8 }` | `apply_expression(name, intensity)` |
| `motion` | `{ "name": "wave", "duration": 2.0 }` | `play_motion(name, duration)` |
| `look_at` | `{ "x": 0.0, "y": 1.6, "z": 1.0 }` | `look_at_target(target)` |
| `speak` | `{ "text": "Hello!", "emotion": "happy" }` | `handle_speak(text, emotion)` |

## License

MIT

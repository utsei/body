# 3D Models

Third-party 3D models stored in this directory are **not** authored by the Utsei project. Attribution, source URLs, and license metadata are listed below.

## Installing & Switching Models

1. Download or extract your `.vrm` model into `assets/models/<folder>/` (for example, `assets/models/faafaa-vrm_free/faa-free.vrm` or `assets/models/Shino-vrm-v2.1/Shino-v2.1.vrm`).
2. Do **not** commit models whose license prohibits redistribution (`Redistribution_Prohibited`). Keep them local only (for example, via a local `.gitignore` inside `assets/models/`).
3. Import assets so Godot generates `.import` files:
   ```sh
   make import
   ```
   (or open the project in Godot with `make editor`).
4. Register the model in `modules/core/character/character_controller.gd`:
   ```gdscript
   const MODELS: Dictionary = {
   	"pixiv": "res://assets/models/pixiv_vrm1_sample/pixiv_vrm1_sample.vrm",
   	"faafaa": "res://assets/models/faafaa-vrm_free/faa-free.vrm",
   	"shino": "res://assets/models/Shino-vrm-v2.1/Shino-v2.1.vrm",
   }
   const DEFAULT_MODEL := "faafaa"
   const FALLBACK_MODEL := "pixiv"

   @export_enum("pixiv", "faafaa", "shino") var active_model: String = DEFAULT_MODEL
   ```
   If you want to add another hotkey, add a branch in `_unhandled_input()`.
5. Switch models in any of these ways:
   - **Runtime hotkeys:** `1` (`pixiv`), `2` (`faafaa`), `3` (`shino`), `M` (cycle through installed models in `MODELS`).
   - **Startup default:** change `DEFAULT_MODEL` in `character_controller.gd`.
   - **Godot Inspector:** select `CharacterController` in `scenes/main.tscn` and change `Active Model`.
   - **Script API:** call `character_controller.switch_model("<key>")` or `character_controller.cycle_model()`.

If the model specified by `DEFAULT_MODEL` is missing on disk, Body logs a warning and falls back to `FALLBACK_MODEL` (`"pixiv"`, `pixiv_vrm1_sample/pixiv_vrm1_sample.vrm`).

## `pixiv_vrm1_sample/pixiv_vrm1_sample.vrm` (tracked default)

- **Original Name:** `VRM1_Constraint_Twist_Sample.vrm` (`v1.0.1`)
- **Format:** VRM 1.0 (54 humanoid bones, 18 preset expressions)
- **Author:** pixiv Inc.
- **Copyright:** © 2022 pixiv Inc.
- **License:** [VRM Public License 1.0](https://vrm.dev/licenses/1.0/)
- **Source:** [pixiv/three-vrm](https://github.com/pixiv/three-vrm) (`packages/three-vrm/examples/models/VRM1_Constraint_Twist_Sample.vrm`)
- **Direct Download:** `https://cdn.jsdelivr.net/gh/pixiv/three-vrm@dev/packages/three-vrm/examples/models/VRM1_Constraint_Twist_Sample.vrm`

### Embedded License Permissions (`VRMC_vrm.meta`)

| Field | Value |
| --- | --- |
| `avatarPermission` | `everyone` |
| `commercialUsage` | `corporation` |
| `creditNotation` | `unnecessary` |
| `allowRedistribution` | `true` |
| `modification` | `allowModificationRedistribution` |
| `allowAntisocialOrHateUsage` | `false` |
| `allowExcessivelySexualUsage` | `true` |
| `allowExcessivelyViolentUsage` | `true` |
| `allowPoliticalOrReligiousUsage` | `true` |

### Preset Expressions

`aa`, `angry`, `blink`, `blinkLeft`, `blinkRight`, `ee`, `happy`, `ih`, `lookDown`, `lookLeft`, `lookRight`, `lookUp`, `neutral`, `oh`, `ou`, `relaxed`, `sad`, `surprised`

## `faafaa-vrm_free/faa-free.vrm` (local only — not committed)

- **Title:** `ふぁふぁ(無料版)` (Fafa Free Edition, `v1.0`)
- **Format:** VRM 0.0 (53 humanoid bones, `SpringBone` enabled, 32 expressions)
- **Author:** たみゅ (`@tamyu` / `@tamyumodel`)
- **Source:** [たみゅ屋(仮) on BOOTH](https://tamyumodel.booth.pm/items/5614226)
- **License:** VN3 License — `【無料版】3Dモデル「ふぁふぁ」` (see `faafaa-vrm_free/VN3 License/Terms of use_en.pdf`; Japanese original `利用規約_ja.pdf` prevails)
- **Credit:** Required (`@たみゅ @tamyu`)

### Embedded License Permissions (`VRM.meta`)

| Field | Value |
| --- | --- |
| `allowedUserName` | `OnlyAuthor` |
| `commercialUssageName` | `Disallow` |
| `licenseName` | `Redistribution_Prohibited` |
| `sexualUssageName` | `Disallow` |
| `violentUssageName` | `Disallow` |

### VN3 License Summary (Free Edition)

| Scope | Permission |
| --- | --- |
| Personal use (non-profit) | Permitted |
| Corporate / commercial use | Please contact the Licensor |
| Modification / adjustment | Permitted |
| Redistribution (original or modified) | Prohibited |
| Integration into software / product dev | Please contact the Licensor |
| Credit notation | Required (`@たみゅ @tamyu`) |

> Do not redistribute or commit `faafaa-vrm_free/` to public repositories or release bundles without checking the license terms above.

### Imported Expressions (`addons/vrm` VRM 0.0 → 1.0 mapping)

`aa`, `angry`, `blink`, `blinkLeft`, `blinkRight`, `ee`, `happy`, `ih`, `lookDownRaw`, `lookLeftRaw`, `lookRightRaw`, `lookUpRaw`, `neutral`, `oh`, `ou`, `relaxed`, `sad`, `Surprised`

Custom expressions: `ぐるぐる`, `しいたけ`, `じと目`, `はぁと`, `ウィンク`, `口角上げ`, `口角下げ`, `困り眉`, `怒り眉`, `涙`, `照れ`, `笑い`, `虚無`, `青ざめ`

### Compatibility Notes

- `UpperChest` bone is absent (49/50 bones indexed by `VRMRig`).
- `Surprised` is capitalized (`surprised` will not match directly in `VRMRig.has_expression`).
- `tests/landing.gd` passes; `tests/clap.gd` fails on `ThumbDistal` x-axis overlap (`~0.1–2.0 mm` at 30 fps).

## `Shino-vrm-v2.1/Shino-v2.1.vrm` & `Shino-vrm-v2.1/Shino-v2.1_ps.vrm` (local only — not committed)

- **Title:** `梓乃 -Shino-` (`ver.2.1`, standard and `_ps` Perfect Sync variants)
- **Format:** VRM 0.0 (54 humanoid bones; 50/50 indexed by `VRMRig`; 14 expressions in `Shino-v2.1.vrm`, 66 imported expressions in `Shino-v2.1_ps.vrm`)
- **Author:** 藤依ひな (柊依屋)
- **Source:** `Shino-vrm-v2.1.zip` (HP: [fujihina.com](https://fujihina.com/contact/), X: `@hina_game31`)
- **License:** Author Terms of Use (see `Shino-vrm-v2.1/Readme.txt`)
- **Credit:** Optional (recommended for commercial use: `柊依屋` / `柊依屋-藤依ひな`)

### Embedded License Permissions (`VRM.meta`)

| Field | Value |
| --- | --- |
| `allowedUserName` | `Everyone` |
| `commercialUssageName` | `Allow` |
| `licenseName` | `Redistribution_Prohibited` |
| `sexualUssageName` | `Disallow` |
| `violentUssageName` | `Disallow` |

> Do not redistribute or commit `Shino-vrm-v2.1/` to public repositories or release bundles (`Redistribution_Prohibited`).

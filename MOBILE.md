# 📱 Mobile Support — Android

This branch makes **godot-gta7** playable on Android without touching the desktop
experience. Desktop stays on Forward+ with mouse + keyboard; a phone gets the
Mobile renderer and a full set of touch controls.

---

## What changed

| Area | Change |
|:-----|:-------|
| Renderer | `forward_plus` on desktop, `mobile` on Android, OpenGL 3 fallback |
| Textures | ETC2/ASTC import enabled (`import_etc2_astc`) — required by Android GPUs |
| Window | Landscape only, `canvas_items` stretch with `expand` aspect |
| Touch | `TouchUI` autoload: virtual joystick + 12 ability buttons |
| Aiming | Touch buttons auto-aim at the nearest enemy within 900 px |
| HUD | Debug panel and keyboard cooldown list hidden on touch; satchel moved clear of the thumbs |
| Export | `export_presets.cfg` with a ready Android preset |

The desktop mouse/keyboard path is unchanged: the touch layer only appears when
`OS.has_feature("mobile")` is true or a touchscreen is detected.

---

## Controls on a phone

- **Left thumb** — virtual joystick, same speed and facing as WASD.
- **Right thumb** — 6 × 2 ability grid:

  | Row 1 | Punch | Fire | Step | Snare | Nova | Lance |
  |:------|:------|:-----|:-----|:------|:-----|:------|
  | **Row 2** | Hex | Orbs | Gravity | Bolt | Wave | Pact |

- Spells cast at the **nearest enemy**; with no enemy in sight they cast where
  the Hero is facing.
- Locked boon abilities are greyed out. The thin bar under each button is its
  cooldown.
- **INVENTORY** moves to the top-left on touch, and the satchel opens top-right.
- Taps also work on the satchel and boon screens: touches are mirrored as mouse
  events for the GUI, and the game ignores those mirrored copies so a tap never
  also swings the sword.
- The boon screen takes priority over gameplay touches.

---

## Build it

### Once per machine

1. **Godot 4.7.2 export templates** — Editor → *Manage Export Templates* →
   *Download and Install*.
2. **JDK 17**:
   ```bash
   # Fedora
   sudo dnf install java-17-openjdk
   ```
3. **Android SDK** (command-line tools are enough):
   - `cmdline-tools`, `platform-tools`, `build-tools`
   - Set `ANDROID_HOME` or point the editor at it.
4. In Godot: *Editor → Editor Settings → Export → Android*
   - **Android SDK Path**
   - **Java SDK Path** (the JDK 17 install)
5. *(Optional)* Project → *Install Android Build Template* — only needed for
   gradle builds, plugins, or an `.aab` for Google Play. The prebuilt template
   handles a plain APK.

### Every export

```bash
# one-time after pulling: make the ETC2/ASTC imports
godot --headless --path . --import

# debug APK (uses the auto-generated debug keystore)
godot --headless --path . --export-debug "Android" build/android/godot-gta7.apk
```

Or in the editor: **Project → Export → Android → Export Project**.

Release builds need a keystore: *Export → Android → Keystore* → set the release
user, password, and `.keystore` path. The preset currently ships **arm64-v8a**
only (Play Store requirement); enable `armeabi-v7a` in the preset for older
32-bit devices.

---

## Testing the touch layout on desktop

The layer can be forced on for layout checks:

```bash
godot --path . -- --touch-ui
```

The mouse then drives the joystick and buttons, so the whole layout can be
checked without a phone.

The input plumbing has a headless smoke test:

```bash
godot --headless --script res://tools/test_mobile.gd
```

---

## Notes / current limitations

- Re-run `godot --headless --import` after pulling: ETC2/ASTC adds a second
  imported copy of every texture, and the old `.godot/imported` cache is ignored
  by Git.
- `rendering_device/fallback_to_opengl3` is on, so devices without a usable
  Vulkan driver fall back instead of failing to start.
- No pause/menu button yet; Android's back gesture exits the app.
- Performance depends on the device: many 2D lights and particles are active in
  the arena. The Mobile renderer is selected automatically; no per-quality
  setting exists yet.

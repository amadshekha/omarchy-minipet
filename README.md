# Mini Pet

**Mini Pet** is a realistic little orange tabby who lives in your top bar on [Omarchy Linux](https://omarchy.org) (Arch Linux) — and he has a job.

![Mini Pet preview](preview.png)

## What Mini Pet does

- **Roams your top bar** — walks and runs smoothly across the whole bar over other widgets (all widgets stay clickable), and hides automatically behind fullscreen apps.
- **Lives his own little life** — sits and swishes his tail, curls up to nap with floating `z z z`, stretches and yawns, grooms his paw, purrs, and meows.
- **Left-click** — stops to look at you, pops a heart, and purrs or meows (or wakes up with a sleepy yawn).
- **Right-click (his job!)** — cleans out your laptop's trash right away, announces *"Mini Pet, Mini Pet is now cleaning the trash!"*, and notifies you how many items he cleared.

## Install

```bash
omarchy plugin add https://github.com/amadshekha/omarchy-minipet.git --enable
```

## Dependencies

- Omarchy Shell (`omarchy-shell` / Quickshell, Qt 6.12+)
- `gio` (from `glib2`, standard on Omarchy) for emptying the trash; falls back to the standard XDG Trash folder if unavailable.
- No network access, no background services, no elevated privileges required.

## Remove

```bash
omarchy plugin remove amad.minipet
```

## License

[MIT](LICENSE)

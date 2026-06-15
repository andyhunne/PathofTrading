# Known issues — tools overlay

## Follow-PoE2: doesn't auto-return on workspace switch  (parked 2026-06-15)

**Symptom:** With "Follow PoE2" enabled, the overlay correctly hides when you
leave the game's workspace, but does **not** reliably re-show when you switch
back to it.

**Confirmed not a Hyprland data problem.** `hyprctl activewindow -j` reports the
game correctly on return:

```
["steam_app_2694490", "Path of Exile 2", 9]
```

**What we tried (insufficient):** recompute `gameFocused` imperatively on
`Hyprland.activeToplevelChanged` / `focusedWorkspaceChanged` /
`focusedMonitorChanged`, plus a 400 ms poll of `Hyprland.activeToplevel` while
following. Still misses the workspace-switch case — so `Quickshell.Hyprland`'s
`activeToplevel` appears not to update on a bare workspace switch.

**Likely fix (future):** stop depending on the `Quickshell.Hyprland` module for
focus. Instead poll `hyprctl activewindow -j` via a `Process` (the same pattern
the price-check uses), or read the Hyprland `socket2` event stream directly —
both reflect the focus change reliably.

Not a deal-breaker; the toggle still works for tab/app focus, just not the
workspace-switch return.

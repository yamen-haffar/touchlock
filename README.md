# TouchLock

A tiny macOS menu-bar app for stepping away from your laptop. Press **⌘⇧L** to arm it: the next mouse move, click, trackpad touch, scroll or key press **locks the Mac instantly**. Unlocking with your password disarms it.

I built it for working in public places with long jobs running: arm it, walk away, and anyone who touches the laptop gets a lock screen while my work keeps going.

## How it works

- **Global hotkey** (⌘⇧L) registered with Carbon; a menu-bar icon shows armed or disarmed.
- **No special permissions:** instead of tapping input events (which needs Accessibility access), it polls macOS's "seconds since last input" counter every 0.2 s. A 3-second grace period lets you take your hands off after arming.
- **Keeps work running:** while armed and while locked afterwards, it holds an IOKit power assertion so the Mac doesn't idle-sleep.
- Disarms automatically when the screen unlocks; can start at login.

## Build

```bash
./build.sh   # compiles with swiftc, ad-hoc signs, installs to ~/Applications and launches
```

## Tech

Swift · AppKit · Carbon (hotkeys) · IOKit (power assertions) · ServiceManagement (launch at login)

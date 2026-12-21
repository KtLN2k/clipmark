# Clipmark

A visual clipboard history for macOS. Press **⌘⇧V** and everything you copied
shows up as beautiful cards — text, links, colors, code, images, emails.
Search, pin, and paste with Enter or ⌘1–9.

**Private by design:** everything stays on your Mac. No account, no sync,
no analytics. Copies from password managers are never recorded, secret-looking
strings (API keys, tokens, card numbers) are skipped, and history auto-clears
after 30 days.

Part of the *mark family: [Daymark](https://ktln2k.github.io/daymark/) draws
your calendar as wallpaper; Clipmark keeps your clipboard visible.

## Status

Early MVP (0.1 in progress). Menu-bar app, Swift + SwiftUI, macOS 14+.

Working so far:
- Clipboard tracking (text, links, colors, code, emails, images)
- Floating card panel with search and full keyboard navigation
- Pin, delete, clear-all, pause tracking
- Paste back into the frontmost app (Accessibility permission), with a
  copy-only fallback
- Privacy filters: ignored password-manager apps, sensitive-pattern skip,
  30-day auto-clear, 500-item cap

Next:
- Link previews, richer code highlighting
- OCR search inside images
- Smart actions per type (open link, convert color, strip tracking params)
- Settings window, custom shortcut, launch at login
- Signed release + Homebrew cask

## Build

```bash
swift build -c release
.build/release/Clipmark
```

Or open the folder in Xcode and run the `Clipmark` scheme.

> Note: pasting into other apps uses a simulated ⌘V, which needs
> Accessibility permission (System Settings → Privacy & Security →
> Accessibility). Without it, Clipmark still puts the clip on your
> clipboard so you can paste manually.

## License

MIT

# Cabweb

A web browser written in [Cabby](https://github.com/cabby-lang/cabby), for
Cabpatch and any Linux desktop. The pages are WebKit's, through Cabby's
`use web` library (WebKitGTK, the engine GNOME Web is built on). Cabweb
draws everything around them itself, in Cabby's look: cards with gaps
between them, the same as cabbar's and CabRider's.

By Thomas Paul Whalan.

```
cabweb [ADDRESS]
cabweb --private [ADDRESS]
```

## What it has

- **Tabs.** Ctrl+T opens a new tab and Ctrl+W closes one. Ctrl+Tab goes to
  the next tab, and Ctrl+1 to Ctrl+9 to that tab. A link that wants a new
  tab gets one. A tab shows when its page is loading, and a red dot when
  it's using the screen, the camera or the microphone.
- **Getting around.** Back, forward, reload and home. In the address bar
  (Ctrl+L) you can type an address, or words to search for (DuckDuckGo
  unless you choose another search). As you type, it suggests your
  bookmarks first, then the pages you visit most.
- **Bookmarks.** The star in the address bar, or Ctrl+D, bookmarks a page.
  Bookmarks show in the bar's third card and on the start page.
- **History**, kept in `~/.local/share/cabweb/places.db` (SQLite). Ctrl+H
  shows it, and you can forget it from there.
- **Finding on the page.** Ctrl+F opens a find box; Enter goes to the
  next match and Shift+Enter to the last. It says how many times the words
  are on the page.
- **Private windows.** Ctrl+Shift+P, or `cabweb --private`. Nothing from a
  private window is kept: no history, and no cookies or sign-ins once it's
  closed. Its tabs share nothing with any other window. It's mauve, so you
  can tell it apart.
- **How pages reach you.** The shield in the address bar shows the
  computer's VPNs (NetworkManager's: WireGuard, OpenVPN) and turns them on
  and off. A private window can also send its own pages through Tor, or
  through a VPN of its own (WireGuard's `wireproxy`).
- **Screen sharing**, for calls, with nothing to install or turn on. A
  page asks first, and a row in the bar shows while it's sharing, with
  "Stop sharing". On Cabpatch, `cabbar pick-screen` chooses what's shared.
- **Pages asking for things** (the screen, the camera, where you are,
  notifications) are asked about in the bar's third card. Nothing is
  allowed without your yes.
- **Downloads** go to your Downloads folder. Ctrl+J shows them, and the
  bar shows how far along each one is.
- **Zoom**, from the menu.

## Settings

Cabweb's settings live in `~/.config/cabweb/settings`, and Cabsettings'
Programs page shows them:

| | |
|---|---|
| `search` | the start of a search address: `https://duckduckgo.com/?q=` |
| `home` | the home page (none: Cabweb's start page) |
| `private_proxy` | a proxy for private windows' pages: `socks5://127.0.0.1:25344` (wireproxy's), or `socks5://127.0.0.1:9050` (Tor's) |

## Coming next

- **Saved passwords and filling in forms.** Passwords will be kept in a
  vault file locked with a key (AES-256-GCM, Cabby's `use secrets`). The
  key lives in the desktop's keyring, which unlocks when you log in.
- **Syncing** bookmarks, history and settings with your own sync server,
  written in Cabby. Everything is encrypted before it leaves your
  computer, so the server never sees what it keeps.
- **A `use gui` version**, so it matches the rest of the suite underneath
  as well, and runs on a Mac with the Mac's own WebKit.

## Building

Cabweb needs Cabby with its gtk and web libraries, which need GTK 4 and
WebKitGTK 6.0 (`gtk4 webkitgtk-6.0` on Arch, `libgtk-4-dev
libwebkitgtk-6.0-dev` on Debian):

```
make
sudo make install
```

`make test` runs it in a virtual display (`xvfb-run`), with its pages
served by a small web server on the same computer.

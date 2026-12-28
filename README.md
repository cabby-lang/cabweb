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

- **Tabs.** There's no strip of them, so the page has the room: the
  button at the start of the address card says how many there are, with
  a coloured dot when one in the background wants you. A tab wants you when it opened there and you haven't looked, when it asks something, or when its title changed while you were away (a new message, a reply: "(2) Inbox"). Click it, or press Ctrl+Tab
  (or Ctrl+Shift+A), for the switcher: a card for each tab, as the
  launcher has, with a picture of its page as you last saw it, and what
  it's doing (loading, the same coloured dot when it wants you, a red dot
  when it's using the screen, the camera or the microphone). The
  pictures are kept in memory's own folder (`$XDG_RUNTIME_DIR`), never
  on the disk, and are gone when the window closes. Type to find one by its
  title or address; the arrow keys or Ctrl+Tab move, Enter goes there,
  Delete or Ctrl+W closes the one chosen, Escape goes back. Ctrl+Tab then
  Enter goes back and forth between the last two. Ctrl+T opens a new tab,
  Ctrl+W closes one, and Ctrl+1 to Ctrl+9 go to that tab. A link that
  wants a new tab gets one. With `tab_strip yes` in the settings, the
  strip of tabs is back, as before (with the dot on a tab that wants you).
- **Tabs from last time.** Close Cabweb and start it again, and your tabs
  are back, the one you were on shown. The others wait, with their titles
  on their cards, and load when you look at them, so starting stays quick.
  A private window's tabs aren't kept. `restore_tabs no` in the settings
  starts with a new tab instead.
- **Getting around.** Back, forward, reload and home. In the address bar
  (Ctrl+L) you can type an address, or words to search for (DuckDuckGo
  unless you choose another search). As you type, it suggests your
  bookmarks first, then the pages you visit most.
- **Bookmarks.** The star in the address bar, or Ctrl+D, bookmarks a page.
  Bookmarks show in the bar's third card and on the start page.
  The Bookmarks page (from the menu) imports another browser's: the HTML
  file Firefox, Chrome, Safari and Edge export, or Chrome's own
  `Bookmarks` file. Bookmarks already here are left as they are. Put
  them in the order you want there: drag one by its handle (⠿) onto
  another to put it before it, or below the last, or move it with its ↑
  and ↓ (on a phone). The bar and the start page keep that order, and so
  do your other computers.
- **History**, kept in `~/.local/share/cabweb/places.db` (SQLite). Ctrl+H
  shows it, and you can forget it from there.
- **Finding on the page.** Ctrl+F opens a find box; Enter goes to the
  next match and Shift+Enter to the last. It says how many times the words
  are on the page.
- **Private windows.** Ctrl+Shift+P, or `cabweb --private`. Nothing from a
  private window is kept: no history, and no cookies or sign-ins once it's
  closed. Its tabs share nothing with any other window. It's mauve, so you
  can tell it apart, and its glasses (and the word Private, with room)
  sit first in the address bar, and by the tabs' switcher.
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
- **Saved passwords.** When you sign in to a site, Cabweb asks whether to
  save the password ("Save", "Not now", "Never for this site"). The next
  time that site's sign-in form shows, "Sign in as …" fills it in. On a
  form for a new password, "Use a strong password" fills in a random
  one, and Cabweb then asks to save it. A password is only ever offered
  to the site (scheme, host and port) it was saved on.
  - They're kept in one vault file, `~/.local/share/cabweb/vault`, locked
    with a key (AES-256-GCM). The key is kept in your desktop's keyring
    (GNOME Keyring or KeePassXC), which unlocks when you log in, so
    there's nothing to type, and the file is no use copied off the
    computer.
  - The Passwords page (from the menu) lists them, once you've typed
    this computer's password (checked as logging in checks it; on a
    phone, its own lock asks: a fingerprint, face or PIN; shown for
    five minutes, or until you hide them again). You can copy a password
    there (it's taken off the clipboard half a minute later, if it's
    still there) or remove one, and import passwords exported from
    Firefox or Chrome (their CSV file).
  - Private windows fill passwords in, but never save them.
- **Filling in forms.** When you send a form with your name, email, phone
  or address (a delivery address, a contact form), Cabweb asks whether to
  keep them ("Keep them", "Not now"). On the next form that asks,
  "Fill in: …" fills each box it knows, choosing from lists (a state, a
  country) by name, and leaving alone what's typed already. A box is
  known by what the page says it's for (its `autocomplete`), else by its
  name or label. The details are kept in the vault with the passwords,
  locked the same way, synced with them, and listed on the Passwords page
  (Your details), where one can be removed.
- **Sync.** Your bookmarks, history and saved passwords can be kept the
  same on each of your computers, through a server of your own (see
  below). Everything is locked before it's sent, with a sync key that
  never leaves your computers, so the server keeps only what it can't
  read. Cabweb syncs as it starts, every ten minutes, and a few seconds
  after you add a bookmark or save a password. A bookmark or password you
  remove is removed on your other computers too, and so is forgetting the
  history. Private windows never sync. The same server keeps the rest of
  the suite in step, locked the same way: CabMail's accounts, and
  CabLife's calendar.
- **Downloads** go to your Downloads folder. One starting brings up a
  card under the downloads button, floating over the page: the newest
  five, how far along each is, a ✕ to cancel, and the downloads page and
  the folder. It goes a little while after the last ends. Ctrl+J shows
  them all.
- **The menu** (☰) is a card under its button, everything in it a row.
  A click anywhere else (the page too) puts it away, as does Escape.
- **Pages on the home screen open as apps.** A page added with **Add to
  home screen**, opened from there (the launcher, or a phone's home
  screen), has a bar of one card: back, forward, reload, Home (its own
  address) and its title, with no address, bookmarks or menu, so it feels
  like an app of its own. Pages added before this need adding again.
- **Your own network, typed plainly.** An address like `192.168.1.1`,
  `nas.local` or `router.lan` opens with `http://` (they have no
  certificate); anything else is tried with `https://`.
  **Add to home screen** puts the page in your launcher (a `.desktop`
  file opening it in Cabweb, with the site's icon), or on a phone's home
  screen.
- **Zoom**, from the menu.

## Settings

Cabweb's settings live in `~/.config/cabweb/settings`, and Cabsettings'
Programs page shows them:

| | |
|---|---|
| `search` | the start of a search address: `https://duckduckgo.com/?q=` |
| `home` | the home page (none: Cabweb's start page) |
| `private_proxy` | a proxy for private windows' pages: `socks5://127.0.0.1:25344` (wireproxy's), or `socks5://127.0.0.1:9050` (Tor's) |
| `tab_strip` | `yes` shows the tabs as a strip along the top, as most browsers do; `no` (the usual) leaves the page that room, the tabs in the switcher |
| `cookies_from_other_sites` | `yes` lets a site shown inside another page keep cookies, for sites that say "This browser isn't supported... allow cookies" without them (claude.ai's previews); `no` (the usual) keeps them apart from trackers |

## The sync server

`cabweb-sync` is the server, also written in Cabby, and installed with
Cabweb. Run it on a computer that's usually on (a home server, a
Raspberry Pi):

```
cabweb-sync new-account      # an account, and its token: keep it for Cabweb
cabweb-sync serve            # keeps things in ~/.local/share/cabweb-sync, on port 8471
```

Each person has an account of their own (`new-account` for each). A
**household** is what accounts share: CabLife's family calendar. One
person's CabLife makes it and gives an invitation (a code, good for two
days and used once); another's joins with it. What a household keeps is
locked with a key only its members have: the key reaches a new member
inside the invitation, locked with its code, which the server never sees
either.

**On a server**, run it as the system's own service: it then runs from
when the server starts, whoever's logged in, as a user of its own
(`cabweb-sync`, with no login, that can reach nothing but its folder),
not as you, and not as root:

```
sudo make install-server             # the service, and its user
sudo systemctl enable --now cabweb-sync
sudo -u cabweb-sync cabweb-sync new-account --folder /var/lib/cabweb-sync
```

It keeps everything in `/var/lib/cabweb-sync`. `sudo systemctl status
cabweb-sync` and `journalctl -u cabweb-sync` show how it's doing. Accounts
made before, as yourself, can come with it, so your computers carry on
with the same token and sync code:

```
systemctl --user disable --now cabweb-sync
sudo cp -r ~/.local/share/cabweb-sync/accounts /var/lib/cabweb-sync/
sudo chown -R cabweb-sync:cabweb-sync /var/lib/cabweb-sync
sudo systemctl restart cabweb-sync
```

**On a computer of your own**, it can be a service of yours instead (both lines, once):

```
systemctl --user enable --now cabweb-sync
sudo loginctl enable-linger $USER     # without it, it stops whenever you log out of the server
```

It's a *user* service, so it's `systemctl --user status cabweb-sync`
(plain `systemctl status` looks among the system's, and won't find it).
`cabweb-sync status` says whether it's running, whether it's kept
running while you're logged out, and the address to give Cabweb.

Then, in Cabweb, open the menu's **Sync** page:

1. **On the first computer**, give the server's address
   (`myserver:8471`) and the account's token, and press "Turn sync on".
   Cabweb makes the sync key, keeps it in the keyring, and syncs.
2. **On each other computer**, paste the first computer's sync code (on
   its Sync page, under "Show the sync code") and press "Join". The code
   holds the server's address, the token and the key, so treat it as you
   would a password.
   On a phone (or any computer with a camera), press **Scan its QR
   code** instead and hold it up to the QR code: "Show the sync code"
   shows one under the code, and so does the public sign-up page.

How it works:
- The server keeps one locked blob each for bookmarks, history and
  passwords, with a version number. A computer sends a new version only
  if it's replacing the newest. If another computer got there first,
  Cabweb merges that one in and sends again.
- Merging: for each bookmark and password, the most recent change wins.
  History keeps the most visits and the latest visit.
- The server knows each account only by its token's SHA-256.
- It's plain HTTP unless you give it a certificate (`--cert`, `--key`).
  On your own network, or over Tailscale, that's fine, since what's sent
  is already locked. For the internet, give it a certificate, or put Caddy
  in front of it. `--here` keeps it to the same computer.

### A public server: anyone may sign up

A sync server can also be open to others, for people who'd rather not run
their own: they sign up on a web page (Cabby's site, `/sync/`), with three
checks a bot can't easily pass. First Cloudflare Turnstile (free), checked
by the server; then a code emailed to them, typed back; then the account,
one for each email address (kept only as a fingerprint). Their sync key is
made in their browser and never sent, so it's as sealed as your own. Each
account has a quota, and **DELETE /v1/account** takes it, and everything
it keeps, away.

It's off until the server's folder has a `public.json`:

```json
{
	"turnstile_secret": "0x4AAAA...",
	"mail_command": "msmtp -t",
	"from": "sync@your-domain.example",
	"allow_origin": "https://cabby-lang.github.io",
	"quota_mb": 20,
	"accounts": 500,
	"signups_an_hour": 30
}
```

- **turnstile_secret**: from Cloudflare's dashboard (Turnstile, Add widget,
  for `cabby-lang.github.io`): its secret key here, its site key in the
  website's `sync.json`, beside the server's address.
- **mail_command**: sends an email given on its input, as `sendmail` does.
  `msmtp -t`, set up with a free email provider's SMTP server (its
  `~/.msmtprc`), is enough.
- **allow_origin**: the page's site, so its browser may ask the server.

The server has to be reachable over HTTPS (the page is). At no cost:
**Tailscale Funnel** from a computer at home (`tailscale funnel --bg 8471`
gives it a fixed `https://your-computer.your-tailnet.ts.net` address), or
an **Oracle Cloud Always Free** server, with Caddy in front for HTTPS.
The address goes in the website's `sync.json`.

## Coming next

- **Syncing settings** as well (the search, the home page).
- **The `use gui` version** used day to day (it's new: see Building).

## Building

Cabweb needs Cabby 1.122.0 or newer (for its address bar's box, which
works as every Cabby app's does), with its gtk and web libraries, which need GTK 4 and
WebKitGTK 6.0 (`gtk4 webkitgtk-6.0` on Arch, `libgtk-4-dev
libwebkitgtk-6.0-dev` on Debian):

```
make
sudo make install
```

`make test` runs it in a virtual display (`xvfb-run`), with its pages
served by a small web server on the same computer.

### In gui windows

Cabweb can also be built on Cabby's own gui windows (SDL), as the rest of
the suite is, instead of GTK's. Its pages are then drawn by WPE WebKit,
off screen, and shown by gui. That needs Cabby with its gui and web
libraries built against WPE WebKit 2.52 or later (`sdl3 sdl3_ttf
wpewebkit` on Arch; Debian 13's WPE is too old, so there it's the gtk
one for now):

```
make WINDOWS=gui
sudo make install
```

The program is the same; only `use gtk` becomes `use gui` (the Makefile
makes those copies of the sources in `build/gui`).

### On a Mac

On a Mac, Cabweb is built on gui's windows, with its pages shown by the
Mac's own WebKit (Safari's engine), which Cabby lays over the window. It
needs Cabby 1.121.0 or newer (a click away puts the menu and the bookmarks' card away), built and installed on the Mac (`brew
install libffi pkgconf sdl3 sdl3_ttf openssl jpeg-turbo`, then `make` and
`sudo make install` in Cabby's folder). Then, here:

```
make
sudo make install
```

That puts `Cabweb.app` in Applications, with its icon: open it from
Launchpad or Spotlight, and keep it in the Dock (`make install
APPLICATIONS=~/Applications` puts it in your own instead, with no sudo).
`make Cabweb.app` makes the app here alone.

### On Android

`make apk` makes `cabweb.apk`, Cabweb as an Android app: gui's windows,
with its pages shown by the phone's own WebView, which Cabby lays over the
window. It needs Cabby 1.116.0 or newer (for the Passwords page, which
the phone's own lock opens), with its runtime built for
Android (`make android` in Cabby's folder; Cabby's `android/README.md`
says what that needs). Then put it on the phone with `adb install -r
cabweb.apk`, or copy it there and open it.

```
make apk
```

On a phone the tab pictures, the passwords and the sync work as on a
computer. The bar fits a narrow window: home, how pages reach you and
(narrower still) forward give their room to the address, and the
downloads' button shows only while there are any. A phone has one
window, so the menu's **Private tabs** swaps in a second set of tabs,
as Chrome's are (and **Back to your tabs** swaps back); closing the last
private tab goes back too. They share the phone's cookies with the
others (Android keeps one store of them for an app), their proxy isn't
used, and the VPN card has nothing to turn on (there's no
NetworkManager). A page added to the home screen opens in a new tab,
even while Cabweb's open, and the phone's Back button leaves the tabs'
switcher for the tab you were on, or puts the menu away. The menu's
bigger on a phone, over the rest dimmed: a tap away puts it away.
Closing the last tab leaves a new one in its place, rather than closing
Cabweb.

Cabweb can be the phone's **default browser**. The start page offers
**Make Cabweb this phone's browser** until it is, and Android asks you;
Android's Settings, under Default apps, chooses it too. Then links tapped
in other apps open in Cabweb, in a new tab if it's already open. That
needs Cabby 1.119.0 or newer (`--app-browser`).

CI builds it and runs it in Android's emulator, with a site typed into
the address bar, then tabs opened and every one closed.

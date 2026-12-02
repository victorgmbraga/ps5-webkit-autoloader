<p align="center">
 <img src="./assets/icon.svg" width="128" />
</p>
<h1 align="center">PS5 WebKit Autoloader</h1>
&nbsp;
<p align="center">Automatically loads the WebKit exploit and <b>kstuff-ng</b>.<br>Supports firmwares <b>3.00&ndash;13.60</b>.</p>

<p align="center">
    <b>Other Autoloaders:</b><br>
    <a href="https://github.com/itsPLK/ps5-y2jb-autoloader">Y2JB</a> |
    <a href="https://github.com/itsPLK/ps5-bdjb-autoloader">BD-JB</a> |
    <a href="https://github.com/itsPLK/ps5-lua-autoloader">Lua</a>
</p>

## Why WebKit Autoloader?

WebKit exploits are usually loaded by pointing your PS5's DNS at some server hosted by someone on the internet. That means you're putting your trust in whoever runs that server — and if it goes down, changes, or disappears, your setup breaks.

This autoloader does it differently:

- **Fully offline, no third-party DNS.** After a one-time install from your PC, everything is served straight from your PS5. There's nothing external to go down or change behind your back.
- **One-time setup, then a homescreen shortcut.** Once it's installed, you don't need a PC or the internet — just launch "WebKit Autoloader" from the homescreen and you're done.
- **kstuff-ng starts automatically.** The exploit embeds a one-shot launcher; no ELF is sent over a payload socket. After the chain runs, kstuff-ng is already running in its own process.

> This build intentionally does not include `autoload.txt` or Payload Manager. The homescreen app always launches kstuff-ng.


## Setup Instructions

There are two ways to set up the autoloader, depending on whether you're already jailbroken.

### Already jailbroken? Just load the installer ELF

1. Download `webkit-autoloader-installer_vX.Y.Z.elf` from the [Releases](https://github.com/itsPLK/ps5-webkit-autoloader/releases) page.
2. Send it to your PS5 with your existing payload loader (for example `elfldr`).
3. The installer opens the browser to cache the autoloader page, creates the **WebKit Autoloader** app on the homescreen, and exits.
4. **Reboot once**, then launch **WebKit Autoloader** from the homescreen.

### Not jailbroken yet

If you aren't jailbroken yet, you'll need to host the exploit locally on your PC for the initial setup:

1. Download `webkit-autoloader-host.py` (or the `.exe`) from the [Releases](https://github.com/itsPLK/ps5-webkit-autoloader/releases) and run it on a PC on your network.
2. On your PS5, set your network's DNS server to your PC's IP address.
3. Open the **User's Guide** from Settings to run the installer, which adds the **WebKit Autoloader** app to your homescreen.
4. **Reboot once**, then launch **WebKit Autoloader** from the homescreen.

## How to Use

After the one-time install, just launch **WebKit Autoloader** from the homescreen. It runs the WebKit exploit and starts **kstuff-ng** automatically; there is no payload configuration.

The PC host setup page still uses the existing one-time installer flow. The runtime homescreen page does not open a payload socket.

## Additional Info

<Details>
<Summary><i>How to update the autoloader?</i></Summary>

The autoloader content is cached on the console, so updating is exactly the same as the initial install. Simply follow the **[Setup Instructions](#setup-instructions)** using the new release files.

The latest installer payload will re-create the homescreen app and refresh the cached page for you.
</Details>

<Details>
<Summary><i>Which kstuff-ng version is bundled?</i></Summary>

The build pins the kstuff-ng v1.00 release asset and verifies its SHA-256 before embedding it into the one-shot launcher. Updating kstuff-ng requires rebuilding the launcher and installer from the source tree.
</Details>

---

## For developers

If you want to create or test your own WebKit payloads, check out [ps5-webkit-remote-loader](https://github.com/itsPLK/ps5-webkit-remote-loader), which this project is based on. It lets you send and run JavaScript payloads directly over the network on port 9027.

Build both release artifacts with `./build_release.sh` (Docker required). The modular
page uses remote-loader's vendored Wobkot userland with Relapse and Poops.
`autoloader.js` owns exploit selection. On the homescreen page it hands off to
the embedded `kstuff-launcher.elf`; `kexp` loads that launcher, which spawns
kstuff-ng in a fresh process without opening port 9021. The separate PC host
page still uses the stock elfldr plus installer ELF for the one-time setup.
`make page` compiles the launcher and therefore needs the PS5 SDK; `make all`
runs it inside Docker. Run `make test` for the offline checks and `make dev` for
a local preview. See [ARCHITECTURE.md](ARCHITECTURE.md).

## Credits

* **[ufm42](https://github.com/ufm42)** — [Wobkot](https://github.com/ufm42/wobkot), the active userland, ROP, and Relapse base
* **[EchoStretch](https://github.com/EchoStretch)** — [kstuff-ng](https://github.com/EchoStretch/kstuff-ng), the embedded runtime payload
* **[jordyidk](https://github.com/jordyidk)** & contributors — [slopkit (Poops)](https://github.com/jordyidk/slopkit)
* **[soniciso1](https://github.com/soniciso1)**, **[ntfargo](https://github.com/ntfargo)** & contributors — [Relapse](https://github.com/soniciso1/relapse)
* **[john-tornblom](https://github.com/john-tornblom)** — [ps5-payload-sdk](https://github.com/ps5-payload-dev/sdk/) and [elfldr](https://github.com/ps5-payload-dev/elfldr)
* See [ps5-webkit-remote-loader](https://github.com/itsPLK/ps5-webkit-remote-loader) for runtime and toolchain credits.
* Everyone else contributing to the PS5 homebrew scene.


## Disclaimer

This tool is provided as-is for research and development purposes only. Use at your own risk. The developers are not responsible for any damage, data loss, or consequences resulting from the use of this software.

## License

This project is licensed under the GPL-3.0 License.

## Donate
- [donate to PLK](DONATE.md)

## Star History

<a href="https://www.star-history.com/?repos=itsplk%2Fps5-webkit-autoloader&type=date&releases=&legend=bottom-right">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=itsplk/ps5-webkit-autoloader&type=date&theme=dark&legend=bottom-right" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=itsplk/ps5-webkit-autoloader&type=date&legend=bottom-right" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=itsplk/ps5-webkit-autoloader&type=date&legend=bottom-right" />
 </picture>
</a>

<p align="center"><img src="docs/icon.png" width="128" alt="BoredPills icon"></p>

<h1 align="center">BoredPills</h1>

<p align="center"><b>Get the Protection Override pill out of your macOS menu bar.</b></p>

macOS 27 puts a "pill" in the menu bar that you cannot turn off: **System & App Protection Override**, the dark
pill with a number. It appears whenever an app listens to your keyboard and mouse (window managers, dictation
tools, display utilities...). Its "Hide Live Activity" item is greyed out and there is no switch in System Settings.

BoredPills is a tiny menu bar app that keeps it away.

> **What you get:** the big override pill is replaced by one small, ordinary menu bar icon that still lists the
> apps when you click it. On macOS 27 a second switch, **Remove the icon too**, takes that icon away as well.

| Before | After |
| --- | --- |
| ![Menu bar with the protection override pill](docs/before.png) | ![Menu bar with the pill replaced by a plain icon](docs/after.png) |

<p align="center"><img src="docs/panel.png" width="320" alt="BoredPills panel"></p>

## Features

- Swaps the **System & App Protection Override** pill for a small plain icon - and keeps it that way when a new
  app starts using an event tap
- **Remove the icon too** (macOS 27, off by default): takes the leftover icon out of the menu bar
- Launch at login
- Can hide its own menu bar icon and run fully in the background
- English and Polish
- No kernel extensions, no patched system files, **SIP stays on**

## Requirements

- macOS 26 or newer on Apple silicon (built and tested on macOS 27.3)
- **Full Disk Access** - the setting BoredPills changes lives in a protected system preferences domain

## Install

**Download:** grab `BoredPills-x.y.z.zip` from the [latest release](https://github.com/boredmarcin/BoredPills/releases/latest),
unzip it and move `BoredPills.app` to `/Applications`.

The release build is signed with a Developer ID and notarized by Apple.

**Or build it yourself** - one command, about ten seconds:

```sh
git clone https://github.com/boredmarcin/BoredPills.git
cd BoredPills
./build.sh --install     # builds, copies to /Applications, launches
```

You need the Swift 6.2 toolchain: Xcode or the Command Line Tools (`xcode-select --install`).

Then give it access:

1. Click the BoredPills icon in the menu bar and press **Open Settings**
   (or open System Settings -> Privacy & Security -> Full Disk Access).
2. Add and enable **BoredPills**.
3. Quit BoredPills and open it again.

The warning triangle in the menu bar turns into an eye icon once access works.

## How it works

The pill is drawn by `AXVisualSupportAgent`. The agent reads an undocumented list,
`APIUsageLiveActivityHiddenClients`, from the `com.apple.universalaccess` preferences domain. BoredPills:

1. reads which apps the agent has recorded (`DisplayInUseState` in the same domain),
2. adds their bundle identifiers to the hidden list,
3. posts the Darwin notification `com.apple.accessibility.api-usage.live-activity-hidden-clients.changed`.

When every active app is on the list, the agent replaces the pill with a plain menu bar icon. macOS keeps that
icon in the bar wherever it is dragged, so menu bar managers that move icons out of sight leave it alone.

**Remove the icon too** uses the menu bar's assessment mode from the private `MenuBarClientCore` framework: while
BoredPills holds an assertion, the bar shows only the system items and the apps on a list. BoredPills lists every
running app except `AXVisualSupportAgent`, so only that icon goes. macOS drops the assertion when BoredPills quits.

**What about the Now Playing pill?** Not supported. Its Live Activity belongs to `mediaremoteagent`; killing the
helper that draws it only leaves an empty pill behind, and no usable switch has turned up yet. Ideas welcome.

## Good to know

- **This hides a security indicator.** The override pill exists to tell you that an app can watch your keyboard and
  mouse. With BoredPills on, a new app that starts doing so is hidden automatically and you will not be told. Use
  it if you know what runs on your Mac.
- **A small icon stays** unless you turn on **Remove the icon too**. That switch needs macOS 27 and BoredPills in
  the Applications folder. While it is on, macOS shows menu bar icons only for apps that run from the Applications
  folder - an app started from anywhere else loses its icon until you turn the switch off.
- It relies on undocumented behaviour of macOS 27. A system update can break it at any time.
- Apps without a bundle identifier (for example command line tools) are not covered - the pill stays while one of
  them is active.
- **Hid the menu bar icon and want it back?** Open BoredPills again from Spotlight or Finder.

## Uninstall

1. Turn **Protection Override** off in the panel - this removes the hidden list and the pill comes back.
2. Turn **Launch at login** off, quit BoredPills and delete it from `/Applications`.

If the app is already gone:

```sh
defaults delete com.apple.universalaccess APIUsageLiveActivityHiddenClients
```

(the terminal needs Full Disk Access for that command).

## Build notes

`project.yml` is only for release builds (XcodeGen + Xcode archive, Developer ID, notarization); day-to-day
building does not need Xcode.

`./build.sh` produces `build/BoredPills.app`. It signs with your first "Apple Development" identity when you have
one, so the Full Disk Access grant survives rebuilds; otherwise it signs ad-hoc and you grant access again after
each build. Set `SIGN_ID` to choose an identity.

## License

[MIT](LICENSE)

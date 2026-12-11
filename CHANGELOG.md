# Changelog
All notable changes to Comelit software on Bottles (Linux). Dates are release dates (YYYY-MM-DD); authors are listed in [AUTHORS](AUTHORS).

## [1.4.1] - 2026-12-11
### Changed
- An available update shows the installed version and the version of the update (`3.0.89 → 3.1.0.43`), in the run and in `--check`

### Fixed
- Safe Manager "zip not found": its download is no longer listed on its Comelit Pro category page; when a category page lists no zip, the program is looked for with the portal search

## [1.4.0] - 2026-12-09
### Added
- Update guard: the update windows of the programs are closed (Cancel) and their own updaters stopped, with a message to update with the script, which keeps the backup, the data and the Wine setup (`NO_UPDATE_GUARD=1` turns it off)
- VIP Manager local connections change the address of the network interface on Linux, through NetworkManager, without root, sudo or a password at each change: a connection of the user for wired interfaces, the active connection for Wi-Fi (`NO_NET_BRIDGE=1` turns it off)
- `WINE_TIMEOUT` option: a Wine step that does not end is stopped after 30 minutes (dependencies 60), showing the Windows processes that kept it open

### Fixed
- VIP Manager settings (cloud account, connections, options) lost after an update: the settings of the previous version are copied to the new one before its first start, and VIP Manager's automatic backup is refreshed; VIP Manager 2.19 and later, which lose the connection lists in their own import, load them from that backup
- Installation that could wait forever for a Windows process, as on slow PCs and virtual machines: the .NET optimization service no longer starts with every Wine session, and the waits for the end of the Wine session are limited by `WINE_TIMEOUT`

## [1.3.0] - 2026-10-26
### Added
- Program data (projects and settings) copied before every installer and put back for each file the installer replaced or removed: the Comelit packages ship their database as a file of the package and an update installs an empty one over it (`NO_DATA_GUARD=1` turns it off)

## [1.2.1] - 2026-10-26
### Fixed
- Installation of Bottles failing with `No remote refs found for 'flathub'` where Flathub was configured only for all users: the remote is looked for in the user installation, the one Bottles is installed into

## [1.2.0] - 2026-09-30
### Added
- `--desktop <0|1|WxH>` command: turns the Wine desktop window on or off, or resizes it, without a full run

### Changed
- The Wine desktop window is off by default: it showed its own background around the programs, stayed open until all of them exited and could not be maximised or made full screen. `VIRTUAL_DESKTOP=1` or `--desktop 1` turns it back on where it is needed

### Fixed
- Two frames around every window: the window manager no longer decorates the Wine windows, which the Wine theme already frames (`DECORATED=1` restores it)
- Window minimised by itself when a program finished loading: `UseTakeFocus=N` leaves the focus to the window manager instead of letting Wine minimise a window left unfocused (`TAKE_FOCUS=1` restores Wine's handling)
- Registry changes (Windows version, COM ports, Wine desktop window) could be lost: the script now waits for wineserver to write `user.reg` instead of letting the next change read the file before it is updated

## [1.1.0] - 2026-09-28
### Added
- Check at start for a new release on GitHub, with confirmation, update of all the files of the release (git fast forward in a clone, release files otherwise) and restart with the same arguments
- `--self-update` command and `NO_SELF_UPDATE`, `SELF_UPDATE` options
- Title, version, release date, authors, license and homepage printed at the start of every run

### Changed
- `--help` prints the same header: version, release date, authors and license are no longer repeated in the comment of the script

## [1.0.0] - 2026-09-28
### Added
- Installation and update of Comelit VIP Manager, Safe Manager and Simple Prog on Linux with Bottles (Flatpak)
- Shared bottle for all programs or one bottle per program
- Wine 11.0 runner with Windows 11
- Automatic installation of host tools, Flathub, Bottles, winetricks and Wine runner
- Windows dependencies with .NET Framework 4.8 verification
- Recovery of a bottle with a failed .NET installation
- Unattended installers
- Extracted files always owned and writable by the user, whatever permissions the archive stores
- Version check and download from Comelit Pro with progress and resume
- Reuse of already downloaded installers and offline mode
- Installation of specific versions: update, reinstall and downgrade with confirmation
- Return to the official release when a newer version is installed
- Full bottle backup before changes, manual backup and restore
- COM port mapping of USB/serial devices, stable across USB ports
- Applications menu entries with program icons
- Virtual desktop window for the programs
- GNOME and Cinnamon "not responding" timeout setting
- Status, update check, diagnostics and network report commands
- Overall progress and logs
- MIT license

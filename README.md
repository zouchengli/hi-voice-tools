# Hi Voice Tools

[简体中文](README.zh-Hans.md) · [繁體中文](docs/zh-Hant.md) · [日本語](docs/ja.md) · [한국어](docs/ko.md)

A native macOS toolbox for audio devices. The first tool, **Recorder Badges**, lets you configure compatible USB recording badges, compare settings across drives and restore a device-specific backup. You can try the entire workflow on two virtual drives.

## Install

Requires macOS 14 Sonoma or later. Homebrew Cask installs a prebuilt universal app for Apple silicon and Intel. You do not need a Swift toolchain to install it.

~~~sh
brew install --cask zouchengli/tap/hi-voice-tools
open -a "Hi Voice Tools"
~~~

Find **Hi Voice Tools** in Applications or Spotlight. The default installation path is `/Applications/Hi Voice Tools.app`. You can still run `hi-voice-tools`, `hi-voice-tools --path` and `hi-voice-tools --version`.

**First launch** — The app is ad-hoc signed and has not been notarized by Apple. macOS may ask you to confirm the source. See [Apple’s guidance](https://support.apple.com/102445) or [build from source](#build-and-contribute). Intel is included in the binary but has not been tested on hardware.

### Upgrade an installed Cask

Wait for device writes to finish and quit Hi Voice Tools. The upgrade keeps local presets and backups.

~~~sh
brew update
brew upgrade --cask zouchengli/tap/hi-voice-tools
hi-voice-tools --version
~~~

The [1.1.0 release](https://github.com/zouchengli/hi-voice-tools/releases/tag/v1.1.0) includes six mic trials, a local recording browser and inline Wi-Fi and upload controls.

### Moving from the 1.0.0 or 1.0.1 formula

Quit the app after any pending writes finish. If `brew list --formula --versions hi-voice-tools` lists the old formula, run these commands once. They free the old launcher name and preserve your presets and backups.

~~~sh
brew uninstall --formula hi-voice-tools
brew install --cask zouchengli/tap/hi-voice-tools
~~~

Remove any old Finder alias you created for the formula and reopen the app from Applications. Use `brew upgrade --cask hi-voice-tools` to update or `brew uninstall --cask hi-voice-tools` to remove the app. Both leave local presets and backups in place.

## Language

The app follows your preferred language. Use the globe menu to select English, Simplified Chinese, Traditional Chinese, Japanese or Korean. The system owns the macOS menus and permission prompts.

## First run

1. Choose **Start demo** on the home screen. Select both virtual badges.
2. Under **Load preset**, choose **Local test**. This changes only the clip length, audio format, sample rate and auto-upload frequency. It does not erase saved Wi-Fi credentials.
3. Choose **Review changes**, inspect both devices and confirm. Only the demo drives change. Select one to try **Restore**.
4. Exit the demo to discard its temporary data. Use fictitious credentials in demo mode.

## Physical badges

This independent project supports the tested AIREC-style configuration format. There is no vendor affiliation or universal hardware guarantee. Devices must mount as local external drives with a compatible UTF-8 SET.txt, an SN.txt identifier and a RECORD directory.

- Stop recording and uploading. Use a USB data cable. Open the tool, select one badge, and back it up before starting a batch.
- Edit clip length, format, sample rate, mic gain, noise reduction, AGC, LED interval and auto-upload. Optionally set up to three Wi-Fi networks and an upload URL. Blank fields keep each device's existing values. A zero may change a setting.
- Check the preview and confirm only the intended devices. The app backs up each configuration, writes SET.txt and reads it back. If one device fails, earlier writes are not rolled back.
- Eject in Finder before disconnecting. Make a test recording while disconnected, then reconnect to verify the firmware applied your settings. A successful read-back only verifies the file.
- Restoring replaces the complete settings file, including fields that the app cannot edit. Never reuse backups across devices with duplicated IDs.

## New in 1.1.0

- The info button reveals the device SN. The six-character badge code is a short hint. Backups use the full SN digest. Confirm volume renaming separately to use HV- and the first eight digest characters. The label may collide. Check it after reconnecting.
- Network names show the SSIDs saved on the selected badges. Matching names appear once. Different names show a mixed placeholder. Change a network by entering a new name and password, or update just the password for the displayed name. Undo restores that row.
- Select one badge and click the eye to reveal the password in the same field. Use the arrows inside the field to check longer passwords one section at a time. Click the eye again to hide the password or click the visible text to resume masked editing. Changing the network name hides the old password. When you enter a new password, the eye shows only the new value. Only one Wi-Fi password can be visible at a time. It hides after 30 seconds or when you switch windows, badges or tabs. Viewing a password leaves the draft and clipboard unchanged.
- Click the masked upload URL to replace it. To edit the existing address, click the eye and then the visible URL. Clearing the field or undoing the change keeps the saved URL. The address hides after 30 seconds of inactivity or when you switch windows. The copy icon always copies the complete address, including any pending edits. Hiding it leaves the clipboard unchanged.
- Identical upload URLs share one field. If they differ, review each badge separately and use the top field for a common replacement. The write preview lets you check or copy both versions. The two demo badges use the same host with different paths.
- Select one badge to browse RECORD, search by name or date, sort by time, file name or size and play locally. Device timestamps come from the file name. An asterisk flags the modification time fallback. Playback uses system codecs or the badge’s mono Microsoft ADPCM WAV format, with a 96 MiB input and conversion limit. Try the sample tones on a demo drive.
- Quick setup merges four fields into the draft and preserves network settings. All four use 16 kHz PCM WAV. Local test uses 1 minute with automatic upload off. Per clip uses 1 minute and uploads each file. Batch upload uses 2 minutes and uploads every two files. Long local clips uses 10 minutes with automatic upload off. Review before writing.

### Mic trials

The six mic presets set gain, noise reduction and AGC together. In that order the values are A (3/1/0), B (2/1/0), C (4/1/0), D (3/0/0), E (3/2/0) and F (3/1/1). Each of B through F changes one setting relative to A. The device badge indicates saved settings and a check mark indicates a pending draft. The undo button clears only these three draft fields. Quick setup and mic trials can be applied in either order.

Back up the original settings, keep a fixed microphone position and repeat the same dialogue at the same distance and volume. Keep the format, sample rate and upload cadence constant. Confirm the destination before testing uploads. Record which letter belongs to each clip. Evaluate these settings on the actual hardware and restore your original settings when finished.

## Privacy

The app reads settings and device IDs. It lists recording metadata on demand and reads audio for local playback only when you select a clip. There is no cloud account, analytics or upload service. The badge itself can transmit pre-existing recordings when it connects. Verify the destination and recording permissions before enabling networking. The device's SET.txt may contain plain-text credentials. Never share raw files or screenshots of live credentials.

Presets exclude network fields unless opted in. The local vault uses CryptoKit AES-GCM with a key in the same private directory under ~/Library/Application Support/HiVoiceTools. Upgrades from the original prototype can continue using the BadgeDesk vault in place. Other software running as the same macOS user may access that key. Keep the folder and key together.

## Build and contribute

For a local build, use Xcode or Command Line Tools with Swift 5.9 or later and the macOS 14 SDK or later.

~~~sh
./test.sh
./build.sh
open "Build/Hi Voice Tools.app"
~~~

The build uses the active Apple developer tools and creates an ad-hoc signed local app. It is not notarized. The normal tests use only temporary drives. An optional `./test.sh --inspect` also scans attached compatible badges read-only. In a macOS desktop session, add `--clipboard` to test URL copying on a private temporary pasteboard. This leaves the general clipboard untouched.

To package a release, commit the version in `Info.plist` and run `./package.sh`. It builds from the current Git commit, runs the tests, verifies the signature and both architectures after extraction, then prints the ZIP file's SHA-256 checksum. Publish that ZIP with the matching GitHub release and update the [tap](https://github.com/zouchengli/homebrew-tap).

Keep each new tool in its own Sources subdirectory, add its destination to Toolbox.swift and include its files in build.sh. Add translations to all five Resources/*.lproj directories. Run the tests before submitting changes. For bug reports use synthetic configurations only.

[MIT license](LICENSE)

The app icon is built from BuildIcon.swift. Run ./regenerate-icon.sh in a development checkout to update the bundled icon. Normal builds use the included icon so Apple’s image conversion tools do not have to run inside a package manager sandbox.

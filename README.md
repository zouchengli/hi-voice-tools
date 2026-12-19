# Hi Voice Tools

[简体中文](README.zh-Hans.md) · [繁體中文](docs/zh-Hant.md) · [日本語](docs/ja.md) · [한국어](docs/ko.md)

A native macOS toolbox for audio devices. The first tool, **Recorder Badges**, lets you configure compatible USB recording badges, compare settings across drives and restore a device-specific backup. You can try the entire workflow on two virtual drives.

## Install

Use macOS 14 or later with a Swift 5.9+ macOS toolchain and SDK. Tested on Apple silicon. The build also targets Intel when run on an Intel Mac, which has not been tested.

~~~sh
brew install zouchengli/tap/hi-voice-tools
hi-voice-tools
~~~

Homebrew builds the app from source on your Mac and installs a launcher in its bin directory. Run `hi-voice-tools --path` to locate the app bundle. Drag the running app's icon into the Dock to keep it there. Run `brew upgrade hi-voice-tools` to upgrade. Uninstall with `brew uninstall hi-voice-tools`. Local presets and backups are kept.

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
- Eject in Finder before disconnecting. Reconnect and make a test recording to verify the firmware actually applied your settings. A successful read-back only verifies the file.
- Restoring replaces the complete settings file, including fields that the app cannot edit. Never reuse backups across devices with duplicated IDs.

## Privacy

Hi Voice Tools reads configuration and device identifiers, not audio contents. There is no cloud account, analytics or upload service. The badge itself can transmit pre-existing recordings when it connects. Verify the destination and recording permissions before enabling networking. The device's SET.txt may contain plain-text credentials. Never share raw files or screenshots of live credentials.

Presets exclude network fields unless opted in. The local vault uses CryptoKit AES-GCM with a key in the same private directory under ~/Library/Application Support/HiVoiceTools. Upgrades from the original prototype can continue using the BadgeDesk vault in place. Other software running as the same macOS user may access that key. Keep the folder and key together.

## Build and contribute

~~~sh
./test.sh
./build.sh
open "Build/Hi Voice Tools.app"
~~~

The build uses the active Apple developer tools and creates an ad-hoc signed local app. It is not notarized. The normal tests use only temporary drives. An optional `./test.sh --inspect` also scans attached compatible badges read-only.

Keep each new tool in its own Sources subdirectory, add its destination to Toolbox.swift and include its files in build.sh. Add translations to all five Resources/*.lproj directories. Run the tests before submitting changes. For bug reports use synthetic configurations only.

[MIT license](LICENSE)

The app icon is built from BuildIcon.swift. Run ./regenerate-icon.sh in a development checkout to update the bundled icon. Normal builds use the included icon so Apple’s image conversion tools do not have to run inside a package manager sandbox.

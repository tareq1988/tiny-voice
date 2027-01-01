# Developing TinyVoice

How to build the app and find your way around the code. For what the app does, see the
[README](README.md).

## How it works

iOS keyboards may not use the microphone. The app holds a microphone session in
the background and transcribes; the keyboard sends start/stop and types the text.
They talk through an App Group (`Shared/Bridge.swift`).

Speech is recognized by [tinyasr](https://github.com/dkaraush/tinyasr), with one model for
Bangla and one for English.

| Folder | What is in it |
|---|---|
| `App` | The app: microphone, recognizer, main page, text replacements, word counts |
| `Keyboard` | The keyboard extension |
| `Shared` | Code used by both, such as the key layouts |
| `UITests` | Tests that use the app and the keyboard as a person would |
| `Tools` | `main.swift` measures accuracy and speed on a Mac with the app's own recognizer |
| `Models`, `Vendor` | Third-party files, see below |

## Build

You need a Mac with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

The engine is built with Rust, kept inside the project in `.toolchain/`, which is not in
Git. Install it once in a fresh clone:

    export RUSTUP_HOME="$PWD/.toolchain/rustup" CARGO_HOME="$PWD/.toolchain/cargo"
    curl -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path --profile minimal \
      -t aarch64-apple-ios -t aarch64-apple-ios-sim

Then build:

    ./build-engine.sh        # first time, and after changing Vendor/tinyasr
    xcodegen generate
    open TinyVoice.xcodeproj

Select your iPhone and press Run.

To use your own Apple developer account, change the team and the bundle IDs in
`project.yml`, and the App Group and URL scheme in `Shared/Bridge.swift`.

## Test

The tests speak a recorded clip instead of using the microphone. Set
`TEST_RUNNER_TINYVOICE_TEST_WAV` to the path of a 16 kHz mono Bangla recording, then run
the `TinyVoice` scheme's tests on a simulator. `testDictation` checks for a word from its
own clip and turns the keyboard on for the other tests, so run it first.

## Third-party files

- `Vendor/tinyasr`: source at commit c2e03f2 (Apache-2.0), with one change: `src/file.rs`
  uses a more sensitive speech detector, so quiet words are not missed.
- `Models`: `bn`, `en-ru-uk` and `silero_vad` from
  [TelegramMessenger/TinyASR](https://huggingface.co/TelegramMessenger/TinyASR), uncompressed.

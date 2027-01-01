# TinyVoice

Offline voice keyboard for iPhone: Bangla and English, using
[tinyasr](https://github.com/dkaraush/tinyasr) (Apache-2.0).

iOS keyboards may not use the microphone. The app holds a microphone session in
the background and transcribes; the keyboard sends start/stop and types the text.
They talk through an App Group (`Shared/Bridge.swift`).

## Build

    ./build-engine.sh        # first time, and after changing Vendor/tinyasr
    xcodegen generate
    open TinyVoice.xcodeproj

Select your iPhone and press Run. The engine is built with Rust, kept
inside the project in `.toolchain/`, which is not in Git. To install it in a fresh clone:

    export RUSTUP_HOME="$PWD/.toolchain/rustup" CARGO_HOME="$PWD/.toolchain/cargo"
    curl -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path --profile minimal \
      -t aarch64-apple-ios -t aarch64-apple-ios-sim

To use other bundle IDs, change them in `project.yml` and `Shared/Bridge.swift`.

`Tools/main.swift` measures accuracy and speed on a Mac with the app's own recognizer.

## Third-party files

- `Vendor/tinyasr`: source at commit c2e03f2 (Apache-2.0), with one change: `src/file.rs`
  uses a more sensitive speech detector, so quiet words are not missed.
- `Models`: `bn`, `en-ru-uk` and `silero_vad` from
  [TelegramMessenger/TinyASR](https://huggingface.co/TelegramMessenger/TinyASR), uncompressed.

## License

TinyVoice is licensed under the [Apache License 2.0](LICENSE). The third-party files
above keep their own licenses: tinyasr and its models are Apache-2.0, and Silero VAD is
[MIT](App/Licenses/silero-mit.txt).

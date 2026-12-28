# <a href="https://github.com/mdrzn/voicebar/releases"><img align="right" height="20" src="https://img.shields.io/github/downloads/mdrzn/voicebar/total?color=2ea44f" alt="Release downloads"></a> <a href="README.it.md" title="Italiano"><img align="right" width="22" height="22" src="https://github.githubassets.com/images/icons/emoji/unicode/1f1ee-1f1f9.png?v8" alt="IT"></a><a href="README.md" title="English"><img align="right" width="22" height="22" src="https://github.githubassets.com/images/icons/emoji/unicode/1f1ec-1f1e7.png?v8" alt="EN"></a>&nbsp; VoiceBar

Hear when Codex or Claude Code finishes while you work in another window. VoiceBar lives in your Mac menu bar and can read new replies aloud, briefly lowering your music while it speaks.

[**Download VoiceBar for macOS**](https://github.com/mdrzn/voicebar/releases/latest/download/VoiceBar.zip) · [Releases](https://github.com/mdrzn/voicebar/releases) · [Optional voices](#optional-voices)

<img src="docs/panel.png" alt="VoiceBar with local sources, playback speed and audio ducking" width="346"> <img src="docs/models.png" alt="Phonon model manager" width="346">

## Start in a minute

1. On macOS 14 Sonoma or later, unzip the download, move VoiceBar to Applications and open it. The universal build supports Apple silicon and Intel. No Python or developer tools are required for the default voice.
2. The app is ad hoc signed and isn't notarized by Apple. If macOS cannot verify the developer, check that you downloaded the official release and verify its SHA-256. If you trust it, open **System Settings → Privacy & Security → Open Anyway**, then confirm. [Apple's instructions](https://support.apple.com/en-us/102445)
3. Click the waveform icon in the menu bar. Enable either or both assistants, test the voice with ▶ and choose **Start listening**. Send a new prompt in a local CLI session.

**Alerts** announces the assistant and event. **Read replies** speaks the cleaned final response. Use ⌥⌘J to stop playback and clear the queue when the shortcut is available. Locking your screen stops playback and clears the last reply. The panel follows your Mac language for Italian and English.

Other audio fades down and back over 150 ms each way. This uses an undocumented Core Audio function when available and may depend on the device and macOS version. VoiceBar never changes the hardware volume.

## Optional voices

VoiceBar starts with the local macOS voice. No account or additional download is needed for this option.

### Phonon

Click **Voice models** to choose a language. The app includes the [ptts 0.9.0 runtime](https://github.com/gradium-ai/xn-ptts/releases/tag/v0.9.0). Model files are optional and downloaded separately.

| Model | Languages | Download | License |
| --- | --- | --- | --- |
| [Phonon 40M Italian](https://huggingface.co/gradium/phonon-40m-it) | Italian | 75.2 MB | [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) |
| [Phonon 40M Multilingual](https://huggingface.co/gradium/phonon-40m-multilingual) | English, French, German, Spanish, Portuguese | 75.2 MB shared | [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/) |

1. Open the model link in the panel, sign in to Hugging Face and accept its access conditions. Respect Gradium's noncommercial restrictions.
2. Create a [read token](https://huggingface.co/settings/tokens) with access to the selected gated repository. Paste it in the secure field and click **Download and use**. VoiceBar only uses the token for that download and does not save it in preferences or Keychain.
3. VoiceBar downloads the pinned Q8 weights, tokenizer files, default voice and configuration, then verifies each file before activation. Press ▶ to hear a test. Synthesis runs locally. The language selection changes the voice and alert phrases. It does not translate assistant replies.
4. To switch languages, reopen **Voice models** and choose **Use voice** for installed packs. The trash button removes the entire shared pack after confirmation. Removing the active pack restores the macOS voice.

Managed files live in `~/Library/Application Support/io.github.mdrzn.VoiceBar/Models`. For manual installation, select Phonon, import a local folder with `config.json`, `tokenizer.json`, `tokenizer.model`, `default-voice.safetensors` and `model.q8.gguf`, then choose the matching language. Imported folders stay under your control.

### External engines

- **Kokoro / Custom** accepts a local executable. It gets one UTF-8 phrase on standard input and an absolute output WAV path as its only argument. Exit with zero after closing the WAV. The [Italian Kokoro example](examples/kokoro-it) expects a sibling Python environment named `.venv` and both local model files described in the [kokoro-onnx Italian setup](https://github.com/thewh1teagle/kokoro-onnx/blob/main/examples/italian.py). Make the script executable and select it in VoiceBar. This experimental adapter starts a process per phrase.

## Privacy and limitations

VoiceBar watches new entries in enabled local session logs under `~/.codex/sessions` and `~/.claude/projects` after you start listening. It skips existing history at launch. Log formats and event coverage vary across CLI versions. An alert means a turn ended or a supported input, permission or error event occurred. It doesn't guarantee a whole project succeeded.

Text cleanup is best effort. Sensitive content can be spoken in full reply mode. Use Alerts in shared spaces. The playback queue and last reply are held in memory. Temporary audio files are removed after synthesis and leftover audio is cleared on startup. The Phonon CLI receives spoken text as a process argument, potentially visible to local process inspection. Only choose trusted programs. An external program can access text and use the network independently.

Sparkle checks GitHub for updates daily. Both the update feed and ZIP are signed. Automatic restarts wait for at least 30 seconds of user inactivity with the panel closed and playback idle. Change these options in Settings.

## Build

With Apple Command Line Tools installed, run `./build.sh` or `./build.sh --universal`. The script fetches checksum-pinned Sparkle and ptts releases. For a fork, replace the bundle identifier, update feed and signing key before distributing builds. The maintainer script `./prepare-release.sh` runs tests and packages the committed source using a signing key held in Keychain.

## License

[GNU AGPL version 3 only](LICENSE) for VoiceBar. [Sparkle](https://github.com/sparkle-project/Sparkle) retains its own license, included in the app. The included ptts executable is available under MIT or Apache-2.0. Model weights and voices are distributed separately under their respective terms.

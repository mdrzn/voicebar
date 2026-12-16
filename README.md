# VoiceBar

Hear when Codex or Claude Code finishes while you work in another window. VoiceBar lives in your Mac menu bar and can read new replies aloud, briefly lowering your music while it speaks.

[**Download VoiceBar for macOS**](https://github.com/mdrzn/voicebar/releases/latest/download/VoiceBar.zip) · [Releases](https://github.com/mdrzn/voicebar/releases) · [Optional voices](#optional-voices)

<img src="docs/panel.png" alt="VoiceBar with local sources, playback speed and audio ducking" width="358">

## Start in a minute

1. On macOS 14 Sonoma or later, unzip the download, move VoiceBar to Applications and open it. The universal build supports Apple silicon and Intel. No Python or developer tools are required for the default voice.
2. The app is ad hoc signed and isn't notarized by Apple. If macOS cannot verify the developer, check that you downloaded the official release and verify its SHA-256. If you trust it, open **System Settings → Privacy & Security → Open Anyway**, then confirm. [Apple's instructions](https://support.apple.com/en-us/102445)
3. Click the waveform icon in the menu bar. Enable either or both assistants, test the voice with ▶ and choose **Start listening**. Send a new prompt in a local CLI session.

**Alerts** announces the assistant and event. **Read replies** speaks the cleaned final response. Use ⌥⌘J to stop playback and clear the queue when the shortcut is available. Locking your screen stops playback and clears the last reply. The panel follows your Mac language for Italian and English.

Other audio fades down and back over 150 ms each way. This uses an undocumented Core Audio function when available and may depend on the device and macOS version. VoiceBar never changes the hardware volume.

## Optional voices

The default engine uses the local macOS system voice. No hosted API, account or model download is required by VoiceBar. VoiceBar does not install additional models for you.

- **Phonon · IT** opens the [Gradium Italian checkpoint](https://huggingface.co/gradium/phonon-40m-it/tree/main) through the link under the voice picker. Accept Gradium's terms on Hugging Face and obtain the files yourself. Select the [ptts executable](https://github.com/gradium-ai/xn-ptts/releases/tag/v0.9.0) and a local folder with `config.json`, `tokenizer.json`, `tokenizer.model`, `default-voice.safetensors` and `model.q8.gguf`. Keep the exact filenames. Gradium distributes this model under [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). Respect its noncommercial restriction.
- **Kokoro / Custom** accepts a local executable. It gets one UTF-8 phrase on standard input and an absolute output WAV path as its only argument. Exit with zero after closing the WAV. The [Italian Kokoro example](examples/kokoro-it) expects a sibling Python environment named `.venv` and both local model files described in the [kokoro-onnx Italian setup](https://github.com/thewh1teagle/kokoro-onnx/blob/main/examples/italian.py). Make the script executable and select it in VoiceBar. This experimental adapter starts a process per phrase.

## Privacy and limitations

VoiceBar watches new entries in enabled local session logs under `~/.codex/sessions` and `~/.claude/projects` after you start listening. It skips existing history at launch. Log formats and event coverage vary across CLI versions. An alert means a turn ended or a supported input, permission or error event occurred. It doesn't guarantee a whole project succeeded.

Text cleanup is best effort. Sensitive content can be spoken in full reply mode. Use Alerts in shared spaces. The playback queue and last reply are held in memory. Temporary audio files are removed after synthesis and leftover audio is cleared on startup. The Phonon CLI receives spoken text as a process argument, potentially visible to local process inspection. Only choose trusted programs. An external program can access text and use the network independently.

Sparkle checks GitHub for updates daily. Both the update feed and ZIP are signed. Automatic restarts wait for at least 30 seconds of user inactivity with the panel closed and playback idle. Change these options in Settings.

## Build

With Apple Command Line Tools installed, run `./build.sh` or `./build.sh --universal`. The script fetches a checksum-pinned Sparkle SDK. For a fork, replace the bundle identifier, update feed and signing key before distributing builds. The maintainer script `./prepare-release.sh` runs tests and packages the committed source using a signing key held in Keychain.

## License

[GNU AGPL version 3 only](LICENSE) for VoiceBar. [Sparkle](https://github.com/sparkle-project/Sparkle) retains its own license, included in the app. Third-party voice engines, model weights and voices are distributed separately under their respective terms.

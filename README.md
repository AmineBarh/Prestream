# Prestream

An interview copilot for Mac. A black prompter grows out of your MacBook's notch, follows your voice, listens to the interviewer and shows a short answer built from **your own** CV, cover letter, job description and STAR stories.

Everything runs on your Mac: speech recognition, the local language model and your documents. Nothing is sent to a server.

Made by **Mohamed Amine Barhoumi** ([@AmineBarh](https://github.com/AmineBarh)). Open source under the [Apache License 2.0](LICENSE).

## Install the app

```bash
brew tap AmineBarh/prestream https://github.com/AmineBarh/Prestream
brew trust AmineBarh/prestream
brew install --cask prestream
```

Or download the zip from the [latest release](https://github.com/AmineBarh/Prestream/releases/latest), unzip it and drag Prestream to Applications. Prestream is not notarized by Apple yet: the first time, right-click it and choose Open.

You also need [Ollama](https://ollama.com) and a model:

```bash
ollama pull qwen3:8b
```

Requirements: Apple silicon, macOS 15 or later. 16 GB of memory is recommended.

## How it works

1. It hears the call audio and your microphone.
2. You send the question: after a silence you set, with a hand on your face, or with a word you choose. Command K always sends.
3. A local model (qwen3:8b through Ollama) writes a short answer from your documents and the notch shows it, read word by word.

It is not RAG: the model reads your whole documents. For "tell me about a time..." questions it picks the STAR story whose topics match the question. It is told never to invent facts or numbers that are not in your documents.

### Your STAR stories file

```markdown
## Story 1: Something went wrong
Where and when: my internship, last year.
Situation: the nightly report took 3 hours.
Task: make it finish before the morning.
Actions: I profiled each step and fixed one slow join.
Result: 40 minutes, and no late reports.
Good for questions about: a problem, a deadline
```

## Build from source

You need Xcode 26 or later.

```bash
git clone https://github.com/AmineBarh/Prestream.git
cd Prestream
open Prestream.xcodeproj
```

Choose the **Prestream** scheme and run. To build, sign and install a Release copy, use `Tools/install.sh`. It signs with a local certificate named "Prestream Local Signing" if you have one, so macOS keeps your microphone, speech and camera permissions between builds.

| Folder | What is in it |
|---|---|
| `Prestream/Answers` | the prompt, the Ollama client, document reading, interview memory |
| `Prestream/Live` | the live session, audio, speech, the notch, the face-touch detector |
| `Prestream/Home`, `Prestream/Settings` | the windows |
| `Tools` | the icon generator and the install script |

## Contributing

Ideas, bug reports and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first. The most useful reports are questions that Prestream answered badly: say the question, what it said, and what was wrong.

## License

Prestream is licensed under the [Apache License 2.0](LICENSE). If you share a copy or a changed version, you must keep the [LICENSE](LICENSE), the [NOTICE](NOTICE) file and the copyright notices, and say what you changed (section 4 of the license). The names "Prestream" and "Mohamed Amine Barhoumi" may not be used to suggest that a changed version comes from, or is endorsed by, the original author. Third-party notices are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Prestream is a preparation and practice tool. Some interviews do not allow AI help: follow the rules of yours.

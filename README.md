<p align="center">
  <img alt="prestream-hero" src="https://github.com/user-attachments/assets/cf460d45-2f2e-4356-9f4c-ff3b47cf93db" width="100%" alt="Prestream: your interview copilot in the Mac notch. macOS 15+, Apple silicon, 100% local.">
</p>

<p align="center">
  <a href="https://github.com/AmineBarh/Prestream/releases/latest"><img src="https://img.shields.io/github/v/release/AmineBarh/Prestream?style=flat-square&color=0a84ff&labelColor=111418" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-15%2B-0a84ff?style=flat-square&labelColor=111418&logo=apple&logoColor=white" alt="macOS 15 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon-ready-0a84ff?style=flat-square&labelColor=111418" alt="Apple silicon">
  <img src="https://img.shields.io/badge/runs-100%25%20locally-0a84ff?style=flat-square&labelColor=111418" alt="Runs 100% locally">
  <img src="https://img.shields.io/badge/Homebrew-cask-0a84ff?style=flat-square&labelColor=111418&logo=homebrew&logoColor=white" alt="Homebrew cask">
  <img src="https://img.shields.io/github/downloads/AmineBarh/Prestream/total?style=flat-square&color=0a84ff&labelColor=111418" alt="Downloads">
</p>
<p align="center">
  <a align="center" href="https://www.producthunt.com/products/prestream?embed=true&amp;utm_source=badge-featured&amp;utm_medium=badge&amp;utm_campaign=badge-prestream" target="_blank" rel="noopener noreferrer"><img alt="Prestream - Interview answers in your Mac's notch, 100% local | Product Hunt" width="250" height="54" src="https://api.producthunt.com/widgets/embed-image/v1/featured.svg?post_id=1346205&amp;theme=dark&amp;t=1796658200438"></a>
</p>

<p align="center">
  <b>A black prompter grows out of your MacBook's notch.</b><br>
  It listens to the interviewer and shows a short answer built from <b>your</b> CV, cover letter and the job description.<br>
  Everything runs on your Mac, and the notch is hidden from screen sharing and recordings.<br>
  Open source under the <a href="LICENSE">Apache License 2.0</a>. Made by <b>Mohamed Amine Barhoumi</b>.
</p>

<p align="center">
  <a href="#install">Install</a> &middot;
  <a href="#set-it-up-5-minutes">Set it up</a> &middot;
  <a href="#your-star-stories">STAR stories</a> &middot;
  <a href="#privacy">Privacy</a> &middot;
  <a href="#build-from-source">Build from source</a> &middot;
  <a href="#contributing">Contributing</a>
</p>

## How it works

<p align="center">
  <img alt="flow" src="https://github.com/user-attachments/assets/84d8121e-8d45-4edc-9966-b6d033c9e415" width="100%" alt="Three steps: they ask and Prestream listens; you send the question; the answer appears in the notch.">
</p>

## Send a question your way

You choose one in the app.

<p align="center">
  <img alt="send" src="https://github.com/user-attachments/assets/dae250c3-067b-49b0-8073-788c74bc9d1f" width="100%" alt="Three ways to send a question: stop talking, touch your face, or say a word.">
</p>

The camera for "touch your face" is analysed on your Mac, and no image is saved.

## What you get

- **Notch prompter** that follows your voice word by word, and scrolls back if you lose your place.
- **Hears the call and you**: the interviewer through the call audio, and you through the microphone.
- **Answers from your documents**: CV, cover letter, anything you add, plus the **job description** (PDF, file or pasted text) so answers fit the role.
- **STAR method**: for situation questions it tells one of your prepared stories (Situation, Task, Action, Result).
- **Remembers the interview**: every question and answer is kept, so follow-ups build on what you already said. "Start a Fresh Interview" clears it.
- **English and French.**

## Requirements

- A Mac with Apple silicon, **macOS 15 or later**. A MacBook with a notch looks best.
- [Ollama](https://ollama.com) with a model. 16 GB of memory is recommended for the default model.

## Install

### With Homebrew

Newer versions of Homebrew ask you to trust a third-party tap first (`brew trust`). If your Homebrew doesn't know that command, skip that line.

```bash
brew tap AmineBarh/prestream https://github.com/AmineBarh/Prestream
brew trust AmineBarh/prestream
brew install --cask prestream
```

### Or download

1. Open the [latest release](https://github.com/AmineBarh/Prestream/releases/latest) and download `Prestream-x.y.z.zip`.
2. Unzip it and drag **Prestream** to your **Applications** folder.
3. The first time, **right-click Prestream → Open → Open**. Prestream is not notarized by Apple, so a normal double-click is blocked.
   If macOS says the app is damaged, run this once, then open it again:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Prestream.app
   ```

## Set it up (5 minutes)

1. **Install the model.** Install Ollama, then in Terminal:

   ```bash
   ollama pull qwen3:8b
   ```

   Keep Ollama running while you use Prestream.
2. **Open Prestream** and allow what it asks for: microphone, speech recognition, call audio, and the camera only if you choose the "touch your face" method. Choose **Always Allow** so it doesn't ask again.
3. **Add your documents** under *Answers → Add Documents…*: your CV (a file with "CV" in its name is read first), your cover letter, your STAR stories.
4. **Add the job description** under *Job description*: paste the text or add the file.
5. **Pick how to send a question** under *Send when*.
6. Write your intro under *Reading*, then press **Start**.

## Your STAR stories

Create a text file like this, with one `## Story` block per story, and add it under *Answers*. The "Good for" line tells Prestream which questions the story answers. Delete blocks you don't want. Lines that still say "(to fill)" are ignored.

```markdown
## Story 1: A technical challenge I overcame
Where and when: ...
Situation: ...
Task: ...
Actions: ...
Result: ...
What I learned: ...
Good for questions about: a challenge, a hard problem, a deadline
```

Use true stories with numbers you can defend. Prestream only tells what is in your documents.

## Privacy

Audio, video, documents and answers stay on your Mac. The interview history is saved in
`~/Library/Application Support/Prestream/`. Quit and choose *Start a Fresh Interview* to clear it.

## Use it fairly

Some interviews, exams and companies don't allow AI help. You are responsible for following their rules.

## Uninstall

```bash
brew uninstall --zap --cask prestream
```

## Build from source

Prestream is open source, so you can build it yourself. You need Xcode 26 or later.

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

It is not RAG: the model reads your whole documents, and for "tell me about a time..." questions it picks the STAR story whose topics match. It is told never to invent facts or numbers that are not in your documents.

## Contributing

Ideas, bug reports and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first. The most useful reports are questions that Prestream answered badly: say the question, what it said, and what was wrong. Please use made-up details, not a real CV.

## License

Prestream is licensed under the [Apache License 2.0](LICENSE). If you share a copy or a changed version, you must keep the [LICENSE](LICENSE), the [NOTICE](NOTICE) file and the copyright notices, and say what you changed (section 4 of the license). The names "Prestream" and "Mohamed Amine Barhoumi" may not be used to suggest that a changed version comes from, or is endorsed by, the original author. Third-party notices are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

# Prestream

An interview copilot for Mac. A black prompter grows out of your MacBook's notch,
reads your intro with you, then listens to the interviewer and shows a short
answer built from **your** CV, cover letter and the job description.

Everything runs on your Mac: speech recognition, the language model and your
documents. Nothing is sent to a server. The notch is hidden from screen sharing
and recordings in Zoom, Teams and Meet.

![Prestream shows your answer in a notch under the camera](<img width="1600" height="900" alt="hero" src="https://github.com/user-attachments/assets/7bf14c27-eba6-41cc-870f-e128dfc5ae0a" />

)

![How it works: they ask, you send it, the answer appears](<img width="1600" height="620" alt="image" src="https://github.com/user-attachments/assets/53a20417-0e42-4d0e-873d-d762476bcea5" />
)

## Features

- **Notch prompter** that follows your voice word by word, and scrolls back if you lose your place.
- **Hears the call and you**: the interviewer through the call audio, and you through the microphone.
- **Answers from your documents**: CV, cover letter, anything you add, plus the **job description** (PDF, file or pasted text) so answers fit the role.
- **STAR method**: for situation questions it tells one of your prepared stories (Situation, Task, Action, Result). A template is below.
- **Remembers the interview**: every question and answer is kept, so follow-ups build on what you already said. "Start a Fresh Interview" clears it.
- **Three ways to send a question**, you choose in the app:
  - **Stop talking**: the answer starts after a short silence (you set how long).
  - **Touch your face**: hold a hand on your chin, mouth, cheek or ear for half a second. The camera is analysed on your Mac, and no image is saved.
  - **Say a word**: a word of your choice.
- Works in English and French.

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

## License

Free to download and use. The source code is not published. See [LICENSE](LICENSE).

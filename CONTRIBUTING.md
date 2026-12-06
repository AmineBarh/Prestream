# Contributing to Prestream

Thank you for helping. Prestream is made by Mohamed Amine Barhoumi and licensed under the Apache License 2.0.

## Ways to help

- **Report a bad answer.** Open an issue with the question, the answer Prestream gave, and which fact was wrong. Do not paste a real CV: use made-up details.
- **Report a bug.** Say your macOS version, your Mac, the send method you use, and what you expected.
- **Suggest an idea.** Open an issue first, so we can agree before you write code.
- **Send a pull request.** Keep it small and focused on one change.

## Pull requests

1. Fork the repository and make a branch.
2. Build and run the app in Xcode (see the README). Check that it still builds with no new warnings.
3. Every Swift file keeps its header (copyright, SPDX line and "See LICENSE and NOTICE"). A new file gets the same header. A check in the pull request fails if one is missing.
4. Do not remove or change the copyright notices, the `LICENSE`, the `NOTICE` file or `Authorship.swift`.
5. Do not add personal data, paths from your Mac, keys or tokens.
6. Say in the pull request what you changed and how you tested it.

## Your contribution and the license

By sending a pull request you agree that your contribution is licensed under the Apache License 2.0, the same as the project (section 5 of the license). You keep the copyright on what you write.

## Rules of the project

- Answers must come only from the user's own documents. Never make the model invent facts.
- Everything stays on the user's Mac: no network calls except to the local Ollama server.
- Be kind. Disagree with ideas, not people.

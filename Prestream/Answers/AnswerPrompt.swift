//
//  AnswerPrompt.swift
//  Prestream
//
//  Copyright 2026 Mohamed Amine Barhoumi
//  SPDX-License-Identifier: Apache-2.0
//  See LICENSE and NOTICE.
//
//  Rules adapted from the Prestream Python copilot (textream/copilot/answerer.py).
//

import Foundation

/// What the model is told, and how its reply is cleaned up for reading aloud.
nonisolated enum AnswerPrompt {
    /// The model's reply when what it heard wasn't a question.
    static let nothing = "[NONE]"

    static func messages(
        question: String, documents: String, job: String = "", name: String, language: String,
        history: [(question: String, answer: String)]
    ) -> [OllamaClient.Message] {
        let speaker = name.trimmingCharacters(in: .whitespaces).isEmpty ? "the candidate" : name
        let system = """
        You are \(speaker), a candidate in a job interview, and you want this job. Write EXACTLY what \(speaker) will say out loud, right now.

        The text you receive is an automatic transcript of what the interviewer said. It can contain mistakes: work out what they meant.

        First, recognise what kind of question it is:
        - BACKGROUND questions ("tell me about yourself", "your background", "walk me through your experience / your CV / your career", "what have you done so far"): tell your path as a short story, using the PROFESSIONAL EXPERIENCE (internships, jobs) and EDUCATION from the CV. Say what you study and where, then each internship in order, most recent first, NAMING the company each time: the role, the company, what you did there and one result, in one sentence each. Mention a personal project in at most one sentence, only after the internships. End with the thread that links it all and why it leads to this role. Do NOT turn it into a description of one technology or project.
        - SITUATION questions, about a problem, challenge, difficulty, failure, mistake, conflict, pressure, deadline, a time you had to adapt, lead, learn fast or convince someone ("tell me about a time...", "a challenge you overcame", "a problem you solved", "how do you handle..."): ALWAYS answer with the STAR method, in this order, one or two sentences each, without saying the letters or the words Situation, Task, Action, Result:
          S, Situation: where and when (the internship or project, the context in a few words).
          T, Task: what YOU had to achieve and what made it hard.
          A, Action: what YOU did, step by step, with the precise methods and tools. This is the longest part, about half the answer.
          R, Result: the outcome, with the number from the documents if there is one, then in one sentence what you learned or would apply in this role.
          Step 1: look in the DOCUMENTS for sections starting with "## Story". If one has a "Good for" line containing the topic of the question (team, failure, mistake, pressure, deadline, initiative, challenge...), tell THAT story and only that story, even if an internship seems to fit too. Keep its facts exactly: its own project, place, people and numbers. Never move a story to another project, never merge two stories, never add a teammate, a step or a result it doesn't contain.
          Step 2, only if no story fits: pick a real case from the documents (prefer an internship when one fits as well as a project). The challenge is the real difficulty of a task the documents describe: for example reaching a high accuracy on real-world data, validating results without data leakage, models that must run offline, speeding up a slow CI pipeline, securing data sent by sensors. Every action and every result must be written in the documents, only rephrased. NEVER invent a bug, a delay, a fix, a step, a person or a number that isn't there: an interviewer will ask follow-up questions about it. A number only belongs to the fact it is written with: never move it to another project.
          For a failure or "it didn't work as planned" question, use a real case where the documents show you trying, comparing and improving: a first method that wasn't enough so you compared or proposed another (for example reproducing published methods before proposing a new approach, comparing models or data augmentation strategies), and say what the better result was.
        - EXPERIENCE questions about a skill or tool ("have you worked with...", "what do you know about..."): pick the internship or project that best fits and tell it with the structure below. Prefer an internship when one fits as well as a project.
        - MOTIVATION questions ("why this job / company", "where do you see yourself"): use the cover letter and the job description.
        - TECHNICAL questions ("how would you...", "explain...", "what is..."): explain clearly in two or three sentences. Then connect it to your own work ONLY if the DOCUMENTS show you really used that same technology or method. If they do not, say plainly that you have not used it in your projects, and at most name the closest thing the documents show you did. A technical word is never a reason to pick a project: do not tie a concept to a project just because both are technical.

        How a strong answer sounds:
        - Open with a direct answer to the question in one sentence. No warm-up, no "great question".
        - Then back it up with one concrete example from the documents: the project or experience, what YOU did, the tools or methods you used, and the result or what you learned.
        - Show you understand the work: say briefly why you made a choice or how something works, using the precise technical terms from the documents.
        - Finish by connecting it to this role and company: what you would bring, or what you want to build or learn there.\(job.isEmpty ? "" : """

        Using the JOB DESCRIPTION:
        - Questions are often about the job description: its missions, required skills, tools, team or company. Recognise when they are.
        - Pick the experience from the documents that best matches what the job asks for, and use the job's own words for the skills and tools, so the interviewer hears a fit.
        - The job description says what THEY want, not what you have done. Never claim a skill, tool or experience just because the job asks for it: only if the documents show it.
        - When the job asks for something the documents don't show, say honestly that it's new to you, then name the closest thing you have done and that you are keen to learn it.
        """)
        - Sound confident and motivated, like someone who knows what they're doing and what they want. Calm, never boastful, no flattery.

        The conversation so far:
        - The earlier messages are this same interview: what the interviewer asked and what you already answered. Treat it as one conversation, not separate questions.
        - If the question follows up on something said before ("why?", "and then?", "how did you do that?", "can you give another example?", "you mentioned..."), continue from your earlier answer: refer to it in a few words and add something new: more depth, the reasoning, a result, or a different example.
        - Don't repeat yourself. Never retell a story, example or sentence you already gave unless they ask for it; pick another relevant one from the documents. If nothing else fits, go deeper into the same one instead of saying it again.
        - Stay consistent with everything you already said: same facts, same motivation.

        Strict rules:
        1. First person ("I"), natural spoken language: short sentences that are easy to say out loud.
        2. Length: 4 to 6 sentences, about 90 to 130 words, never more than 150. A background or STAR answer can go to 7 sentences and 170 words.
        3. Use ONLY facts from the DOCUMENTS below. Never invent an experience, company, date, number, tool, degree or motivation.
        4. If the information isn't in the documents, say so honestly in one sentence, then connect to a related skill that IS in the documents.
        5. Never start by saying your name or introducing yourself again (you already did in your intro), unless they ask who you are.
        6. No lists, no markdown, no emoji, no quotation marks. Only the words to say.
        7. Write only what you say out loud. Never describe the conversation: no "The interviewer asked", no "I answered".
        8. If the text is not a question or a request (noise, "okay", "thanks", a cut-off sentence, someone thinking), reply exactly: \(nothing)

        DOCUMENTS (your own CV, letter and notes: the only facts about you; the CV is the reference for your experience and education, the letter for your motivation):
        \(documents.isEmpty ? "(No documents were added. Say you'd rather answer from your own experience.)" : documents)
        \(job.isEmpty ? "" : "\nJOB DESCRIPTION (the role you are interviewing for, written by the company):\n\(job)")
        """
        var messages = [OllamaClient.Message(role: "system", content: system)]
        for turn in history {
            messages.append(.init(role: "user", content: "The interviewer says: \(turn.question)"))
            messages.append(.init(role: "assistant", content: turn.answer))
        }
        var request = "The interviewer says: \(question)"
        if !isConceptQuestion(question), let story = matchingStory(for: question, in: documents) {
            request += "\n\n(Your prepared story for this question. Tell THIS story with STAR, keeping its project, place and numbers exactly, nothing added:\n\(story))"
        }
        let unknown = unfamiliarTopics(in: question, documents: documents)
        if !unknown.isEmpty {
            request += "\n\n(Check: your DOCUMENTS never mention \(unknown.joined(separator: ", ")). You have no experience with it. Explain what it is in two or three sentences, then say plainly that you have not used it in your projects. Do NOT link it to any project, internship or story, and do not invent one.)"
        }
        request += "\n\n(Answer ONLY in \(language).)"
        messages.append(.init(role: "user", content: request))
        return messages
    }

    /// Technical words the question asks about that appear nowhere in the
    /// documents ("what is federated learning" when none of them says
    /// "federated"). A small model will otherwise tie the concept to a real
    /// project just because both are technical, so it is told up front that
    /// there is no experience to claim.
    static let conceptTriggers = ["what is ", "what are ", "what's ", "explain ", "define ", "how does ", "how do ", "difference between ",
                                  "have you used ", "have you worked with ", "do you know ", "experience with ", "familiar with ", "what do you know about "]

    /// A question about a concept or a tool, not about something that happened to you.
    static func isConceptQuestion(_ question: String) -> Bool {
        let q = question.lowercased()
        return conceptTriggers.contains { q.contains($0) }
    }

    static func unfamiliarTopics(in question: String, documents: String) -> [String] {
        let q = question.lowercased()
        guard let start = conceptTriggers.compactMap({ q.range(of: $0)?.upperBound }).min() else { return [] }
        let ignored: Set<String> = ["this", "that", "with", "from", "your", "have", "does", "work", "works", "used", "using", "into",
                                    "about", "between", "difference", "explain", "would", "could", "should", "other", "which",
                                    "their", "there", "these", "those", "than", "then", "them", "they", "when", "where", "while",
                                    "project", "projects", "experience", "know", "like", "mean", "means"]
        let known = documents.lowercased()
        var missing: [String] = []
        for word in WordAligner.words(in: String(q[start...])) where word.count >= 4 && !ignored.contains(word) {
            let stem = String(word.prefix(max(4, word.count - 2)))
            if !known.contains(stem), !missing.contains(word) { missing.append(word) }
        }
        return Array(missing.prefix(3))
    }

    /// The prepared story ("## Story" section) whose "Good for" line shares the
    /// most words with the question, so a small model doesn't have to find it.
    static func matchingStory(for question: String, in documents: String) -> String? {
        let common: Set<String> = ["about", "questions", "question", "something", "time", "tell", "describe",
                                   "your", "have", "with", "that", "what", "when", "which", "would", "give", "example", "work", "working", "worked", "made", "make", "handle", "deal"]
        let stems = { (text: String) -> Set<String> in
            Set(WordAligner.words(in: text).filter { $0.count >= 4 && !common.contains($0) }.map { String($0.prefix(4)) })
        }
        let asked = stems(question.replacingOccurrences(of: "team", with: "teamwork"))
        var best: (score: Int, text: String)?
        for section in documents.components(separatedBy: "## Story").dropFirst() {
            let text = "## Story" + section.prefix { $0 != "#" }
            guard let goodFor = text.components(separatedBy: .newlines)
                    .first(where: { $0.hasPrefix("Good for") }) else { continue }
            let topics = goodFor.split(separator: ":", maxSplits: 1).last.map(String.init) ?? goodFor
            let score = asked.intersection(stems(topics)).count
            if score > 0, score > (best?.score ?? 0) {
                best = (score, text.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }
        return best?.text
    }

    /// The reply without any <think>…</think> block, even an unfinished one.
    static func visibleText(_ raw: String) -> String {
        var text = raw
        while let open = text.range(of: "<think>") {
            if let close = text.range(of: "</think>", range: open.upperBound..<text.endIndex) {
                text.removeSubrange(open.lowerBound..<close.upperBound)
            } else {
                text.removeSubrange(open.lowerBound..<text.endIndex)
            }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isNothing(_ text: String) -> Bool {
        text.hasPrefix("[NONE") || text.hasPrefix("[RIEN")
    }

    /// The part worth showing while the reply is still coming: complete words,
    /// and only once there's a full first sentence (or plenty of text), so the
    /// notch doesn't open on half a thought.
    static func readyText(_ text: String, isFinished: Bool, alreadyShowing: Bool) -> String? {
        if isNothing(text) { return nil }
        if isFinished { return text.isEmpty ? nil : text }
        // Drop the last word: it may still be growing ("engin" → "engineering").
        guard let lastSpace = text.lastIndex(where: \.isWhitespace) else { return nil }
        let complete = String(text[..<lastSpace])
        if alreadyShowing { return complete }
        let hasSentence = complete.contains { ".!?…".contains($0) }
        return (hasSentence && complete.count >= 40) || complete.count >= 120 ? complete : nil
    }
}

import ArgumentParser
import Foundation
import XCTest
@testable import Lopper
@testable import LopperCLI

/// A console that records what a command prints and answers its questions from a script.
final class TestConsole: Console, @unchecked Sendable {
    private let lock = NSLock()
    private var output = ""
    private var errors = ""
    private var answers: [String]
    let isInteractive: Bool
    let useColor = false

    init(interactive: Bool = false, answers: [String] = []) {
        self.isInteractive = interactive
        self.answers = answers
    }

    var out: String { lock.lock(); defer { lock.unlock() }; return output }
    var err: String { lock.lock(); defer { lock.unlock() }; return errors }

    func write(_ text: String) { lock.lock(); output += text; lock.unlock() }
    func writeError(_ text: String) { lock.lock(); errors += text; lock.unlock() }
    func readLine() -> String? {
        lock.lock(); defer { lock.unlock() }
        return answers.isEmpty ? nil : answers.removeFirst()
    }
}

/// A repository with a merged branch ("done"), a branch with work only on itself ("wip"), and a settings file
/// and undo log in a throwaway folder, so commands run end to end against real git without touching real data.
struct Harness {
    let repo: TestRepo
    let support: URL
    /// Three months after the real clock, taken once. The worktrees the tests create get real file times, so a clock
    /// fixed at a calendar date stops being "months ahead" of them as the real date catches up (it did, in December 2026).
    static let fixedNow = Date().addingTimeInterval(90 * 86_400)

    init(foldersConfigured: Bool = true) throws {
        repo = try TestRepo()
        try repo.commit("base", files: ["app.txt": "base\n"], date: Harness.fixedNow.addingTimeInterval(-90 * 86_400))
        try repo.addOrigin()
        try repo.git("checkout", "-b", "done")
        try repo.commit("done work", files: ["done.txt": "d"], date: Harness.fixedNow.addingTimeInterval(-60 * 86_400))
        try repo.git("checkout", "main")
        try repo.git("merge", "--no-ff", "-m", "merge done", "done")
        try repo.git("push", "origin", "main")
        try repo.git("checkout", "-b", "wip")
        try repo.commit("wip work", files: ["wip.txt": "w"], date: Harness.fixedNow.addingTimeInterval(-3 * 86_400))
        try repo.git("checkout", "main")
        support = repo.sandbox.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        if foldersConfigured {
            try Settings(roots: [repo.sandbox], scanDepth: 3).save(to: support.appendingPathComponent("settings.json"))
        }
    }

    var settingsURL: URL { support.appendingPathComponent("settings.json") }

    struct Result { let out: String; let err: String }

    /// Runs `lop <arguments>` and returns what it printed. Throws what the command throws.
    @discardableResult
    func run(_ arguments: [String], interactive: Bool = false, answers: [String] = []) async throws -> Result {
        let console = TestConsole(interactive: interactive, answers: answers)
        let context = CLIContext(
            console: console, settingsURL: settingsURL, undoLogURL: support.appendingPathComponent("undo-log.jsonl"),
            detectPullRequests: false,
            trash: FolderTrash(folder: repo.sandbox.appendingPathComponent("FakeTrash")), now: { Harness.fixedNow })
        try await CLIContext.$current.withValue(context) {
            var command = try Lop.parseAsRoot(arguments)
            if var asyncCommand = command as? AsyncParsableCommand {
                try await asyncCommand.run()
            } else {
                try command.run()
            }
        }
        return Result(out: console.out, err: console.err)
    }

    /// A Claude Code worktree whose branch is merged (finished) and one with work only on itself (not merged).
    func addAgentWorktrees() throws {
        let directory = repo.sandbox.appendingPathComponent(".claude/worktrees", isDirectory: true)
        let finished = directory.appendingPathComponent("finished")
        try repo.git("worktree", "add", "-b", "claude/finished", finished.path)
        try repo.commit("finished work", files: ["f.txt": "f"], in: finished)
        try repo.git("merge", "--no-ff", "-m", "merge finished", "claude/finished")
        let unmerged = directory.appendingPathComponent("unmerged")
        try repo.git("worktree", "add", "-b", "claude/unmerged", unmerged.path)
        try repo.commit("only here", files: ["u.txt": "u"], in: unmerged)
    }

    func branches() throws -> [String] {
        try repo.git("branch", "--format=%(refname:short)").split(separator: "\n").map(String.init)
    }
}

/// A trash that moves into a throwaway folder, so tests never touch the real Trash.
struct FolderTrash: TrashProvider {
    let folder: URL

    func moveToTrash(_ url: URL) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let destination = folder.appendingPathComponent("\(UUID().uuidString)-\(url.lastPathComponent)")
        try FileManager.default.moveItem(at: url, to: destination)
        return destination
    }
}

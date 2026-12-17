import Foundation
import Testing
@testable import Cleat

struct ShellWordsTests {
    @Test(arguments: [
        ("", []),
        ("   ", []),
        ("--verbose  -t lib/main.dart", ["--verbose", "-t", "lib/main.dart"]),
        (#"--name="a b" 'c d' e\ f"#, ["--name=a b", "c d", "e f"]),
        (#"'' "" x"#, ["", "", "x"]),
        (#""say \"hi\" \n" 'keep \ this'"#, [#"say "hi" \n"#, #"keep \ this"#]),
    ])
    func splitsLikeAShell(text: String, words: [String]) {
        #expect(text.shellWords == words)
    }

    @Test(arguments: [#"--name="open"#, "it's", #"trailing\"#])
    func refusesUnfinishedText(text: String) {
        #expect(text.shellWords == nil)
    }

    @Test func aShellReadsThemAsTypedAndAProcessGetsTheWords() {
        let extra = #"--a "b c""#
        let shell = CommandStep(label: "s", line: .shell("make"), workingDirectory: "/")
        #expect(shell.appending(extra, words: ["--a", "b c"]).line == .shell(#"make --a "b c""#))
        let process = CommandStep(
            label: "p", line: .process(executable: "node", arguments: ["x.js"]), workingDirectory: "/")
        #expect(process.appending(extra, words: ["--a", "b c"]).line
            == .process(executable: "node", arguments: ["x.js", "--a", "b c"]))
        #expect(shell.appending("  ", words: []).line == .shell("make"))
    }
}

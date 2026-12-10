#if DEBUG
/// `--log-flood`: a Log Stream that fills its Log Buffer, then receives 2,000 lines a
/// second, to check the viewer against the US-029 load target.
extension AppEnvironment {
    func startLogFlood() {
        let script = """
            $| = 0; my $n = 0;
            sub line { $n++; print "12-10 00:00:00.000  100  101 " . ($n % 97 ? "I" : "E") . " flood : line $n " . ("x" x 90) . "\\n"; }
            line() for 1..320000;
            while (1) { line() for 1..200; STDOUT->flush(); select(undef, undef, undef, 0.1); }
            """
        let request = ProcessRequest(executable: "/usr/bin/perl", arguments: ["-MIO::Handle", "-e", script])
        guard let child = try? runner.spawn(request) else { return }
        let stream = logs.open(title: "Log flood", detail: "Debug", format: .logcat)
        stream.stopSource = { await child.stop(grace: .seconds(1)) }
        Task { await stream.ingest(child.output) }
    }
}
#endif

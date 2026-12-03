' Entry point for the SDK unit tests (scripts/test.sh runs it with brs-engine).

sub Main()
    t = CreateTestContext()
    suites = [
        ConstsSuite,
        LocalStorageSuite,
        MatchingSuite,
        PathSelectionSuite,
        PromptsSuite,
        PingSuite
    ]
    for each suite in suites
        suite(t)
    end for

    if t.summary()
        print "RESULT: PASS"
    else
        print "RESULT: FAIL"
    end if
end sub

' Minimal test framework for BrightScript, run headlessly by brs-engine (see scripts/test.sh).
'
' Suites are plain subs that take the context: `sub MySuite(t as object)`. Keep SDK calls in the suite
' itself (not inside closures): SDK functions read the shared `m`, so state is set with `m.x = ...`
' in the suite and the SDK function is called from the same scope.

function CreateTestContext() as object
    t = { total: 0, failed: 0, knownBugs: 0, group: "", failures: [] }

    t.begin = sub(name as string)
        m.group = name
        print ""
        print "== " + name
    end sub

    t.check = sub(name as string, ok as boolean)
        m.total = m.total + 1
        if ok
            print "  ok    " + name
        else
            m.failed = m.failed + 1
            print "  FAIL  " + name
            m.failures.push(m.group + " > " + name)
        end if
    end sub

    ' Scalars: numbers compare across Integer/Float/Double, everything else must be the same type.
    t.eq = sub(name as string, actual as dynamic, expected as dynamic)
        ok = false
        ta = type(actual)
        te = type(expected)
        if ta = "roAssociativeArray" or ta = "roArray" or te = "roAssociativeArray" or te = "roArray"
            ok = false
        else if ta = "Invalid" or te = "Invalid" or ta = "roInvalid" or te = "roInvalid"
            ok = (ta = te or (left(ta, 2) = "ro" and left(te, 2) <> "ro" and false))
            ok = (ta.replace("ro", "") = te.replace("ro", ""))
        else
            ' Boxed and literal values differ in type name (roString vs String); = handles both.
            try
                ok = (actual = expected)
            catch e
                ok = false
            end try
        end if
        if not ok
            print "        expected: "; expected; "   actual: "; actual
        end if
        m.check(name, ok)
    end sub

    ' Arrays and associative arrays, compared through their JSON (keys come out sorted).
    t.eqJson = sub(name as string, actual as dynamic, expected as dynamic)
        a = FormatJson(actual)
        e = FormatJson(expected)
        ok = (a = e)
        if not ok
            print "        expected: " + e
            print "        actual:   " + a
        end if
        m.check(name, ok)
    end sub

    ' A defect in the SDK, recorded so the suite stays green while it exists.
    ' `behavesCorrectly` is true once the SDK does the right thing: then this fails with
    ' "fixed", which is the cue to turn it into a regular test.
    t.knownBug = sub(id as string, reason as string, behavesCorrectly as boolean)
        m.total = m.total + 1
        if behavesCorrectly
            m.failed = m.failed + 1
            print "  FAIL  " + id + " is fixed (" + reason + "): turn this into a regular test"
            m.failures.push(m.group + " > " + id + " is fixed")
        else
            m.knownBugs = m.knownBugs + 1
            print "  known " + id + ": " + reason
        end if
    end sub

    t.summary = function() as boolean
        print ""
        print "TOTAL " + m.total.toStr() + "  FAILED " + m.failed.toStr() + "  KNOWN BUGS " + m.knownBugs.toStr()
        if m.failed > 0
            print "Failures:"
            for each f in m.failures
                print "  - " + f
            end for
        end if
        return m.failed = 0
    end function

    return t
end function

function isNumeric(v as dynamic) as boolean
    tp = type(v)
    return tp = "Integer" or tp = "Float" or tp = "Double" or tp = "LongInteger" or tp = "roInt" or tp = "roFloat" or tp = "roDouble"
end function

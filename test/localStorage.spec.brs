' Headless regression tests for LocalStorage.brs, run by the brs interpreter (npm test).
' The registry section is mocked with an associative array so no device or real
' roRegistry is needed; CreateLocalStorage(section) accepts the mock.

sub MainSuite()
    m.passCount = 0
    m.failCount = 0
end sub

function CreateMockRegistrySection() as object
    return {
        store: {},
        Write: function(key as string, value as string) as void
            m.store[key] = value
        end function,
        Read: function(key as string) as string
            return m.store[key]
        end function,
        Exists: function(key as string) as boolean
            return m.store.DoesExist(key)
        end function,
        Delete: function(key as string) as void
            m.store.Delete(key)
        end function,
        GetKeyList: function() as object
            keys = []
            for each key in m.store
                keys.push(key)
            end for
            return keys
        end function,
        Flush: function() as void
        end function
    }
end function

sub assertTrue(condition as boolean, testName as string)
    if condition
        m.passCount++
        print "PASS: " + testName
    else
        m.failCount++
        print "FAIL: " + testName
    end if
end sub

sub assertFailure()
    ' A BrightScript runtime error makes brs exit non-zero, which fails CI.
    boom = invalid
    boom.raiseTestFailure()
end sub

sub reportAndFinish()
    print "TOTAL: " + m.passCount.ToStr() + " passed, " + m.failCount.ToStr() + " failed"
    if m.failCount > 0
        assertFailure()
    end if
end sub

' --- test cases ---

sub testCreateVisitKey()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    storage.createNewOverlayKey("path1", "VISIT")
    parts = section.Read("path1").Split(",")
    assertTrue(parts.Count() = 2 and parts[1] = "-2" and Val(parts[0], 10) > 0, "createNewOverlayKey stores VISIT as -2")
end sub

sub testCreateInfiniteKey()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    storage.createNewOverlayKey("path1", "INF")
    parts = section.Read("path1").Split(",")
    assertTrue(parts.Count() = 2 and parts[1] = "-1", "createNewOverlayKey stores INF as -1")
end sub

sub testCreateTimedKey()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    storage.createNewOverlayKey("path1", "30")
    parts = section.Read("path1").Split(",")
    assertTrue(parts.Count() = 2 and Val(parts[1], 10) = 1800, "createNewOverlayKey converts minutes to seconds")
end sub

sub testIsOverlayEnabledBlocksVisitKey()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    section.Write("path1", "1000,-2")
    assertTrue(storage.isOverlayEnabled("path1") = false, "isOverlayEnabled blocks VISIT key")
    assertTrue(section.Exists("path1"), "VISIT key is kept while blocked")
end sub

sub testIsOverlayEnabledBlocksInfiniteKey()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    section.Write("path1", "1000,-1")
    assertTrue(storage.isOverlayEnabled("path1") = false, "isOverlayEnabled blocks INF key")
    assertTrue(section.Exists("path1"), "INF key is kept while blocked")
end sub

sub testIsOverlayEnabledClearsExpiredTimedKey()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    ' start far in the past with a 300s interval: long expired
    section.Write("path1", "1000,300")
    assertTrue(storage.isOverlayEnabled("path1") = true, "isOverlayEnabled allows expired timed key")
    assertTrue(section.Exists("path1") = false, "expired timed key is deleted")
end sub

sub testIsOverlayEnabledClearsCorruptKey()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    section.Write("path1", "garbage")
    assertTrue(storage.isOverlayEnabled("path1") = true, "isOverlayEnabled allows corrupt key")
    assertTrue(section.Exists("path1") = false, "corrupt key is deleted")
end sub

sub testIsOverlayEnabledUnknownKey()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    assertTrue(storage.isOverlayEnabled("missing") = true, "isOverlayEnabled allows unknown key")
end sub

sub testResetVisitOnlyClearsVisitKeys()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    storage.createNewOverlayKey("visit1", "VISIT")
    storage.createNewOverlayKey("visit2", "VISIT")
    storage.createNewOverlayKey("inf1", "INF")
    storage.createNewOverlayKey("timed1", "60")
    storage.reset(true)
    assertTrue(section.Exists("visit1") = false and section.Exists("visit2") = false, "reset(true) deletes VISIT keys")
    assertTrue(section.Exists("inf1"), "reset(true) keeps INF keys")
    assertTrue(section.Exists("timed1"), "reset(true) keeps timed keys")
end sub

sub testResetAllClearsEverything()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    storage.createNewOverlayKey("visit1", "VISIT")
    storage.createNewOverlayKey("inf1", "INF")
    storage.createHoldOutKey("path1")
    storage.reset(false)
    assertTrue(section.GetKeyList().Count() = 0, "reset(false) deletes every key")
end sub

sub testNewVisitRestoresSuppressedPrompt()
    ' Regression guard for 12dae06: a prompt suppressed "On next visit" during a
    ' previous session must be eligible again once the app relaunches and init()
    ' calls localStorage.reset(true).
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    storage.createNewOverlayKey("path1", "VISIT")
    assertTrue(storage.isOverlayEnabled("path1") = false, "suppressed during the visit")
    storage.reset(true) ' simulates the reset init() performs on app launch
    assertTrue(storage.isOverlayEnabled("path1") = true, "prompt eligible again after new visit")
end sub

sub testHoldOutRoundtrip()
    section = CreateMockRegistrySection()
    storage = CreateLocalStorage(section)
    assertTrue(storage.hasHoldOutPresented("path1") = false, "no holdout initially")
    storage.createHoldOutKey("path1")
    assertTrue(storage.hasHoldOutPresented("path1"), "holdout detected after creation")
end sub

' --- runner ---

MainSuite()
testCreateVisitKey()
testCreateInfiniteKey()
testCreateTimedKey()
testIsOverlayEnabledBlocksVisitKey()
testIsOverlayEnabledBlocksInfiniteKey()
testIsOverlayEnabledClearsExpiredTimedKey()
testIsOverlayEnabledClearsCorruptKey()
testIsOverlayEnabledUnknownKey()
testResetVisitOnlyClearsVisitKeys()
testResetAllClearsEverything()
testNewVisitRestoresSuppressedPrompt()
testHoldOutRoundtrip()
reportAndFinish()
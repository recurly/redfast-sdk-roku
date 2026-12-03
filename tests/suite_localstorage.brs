' LocalStorage.brs: suppression and holdout state kept in the device registry ("Redfast" section).

sub LocalStorageSuite(t as object)
    t.begin("local storage: suppression")
    store = CreateLocalStorage()
    store.reset(false)
    sec = CreateObject("roRegistrySection", "Redfast")
    now = CreateObject("roDateTime").AsSeconds()

    t.eq("a prompt with no key is enabled", store.isOverlayEnabled("p1"), true)

    store.createNewOverlayKey("p-inf", "INF")
    t.eq("INF blocks the prompt", store.isOverlayEnabled("p-inf"), false)

    store.createNewOverlayKey("p-visit", "VISIT")
    t.eq("VISIT blocks the prompt", store.isOverlayEnabled("p-visit"), false)

    store.createNewOverlayKey("p-60", "60")
    t.eq("a 60 minute interval blocks the prompt", store.isOverlayEnabled("p-60"), false)

    ' Intervals are stored in seconds: simulate time passing by writing a start time in the past.
    sec.Write("p-old", (now - 120).toStr() + ",60")
    sec.Flush()
    t.eq("an expired interval enables the prompt", store.isOverlayEnabled("p-old"), true)
    t.eq("and clears its key", sec.Exists("p-old"), false)

    sec.Write("p-garbage", "not-a-timestamp")
    sec.Flush()
    t.eq("a malformed value enables the prompt", store.isOverlayEnabled("p-garbage"), true)
    t.eq("and clears its key", sec.Exists("p-garbage"), false)

    store.deleteOverylayKey("p-inf")
    t.eq("a deleted key enables the prompt", store.isOverlayEnabled("p-inf"), true)

    t.begin("local storage: reset")
    store.reset(false)
    store.createNewOverlayKey("v1", "VISIT")
    store.createNewOverlayKey("i1", "INF")
    store.createNewOverlayKey("t1", "30")
    store.reset(true)
    t.eq("reset(visitOnly) clears VISIT keys", sec.Exists("v1"), false)
    t.eq("reset(visitOnly) keeps INF keys", sec.Exists("i1"), true)
    t.eq("reset(visitOnly) keeps timed keys", sec.Exists("t1"), true)
    store.reset(false)
    t.eq("reset(all) clears INF keys", sec.Exists("i1"), false)
    t.eq("reset(all) clears timed keys", sec.Exists("t1"), false)

    t.begin("local storage: holdout")
    t.eq("no holdout key yet", store.hasHoldOutPresented("h1"), false)
    store.createHoldOutKey("h1")
    t.eq("the holdout key is remembered", store.hasHoldOutPresented("h1"), true)
    t.eq("other prompts are unaffected", store.hasHoldOutPresented("h2"), false)
    store.reset(false)
end sub

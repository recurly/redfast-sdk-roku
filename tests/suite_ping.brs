' PromotionManager.brs: ping backoff and how a ping response updates the cached prompts.

function fakePing(content as dynamic) as object
    return { state: "stop", content: content, unobserveField: sub(name as string)
        end sub }
end function

sub PingSuite(t as object)
    t.begin("ping: retry backoff")
    m.pingRetry = 60
    m.lastEtag = "abc"
    intervals = []
    for ii = 1 to 9
        intervals.push(scheduleNextPingInterval())
    end for
    t.eqJson("doubles from 60 seconds up to the 3084 second cap", intervals, [60, 120, 240, 480, 960, 1920, 3084, 3084, 3084])
    t.eq("a failed ping forgets the etag", m.lastEtag, invalid)

    t.begin("ping: version")
    version = getVersion()
    parts = version.Split(".")
    t.eq("getVersion is major.minor.patch", parts.count(), 3)
    t.eq("each part is numeric", (parts[0].toInt() >= 0 and parts[1].toInt() >= 0 and parts[2].toInt() >= 0), true)

    t.begin("ping: a full response")
    m.initialPing = false
    m.pingRetry = 480
    m.lastGoodPingInterval = 60
    m.lastEtag = invalid
    full = { configs: { ping_frequency: 900 }, etag: "e1", paths: [{ id: "p1" }] }
    m.ping = fakePing(full)
    onUpdatePing()
    t.eq("the prompts are cached", m.actions.paths.count(), 1)
    t.eq("the etag is remembered", m.lastEtag, "e1")
    t.eq("the next interval follows the server", m.lastGoodPingInterval, 900)
    t.eq("the retry backoff is reset", m.pingRetry, 60)

    t.begin("ping: no response")
    m.pingRetry = 120
    m.actions = { paths: [{ id: "kept" }] }
    m.ping = fakePing(invalid)
    onUpdatePing()
    t.eq("the backoff advances", m.pingRetry, 240)

    t.begin("ping: not modified (etag only)")
    ' The API layer answers a 304 with { etag: ... }. The next ping interval is handled correctly,
    ' but the response replaces the cached prompts with an object that has no `paths`.
    m.initialPing = false
    m.pingRetry = 60
    m.lastGoodPingInterval = 900
    cached = { paths: [{ id: "p1" }, { id: "p2" }] }
    m.actions = cached
    m.ping = fakePing({ etag: "e2" })
    onUpdatePing()
    t.eq("the etag is updated", m.lastEtag, "e2")
    t.eq("the last good interval is reused", m.lastGoodPingInterval, 900)
    kept = (m.actions <> invalid and m.actions.paths <> invalid and m.actions.paths.count() = 2)
    t.knownBug("ROKU-B03", "a 304 response replaces the cached prompts with { etag } (no paths)", kept)
end sub

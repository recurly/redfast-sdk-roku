' PromotionManager.brs getPath: which prompt a screen change or click selects.

function pathFixture(id as string, pathType as integer, urlPath as string, clickId as dynamic, delay as integer) as object
    return {
        id: id, path_type: pathType, consent_categories: [],
        triggers: [{ url_path: urlPath, use_regex: false, click_id: clickId, delay_seconds: delay }]
    }
end function

sub PathSelectionSuite(t as object)
    t.begin("getPath: which path is chosen")
    m.currentScreenName = "home"
    m.privacyConsentCategories = invalid

    actions = { paths: [pathFixture("p-other", 2, "settings", invalid, 0), pathFixture("p-home", 2, "home", invalid, 3)] }
    chosen = getPath(actions, "")
    t.eq("the path whose trigger matches the screen", chosen.id, "p-home")
    t.eq("the trigger delay is copied to the path", chosen.delay_seconds, 3)

    actions = { paths: [pathFixture("first", 2, "home", invalid, 0), pathFixture("second", 2, "home", invalid, 0)] }
    t.eq("the first match wins", getPath(actions, "").id, "first")

    t.eq("no match gives invalid", getPath({ paths: [pathFixture("p", 2, "settings", invalid, 0)] }, ""), invalid)
    t.eq("no paths gives invalid", getPath({ paths: [] }, ""), invalid)
    t.eq("a response without paths gives invalid", getPath({}, ""), invalid)

    t.begin("getPath: prompt types")
    for each pt in [2, 6, 10, 13]
        t.eq("path type " + pt.toStr() + " can be triggered", getPath({ paths: [pathFixture("p", pt, "home", invalid, 0)] }, "").id, "p")
    end for
    t.eq("inline paths (5) are never triggered by a screen", getPath({ paths: [pathFixture("p", 5, "home", invalid, 0)] }, ""), invalid)
    t.eq("invisible paths (1) are never triggered", getPath({ paths: [pathFixture("p", 1, "home", invalid, 0)] }, ""), invalid)

    t.begin("getPath: click ids")
    withClick = { paths: [pathFixture("p-buy", 2, "home", "buy", 0)] }
    t.eq("a trigger with a click id is not chosen by a plain screen change", getPath(withClick, ""), invalid)
    t.eq("it is chosen by that click id", getPath(withClick, "buy").id, "p-buy")
    t.eq("not by another click id", getPath(withClick, "other"), invalid)
    t.eq("an empty click id on the trigger counts as none", getPath({ paths: [pathFixture("p", 2, "home", "", 0)] }, "").id, "p")
    t.eq("a trigger without a click id is not chosen by a click", getPath({ paths: [pathFixture("p", 2, "home", invalid, 0)] }, "buy"), invalid)

    t.begin("getPath: trigger name matching")
    t.eq("wildcard trigger", getPath({ paths: [pathFixture("p", 2, "ho*", invalid, 0)] }, "").id, "p")
    regexPath = pathFixture("p", 2, "^h.me$", invalid, 0)
    regexPath.triggers[0].use_regex = true
    t.eq("a regex trigger", getPath({ paths: [regexPath] }, "").id, "p")
    m.currentScreenName = "homey"
    t.eq("an anchored regex rejects a longer name", getPath({ paths: [regexPath] }, ""), invalid)
    m.currentScreenName = "home"

    t.begin("getPath: privacy consent")
    m.privacyConsentCategories = ["targeting"]
    mismatch = pathFixture("mismatch", 2, "home", invalid, 0)
    mismatch.consent_categories = ["performance"]
    allowed = pathFixture("allowed", 2, "home", invalid, 0)
    allowed.consent_categories = ["targeting"]
    t.eq("a path whose consent does not match is skipped", getPath({ paths: [mismatch] }, ""), invalid)
    t.eq("the lookup continues with the next path", getPath({ paths: [mismatch, allowed] }, "").id, "allowed")
    m.privacyConsentCategories = invalid
end sub

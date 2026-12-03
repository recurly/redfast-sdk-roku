' PromotionManager.brs: trigger name matching (wildcards) and privacy-consent matching.

sub MatchingSuite(t as object)
    t.begin("matching: wildcard trigger names")
    t.eq("exact match", matchWildCharStrings("home", "home"), true)
    t.eq("a * trigger matches any screen", matchWildCharStrings("*", "settings"), true)
    t.eq("a * screen name matches any trigger", matchWildCharStrings("home", "*"), true)
    t.eq("prefix wildcard", matchWildCharStrings("home*", "home-page"), true)
    t.eq("suffix wildcard", matchWildCharStrings("*page", "home-page"), true)
    t.eq("middle wildcard", matchWildCharStrings("ho*age", "home-page"), true)
    t.eq("different names do not match", matchWildCharStrings("home", "settings"), false)
    t.eq("matching is case sensitive", matchWildCharStrings("Home", "home"), false)
    t.knownBug("ROKU-B05", "the regex is not anchored, so an empty trigger (or a prefix such as ""hom"") matches any name", (not matchWildCharStrings("", "home")) and (not matchWildCharStrings("hom", "home")))
    t.eq("empty trigger matches an empty name", matchWildCharStrings("", ""), true)

    t.begin("matching: regex characters in a trigger are literal")
    t.eq(". is a literal dot", matchWildCharStrings("a.b", "axb"), false)
    t.knownBug("ROKU-B06", "the escape loop also escapes the backslashes it just added, so ""a.b*"" no longer matches ""a.bc""", matchWildCharStrings("a.b*", "a.bc"))
    t.eq("+ is literal", matchWildCharStrings("a+b*", "aab"), false)
    t.knownBug("ROKU-B06b", "same cause: ""a?b*"" matches ""ab"" because ? stays a regex quantifier", not matchWildCharStrings("a?b*", "ab"))
    t.eq("| is not alternation", matchWildCharStrings("a|b*", "a"), false)
    t.eq("parentheses are literal", matchWildCharStrings("(x)*", "x"), false)
    t.eq("brackets are literal", matchWildCharStrings("[x]*", "x"), false)
    t.eq("^ and $ are literal", matchWildCharStrings("^x$*", "x"), false)

    t.begin("matching: a missing trigger value")
    ' getTriggerablePrompts passes trigger.click_id, which is absent on most triggers.
    ' The function even checks for invalid, but its `as string` parameter rejects it first.
    handled = false
    try
        handled = (matchWildCharStrings(invalid, "*") = false)
    catch e
        handled = false
    end try
    t.knownBug("ROKU-B02", "matchWildCharStrings(invalid, ...) raises a type mismatch instead of returning false", handled)

    t.begin("matching: privacy consent categories")
    m.privacyConsentCategories = invalid
    t.eq("no consent configured matches every path", matchPrivacyConsentCategories({ consent_categories: ["targeting"] }), true)

    m.privacyConsentCategories = []
    t.eq("empty consent matches a path with no categories", matchPrivacyConsentCategories({ consent_categories: [] }), true)
    t.eq("a path without the field counts as no categories", matchPrivacyConsentCategories({}), true)
    t.eq("empty consent does not match a path that needs one", matchPrivacyConsentCategories({ consent_categories: ["targeting"] }), false)

    m.privacyConsentCategories = ["performance", "targeting"]
    t.eq("the same set matches", matchPrivacyConsentCategories({ consent_categories: ["performance", "targeting"] }), true)
    t.eq("order does not matter", matchPrivacyConsentCategories({ consent_categories: ["targeting", "performance"] }), true)
    t.eq("a subset does not match", matchPrivacyConsentCategories({ consent_categories: ["performance"] }), false)
    t.eq("a superset does not match", matchPrivacyConsentCategories({ consent_categories: ["performance", "targeting", "functional"] }), false)
    t.eq("a different category does not match", matchPrivacyConsentCategories({ consent_categories: ["performance", "functional"] }), false)
    t.eqJson("the configured categories keep their order", m.privacyConsentCategories, ["performance", "targeting"])
    m.privacyConsentCategories = invalid
end sub

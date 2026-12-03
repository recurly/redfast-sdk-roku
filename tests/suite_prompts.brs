' PromotionManager.brs: turning server paths into prompts, and the prompt queries apps call.

function actionsFixture() as object
    return {
        paths: [
            {
                id: "modal-1", path_type: 2, action_group_id: "ag1", consent_categories: [],
                triggers: [{ url_path: "home", click_id: invalid, delay_seconds: 0 }],
                actions: {
                    rf_retention_button1_text: "Subscribe", button1_bg_color: "#E50914", button1_text_color: "#FFFFFF",
                    rf_settings_confirm_button_2_enabled: "true", rf_retention_button2_text: "Maybe later",
                    rf_settings_cancel_button_enabled: "true", rf_retention_button3_text: "No thanks",
                    rf_settings_close_seconds: "30", rf_settings_close_seconds_text: "closing in",
                    rf_settings_timer_font_color: "#FFFFFF", rf_settings_timer_font_size: "14px",
                    rf_settings_deeplink: "screen=plans", rf_metadata: { campaign: "spring" },
                    rf_settings_roku_product_id: "sku-1", rf_settings_zone_id: invalid
                }
            },
            {
                id: "inline-1", path_type: 5, action_group_id: "ag2", consent_categories: [],
                triggers: [], actions: { rf_settings_zone_id: "zone-a", rf_retention_button1_text: "Open" }
            },
            {
                id: "banner-1", path_type: 13, action_group_id: "ag3", consent_categories: ["targeting"],
                triggers: [{ url_path: "*", click_id: invalid, delay_seconds: 0 }],
                actions: { rf_settings_zone_id: "zone-a", rf_retention_button1_text: "Go" }
            }
        ]
    }
end function

sub PromptsSuite(t as object)
    m.privacyConsentCategories = invalid
    m.actions = actionsFixture()

    t.begin("path2Prompt: mapping")
    prompt = path2Prompt(m.actions.paths[0])
    t.eq("id", prompt.id, "modal-1")
    t.eq("type", prompt.type, 2)
    t.eq("action group", prompt.actionGroupId, "ag1")
    t.eq("in-app product", prompt.inAppSku, "sku-1")
    t.eq("deep link", prompt.deeplink, "screen=plans")
    t.eq("metadata", prompt.deviceMeta.campaign, "spring")
    t.eq("countdown", prompt.countDown, "30")
    t.eq("countdown label", prompt.countDownPrompt, "closing in")
    t.eq("button1 label", prompt.button1.label, "Subscribe")
    t.eq("button1 background", prompt.button1.bgColor, "#E50914")
    t.eq("button1 text color", prompt.button1.textColor, "#FFFFFF")
    t.eq("button2 label", prompt.button2.label, "Maybe later")
    t.eq("button3 label", prompt.button3.label, "No thanks")
    t.eq("the timer is visible by default", prompt.countDownPromptInvisible, false)
    t.eq("the original path is kept", prompt.pathItem.id, "modal-1")

    t.begin("path2Prompt: optional buttons and the timer")
    path = m.actions.paths[0]
    path.actions.rf_settings_confirm_button_2_enabled = "false"
    path.actions.rf_settings_cancel_button_enabled = "yes"
    path.actions.rf_settings_hide_timer_text = "true"
    prompt = path2Prompt(path)
    t.eq("button2 needs the flag to be exactly true", prompt.button2, invalid)
    t.eq("button3 needs the flag to be exactly true", prompt.button3, invalid)
    t.eq("button1 never needs a flag", prompt.button1.label, "Subscribe")
    t.eq("hide_timer_text true hides the timer", prompt.countDownPromptInvisible, true)
    m.actions = actionsFixture()

    t.begin("getPrompt")
    t.eq("finds a prompt by id", getPrompt({ pathId: "banner-1" }).id, "banner-1")
    t.eq("an unknown id gives invalid", getPrompt({ pathId: "missing" }), invalid)
    m.actions = invalid
    t.eq("before the first ping there is nothing to find", getPrompt({ pathId: "modal-1" }), invalid)
    m.actions = actionsFixture()

    t.begin("getPrompts")
    t.eq("by path type", getPrompts({ pathType: 2 }).count(), 1)
    t.eq("path type 'all' returns every type", getPrompts({ pathType: -1 }).count(), 3)
    t.eq("a type with no paths returns none", getPrompts({ pathType: 10 }).count(), 0)
    m.privacyConsentCategories = ["targeting"]
    t.eq("consent filters out paths that do not match", getPrompts({ pathType: -1 }).count(), 1)
    t.eq("and keeps the one that does", getPrompts({ pathType: -1 })[0].id, "banner-1")
    m.privacyConsentCategories = invalid
    t.eq("by zone", getPrompts({ pathType: 5, zoneId: "zone-a" }).count(), 1)
    t.eq("a different zone returns none", getPrompts({ pathType: 5, zoneId: "zone-b" }).count(), 0)
    m.actions = invalid
    t.eq("before the first ping there are no prompts", getPrompts({ pathType: 2 }).count(), 0)
    m.actions = actionsFixture()

    t.begin("getTriggerablePrompts")
    ' getTriggerablePrompts passes { pzType: ... } but getPrompts reads params.pathType, so Str(invalid) raises.
    m.localStorage = CreateLocalStorage()
    works = false
    try
        result = getTriggerablePrompts({ screenName: "home", clickId: "*" })
        works = (type(result) = "roArray")
    catch e
        works = false
    end try
    t.knownBug("ROKU-B01", "getTriggerablePrompts always raises: it passes pzType but getPrompts reads pathType", works)

    t.begin("getPrompt / getPrompts after an etag-only ping")
    ' See PingSuite (ROKU-B03): that response leaves m.actions without `paths`.
    m.actions = { etag: "abc" }
    survives = false
    try
        survives = (getPrompts({ pathType: 2 }).count() = 0)
    catch e
        survives = false
    end try
    t.knownBug("ROKU-B04", "getPrompts raises when m.actions has no paths (it only checks m.actions)", survives)
    m.actions = invalid
end sub

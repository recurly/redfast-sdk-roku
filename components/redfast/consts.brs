' Copyright (C) 2023 Redfast Inc - All Rights Reserved
'
' Must not be copied and/or distributed without the express
' permission of Redfast Inc

function PromotionResult() as object
    m = {}
    ' Success codes
    m.ok = 1

    ' Error codes
    m.error = -100
    m.notApplicable = -101
    m.disabled = -102
    m.suppressed = -103

    ' Interactions
    m.impression = 100
    m.button1 = 101
    m.button2 = 102
    m.button3 = 103
    m.dismissed = 110
    m.timerExpired = 111
    m.holdout = 120
    return m
end function

function PathType() as object
    m = {}
    m.all = -1
    m.invisible = 1
    m.modal = 2
    m.horizontal = 5
    m.video = 6
    m.interstitial = 10
    m.bottomBanner = 13
    m.unknown = 0
    return m
end function

function ZoneType() as object
    m = {}
    m.billboard = "billboard"
    m.featured = "featured"
    m.rokuHorizontal = "roku-horizontal"
    return m
end function

function DeviceType() as object
    m = {}
    m.ios = "ios"
    m.android_os = "android_os"
    m.roku_os = "roku_os"
    m.unknown = "unknown"
    return m
end function

function ErrorMessage() as object
    m = {}
    m.invalid_action = "no action data available"
    return m
end function

function PrivacyConsentCategory() as object
    m = {}
    m.strictlyNecessary = "strictly_necessary"
    m.performance = "performance"
    m.functional = "functional"
    m.targeting = "targeting"
    return m
end function

function copyArray(arr as object) as object
    copy = []
    if arr <> invalid
        for each item in arr
            copy.push(item)
        end for
    end if
    return copy
end function

function getKeyValuePair(components as string) as object
    keyValue = components
    remain = ""
    index = Instr(1, components, "&")
    if index <> 0
        keyValue = Left(components, index - 1)
        remain = Right(components, Len(components) - index)
    end if
    index = Instr(1, keyValue, "=")
    if index = 0
        return invalid
    end if
    return { key: Left(keyValue, index - 1), value: Right(keyValue, Len(keyValue) - index), remain: remain }
end function

function parseKeyValuePair(components as string) as object
    result = {}
    continue = true
    while continue
        if components <> "" or components <> invalid
            keyValue = getKeyValuePair(components)
            if keyValue = invalid
                continue = false
            else
                result.AddReplace(keyValue.key, keyValue.value)
                components = keyValue.remain
            end if
        else
            continue = false
        end if
    end while
    return result
end function

function pxToInteger(pxString as string) as integer
    if pxString.Instr("px") > 0
        left = pxString.Left(pxString.Len() - 2)
        return left.toInt()
    end if
    return 0
end function

function pxToFloat(pxString as string) as float
    if pxString.Instr("px") > 0
        left = pxString.Left(pxString.Len() - 2)
        return left.toFloat()
    else
        return pxString.toFloat()
    end if
end function

function preparePromptResult(resultObj as object, path as object) as object
    if path <> invalid
        resultObj.promptMeta = {}
        resultObj.promptMeta.promptName = path.name
        resultObj.promptMeta.promptID = path.id
        resultObj.promptMeta.promptVariationName = path.action_group_name
        resultObj.promptMeta.promptVariationID = path.action_group_id
        resultObj.promptMeta.promptExperimentName = path.experiment_name
        resultObj.promptMeta.promptExperimentID = path.experiment_id
        resultObj.promptMeta.promptType = path.path_type

        allCodes = PromotionResult()
        if resultObj.code = allCodes.button1
            resultObj.promptMeta.buttonLabel = path.actions.rf_retention_button1_text
        else if resultObj.code = allCodes.button2
            resultObj.promptMeta.buttonLabel = path.actions.rf_retention_button2_text
        else if resultObj.code = allCodes.button3
            resultObj.promptMeta.buttonLabel = path.actions.rf_retention_button3_text
        end if
    end if

    return resultObj
end function
' ---- Survey option order randomization (AIENG-29 / epic AIENG-24) ----
' When a survey is authored with rf_retention_survey_randomize_option_order =
' "true", each end user sees the options in a randomized order that must stay
' consistent for the session (channel lifetime on Roku: the state lives in the
' m scope of the calling component, which for surveys is PromotionManager) and
' may reshuffle on the next session. The rendered order is reported back on
' every survey interaction as survey_option_order — a comma-separated list of
' 1-based authored positions, e.g. "5,3,2,4,1" means the fifth authored option
' was displayed first — so the server can reconstruct what the end user saw.
' Randomization only changes the DISPLAY order: the option value reported on
' accept stays the authored value of the option the user actually selected.

function IsSurveyRandomized(actions as object) as boolean
    return actions <> invalid and actions.Lookup("rf_retention_survey_randomize_option_order") = "true"
end function

' Fisher-Yates over authored positions 1..total. Rnd(i) is inclusive 1..i,
' which is exactly the Fisher-Yates bound for the descending pass.
function SurveyShuffledPositions(total as integer) as object
    order = []
    for i = 1 to total
        order.push(i)
    end for
    for i = total to 2 step -1
        j = Rnd(i)
        tmp = order[i - 1]
        order[i - 1] = order[j - 1]
        order[j - 1] = tmp
    end for
    return order
end function

' Cached accessor over the calling component's m scope: returns the rendered
' order for pathId+userId, generating (and storing) it on first call in the
' session. Anything read back is validated against the current optionsTotal
' and regenerated on mismatch (e.g. the merchant changed the survey), so a
' stale cache can never produce an inconsistent order.
function GetSurveyRenderedOrder(pathId as string, userId as string, optionsTotal as integer) as object
    if type(m.surveyOrderCache) <> "roAssociativeArray"
        m.surveyOrderCache = {}
    end if
    key = "survey_order_" + pathId + "_" + userId
    cached = m.surveyOrderCache.Lookup(key)
    if cached <> invalid and cached.count() = optionsTotal
        seen = {}
        valid = true
        for each position in cached
            if position < 1 or position > optionsTotal or seen.Lookup(position.toStr()) <> invalid
                valid = false
                exit for
            end if
            seen[position.toStr()] = true
        end for
        if valid
            return cached
        end if
    end if
    order = SurveyShuffledPositions(optionsTotal)
    m.surveyOrderCache[key] = order
    return order
end function

' Authoring guard: the option count lives in the actions as a string and is
' absent on malformed authoring; toInt() on a missing key would throw. Floors
' at 1 so the dialog always has a focusable button (pre-branch behavior: the
' static option1 node existed regardless). No upper clamp — rendering whatever
' was authored is harmless; the AIENG-24 "up to 10" contract lives in the
' Pulse authoring UI, not here.
function GetSurveyOptionsTotal(actions as object) as integer
    total = 0
    if actions <> invalid and actions.Lookup("rf_retention_survey_options_total") <> invalid
        total = actions.Lookup("rf_retention_survey_options_total").toInt()
    end if
    if total < 1 then total = 1
    return total
end function

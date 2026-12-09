' Copyright (C) 2023 Redfast Inc - All Rights Reserved
'
' Must not be copied and/or distributed without the express
' permission of Redfast Inc

sub init()
    m.rf_settings_bg_image = m.top.findNode("rf_settings_bg_image")
    m.rf_retention_title = m.top.findNode("rf_retention_title")
    m.rf_retention_message = m.top.findNode("rf_retention_message")
    m.buttonRoot = m.top.findNode("buttonRoot")
    m.options = []
    m.currentButton = 0
    m.totalButtons = 1
    m.countDown = m.top.findNode("countDown")
    m.result = PromotionResult()
    m.initialGrabFocus = false
    m.localStorage = CreateLocalStorage()
end sub

function callApi(params)
    action = createObject("RoSGNode", "PromotionApi")
    action.appId = m.appId
    action.userId = m.userId
    action.deviceType = m.deviceType
    if m.anonymous_user_id <> invalid
        action.anonymous_user_id = m.anonymous_user_id
    end if
    action.callFunc("fireEvent", params)
end function

' Builds the option buttons dynamically (up to MAX_SURVEY_OPTIONS) instead of
' relying on static option1..option5 nodes, so a 10-option survey renders fully.
' Children are removed first because a dialog node could be reused across
' showModal calls within the same component instance.
sub BuildOptionButtons(totalOptions as integer)
    for i = m.buttonRoot.getChildCount() - 1 to 0 step -1
        m.buttonRoot.removeChildAtIndex(i)
    end for
    m.options = []
    for i = 1 to totalOptions
        optNode = m.buttonRoot.createChild("CtaButton")
        optNode.id = "option" + i.toStr()
        m.options.push(optNode)
    end for
end sub

' Computes the button metrics for the option stack so every option fits in a
' single view (AIENG-24: no pagination or scrolling). Starts from the authored
' font size and the default 20px gap; when the stack would overflow the
' available height, it shrinks the gap first, then the button height, and
' finally derives a smaller CTA font (cloned from the configured one, floored
' at 14) so the label still fits the shorter button.
' Returns { buttonHeight, gap, font }.
function ComputeOptionLayout(totalOptions as integer, fontSize as integer) as object
    if m.modalIsInterstitial = true
        availableHeight = 1080 - 250 - 60
    else
        availableHeight = m.rf_settings_bg_image.height - 250 - 60
    end if
    if availableHeight < 100
        availableHeight = 100
    end if
    buttonHeight = fontSize + 20
    gap = 20
    pitch = buttonHeight + gap
    if pitch * totalOptions > availableHeight
        pitch = Int(availableHeight / totalOptions)
        if pitch < buttonHeight + 4
            buttonHeight = pitch - 4
        end if
        gap = pitch - buttonHeight
        if gap < 4
            gap = 4
        end if
        if buttonHeight < fontSize + 4
            configuredFont = m.top.fonts.ctaFont
            scaledSize = Int(fontSize * buttonHeight / (fontSize + 20))
            if scaledSize < 14
                scaledSize = 14
            end if
            compactFont = CreateObject("roSGNode", "Font")
            compactFont.uri = configuredFont.uri
            compactFont.size = scaledSize
            return { buttonHeight: buttonHeight, gap: gap, font: compactFont }
        end if
    end if
    return { buttonHeight: buttonHeight, gap: gap, font: m.top.fonts.ctaFont }
end function

sub showModal(params as object)
    m.appId = params.appId
    m.userId = params.userId
    m.deviceType = params.deviceType
    m.anonymous_user_id = params.anonymous_user_id
    path = params.path
    m.currentPath = path

    pathTypes = PathType()
    if path.path_type = pathTypes.interstitial
        m.modalIsInterstitial = true
        m.rf_settings_bg_image.width = 1920
        m.rf_settings_bg_image.height = 1080
        m.rf_settings_bg_image.translation = [0, 0]
    else
        m.modalIsInterstitial = false
        mulitplier = 0.6
        if path.actions.rf_settings_pop_up_size = "large"
            mulitplier = 0.9
        else if path.actions.rf_settings_pop_up_size = "medium"
            mulitplier = 0.75
        end if
        tvOSHeightMultiplier = 0.75

        m.rf_settings_bg_image.width = 1080 * mulitplier
        m.rf_settings_bg_image.height = 1080 * mulitplier * tvOSHeightMultiplier
        m.rf_settings_bg_image.translation = [(1920 - m.rf_settings_bg_image.width) / 2, (1080 - m.rf_settings_bg_image.height) / 2]
        m.countDown.translation = [40, m.rf_settings_bg_image.height - 100]
    end if

    m.rf_settings_bg_image.uri = path.actions.rf_settings_bg_image_roku_os_tv_composite

    totalOptions = path.actions.rf_retention_survey_options_total.toInt()
    m.totalButtons = totalOptions
    fontSize = path.actions.rf_retention_survey_options_font_size.replace("px", "").toInt()

    ' Rendered order: when randomization is enabled, PromotionManager computed
    ' (and cached for the session) the displayed order of authored positions;
    ' here it drives the render AND the survey_option_order reported on every
    ' interaction. Without it, options render in authored order and no order
    ' is reported.
    m.positionByIndex = []
    m.surveyOptionOrder = invalid
    if params.rendered_order <> invalid and params.rendered_order.count() = totalOptions and totalOptions >= 2
        m.positionByIndex.append(params.rendered_order)
        m.surveyOptionOrder = params.rendered_order.join(",")
    else
        for i = 1 to totalOptions
            m.positionByIndex.push(i)
        end for
    end if

    layout = ComputeOptionLayout(totalOptions, fontSize)
    buttonHeight = layout.buttonHeight
    buttonWidth = m.rf_settings_bg_image.width - 80
    BuildOptionButtons(totalOptions)
    for i = 1 to totalOptions
        optNode = m.options[i - 1]
        authoredPosition = m.positionByIndex[i - 1]
        optNode.label = path.actions["rf_retention_survey_option_" + authoredPosition.toStr() + "_label"]
        optNode.width = buttonWidth
        optNode.height = buttonHeight
        optNode.translation = [0, (buttonHeight + layout.gap) * (i - 1)]
        optNode.textColor = path.actions.button1_text_color
        optNode.textHighlightedColor = path.actions.button1_highlight_color
        optNode.bgColor = path.actions.button1_bg_color
        optNode.bgHighlightedColor = path.actions.button1_focus_bg_color
        optNode.font = layout.font
        optNode.ObserveField("buttonSelected", "onAccept")
    end for
    m.currentButton = 0
    m.options[0].setFocus(true)
    m.buttonRoot.width = buttonWidth
    m.buttonRoot.height = (buttonHeight + layout.gap) * totalOptions - layout.gap
    m.buttonRoot.translation = [40, 250]

    if path.actions.rf_settings_close_seconds <> invalid and path.actions.rf_settings_close_seconds <> ""
        m.timerCounter = path.actions.rf_settings_close_seconds.toInt()
        if m.timerCounter > 0
            m.countDown.visible = (path.actions.rf_settings_hide_timer_text <> "true")
            m.countDown.color = path.actions.rf_settings_timer_font_color
            m.countDown.text = m.timerCounter.toStr() + "s"
            m.countDown.font = m.top.fonts.timeoutFont
            m.countDown.translation = [m.rf_settings_bg_image.width - 50, 0]
            m.timer = createObject("RoSGNode", "Timer")
            m.timer.duration = 1
            m.timer.observeField("fire", "onTimer")
            m.timer.repeat = true
            m.timer.control = "start"
        end if
    end if

    callApi({ event: "impression", pathId: path.id, actionGroupId: path.action_group_id, survey_option_order: m.surveyOptionOrder })
end sub

sub onTimer()
    m.timerCounter -= 1
    m.countDown.text = m.timerCounter.toStr() + "s"
    if m.initialGrabFocus = false
        m.options[0].setFocus(true)
        m.initialGrabFocus = true
    end if
    if m.timerCounter = 0
        m.timer.unobserveField("fire")
        m.timer.control = "stop"
        m.top.result = preparePromptResult({
            code: m.result.timerExpired,
            meta: m.currentPath.actions.rf_metadata
        }, m.currentPath)
        callApi({ event: "dismiss", pathId: m.currentPath.id, actionGroupId: m.currentPath.action_group_id, reason: "timeout", survey_option_order: m.surveyOptionOrder })
        m.localStorage.createNewOverlayKey(m.currentPath.id, m.currentPath.actions.rf_settings_timeout_interval)
    end if
end sub

sub onAccept()
    if (m.timer <> invalid)
        m.timer.unobserveField("fire")
        m.timer.control = "stop"
    end if
    m.countDown.visible = false
    ' The selected DISPLAY row maps back to its authored position, so the
    ' reported value (and connector targeting) stays the authored option's
    ' regardless of the shuffled order.
    authoredPosition = m.positionByIndex[m.currentButton]
    selectedValue = m.currentPath.actions["rf_retention_survey_option_" + authoredPosition.toStr() + "_value"]

    callApi({ event: "goal", pathId: m.currentPath.id, actionGroupId: m.currentPath.action_group_id, surveySelection: selectedValue, survey_option_order: m.surveyOptionOrder })
    m.localStorage.createNewOverlayKey(m.currentPath.id, m.currentPath.actions.rf_settings_accept_interval)
    m.top.result = preparePromptResult({
        code: m.result.button1,
        roku: m.currentPath.actions.rf_settings_roku_product_id,
        deeplink: parseKeyValuePair(m.currentPath.actions.rf_settings_deeplink),
        meta: m.currentPath.actions.rf_metadata
    }, m.currentPath)
end sub

function onKeyEvent(key as string, pressed as boolean) as boolean
    if key = "up" and pressed
        if m.currentButton > 0
            m.currentButton = m.currentButton - 1
        end if
    else if key = "down" and pressed
        if m.currentButton + 1 < m.totalButtons
            m.currentButton = m.currentButton + 1
        end if
    else if key = "back" and pressed
        if m.timer <> invalid
            m.timer.control = "stop"
        end if
        callApi({ event: "dismiss", pathId: m.currentPath.id, actionGroupId: m.currentPath.action_group_id, reason: "dismiss", survey_option_order: m.surveyOptionOrder })
        m.localStorage.createNewOverlayKey(m.currentPath.id, m.currentPath.actions.rf_settings_dismiss_interval)
        m.top.result = preparePromptResult({
            code: m.result.dismissed,
            meta: m.currentPath.actions.rf_metadata
        }, m.currentPath)
    end if

    if (key = "up" or key = "down") and pressed
        if m.currentButton >= 0 and m.currentButton < m.options.count()
            m.options[m.currentButton].setFocus(true)
        end if
    end if
    return true
end function
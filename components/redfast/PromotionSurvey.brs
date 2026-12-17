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

' Option buttons are created at runtime instead of declared statically, so a
' survey supports however many options it was authored with (AIENG-24: up to
' 10) without an XML node per option. The removal loop is defensive only: the
' manager creates a fresh dialog per display, so the list is empty in
' practice.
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

sub showModal(params as object)
    m.appId = params.appId
    m.userId = params.userId
    m.deviceType = params.deviceType
    m.anonymous_user_id = params.anonymous_user_id
    path = params.path
    m.currentPath = path

    pathTypes = PathType()
    if path.path_type = pathTypes.interstitial
        ' interstitial
        m.rf_settings_bg_image.width = 1920
        m.rf_settings_bg_image.height = 1080
        m.rf_settings_bg_image.translation = [0, 0]
    else
        ' popup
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

    totalOptions = GetSurveyOptionsTotal(path.actions)
    m.totalButtons = totalOptions
    fontSize = path.actions.rf_retention_survey_options_font_size.replace("px", "").toInt()
    buttonHeight = fontSize + 20
    buttonWidth = m.rf_settings_bg_image.width - 80

    ' Rendered order (AIENG-29): when randomization is enabled, the manager
    ' computed the displayed order of authored positions; here it decides which
    ' label each button row shows and the row -> authored position mapping used
    ' on accept. Without it, rows render in authored order and no order is
    ' reported.
    m.positionByIndex = []
    m.surveyOptionOrder = invalid
    if params.rendered_order <> invalid and params.rendered_order.count() = totalOptions and totalOptions >= 2
        m.positionByIndex.append(params.rendered_order)
        ' roArray.Join only accepts string elements; build the comma-separated
        ' authored-position list manually from the integer positions.
        orderStr = ""
        for i = 0 to params.rendered_order.count() - 1
            if i > 0 then orderStr += ","
            orderStr += params.rendered_order[i].toStr()
        end for
        if orderStr <> ""
            m.surveyOptionOrder = orderStr
        end if
    else
        for i = 1 to totalOptions
            m.positionByIndex.push(i)
        end for
    end if

    BuildOptionButtons(totalOptions)
    for i = 1 to totalOptions
        optNode = m.options[i - 1]
        authoredPosition = m.positionByIndex[i - 1]
        optNode.label = path.actions["rf_retention_survey_option_" + authoredPosition.toStr() + "_label"]
        optNode.width = buttonWidth
        optNode.height = buttonHeight
        optNode.translation = [0, (buttonHeight + 20) * (i - 1)]
        optNode.textColor = path.actions.button1_text_color
        optNode.textHighlightedColor = path.actions.button1_highlight_color
        optNode.bgColor = path.actions.button1_bg_color
        optNode.bgHighlightedColor = path.actions.button1_focus_bg_color
        optNode.font = m.top.fonts.ctaFont
        optNode.ObserveField("buttonSelected", "onAccept")
    end for
    m.currentButton = 0
    ' Belt-and-suspenders for the render-fast case; GrabOptionFocus below is
    ' the reliable path (the immediate grab can be dropped pre-render).
    if m.options.count() > 0
        m.options[0].setFocus(true)
    end if
    m.buttonRoot.width = buttonWidth
    m.buttonRoot.height = (buttonHeight + 20) * totalOptions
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

    if m.timer = invalid or m.timer.control <> "start"
        m.focusGrabTimer = createObject("RoSGNode", "Timer")
        m.focusGrabTimer.duration = 1
        m.focusGrabTimer.repeat = false
        m.focusGrabTimer.observeField("fire", "GrabOptionFocus")
        m.focusGrabTimer.control = "start"
    end if

    callApi({ event: "impression", pathId: path.id, actionGroupId: path.action_group_id, survey_option_order: m.surveyOptionOrder })
end sub

' Same focus grab onTimer has always done, but for surveys WITHOUT a countdown:
' the dialog is not yet rendered when showModal runs (it is triggered from the
' tree-change observer that inserts it), so the immediate setFocus can be
' dropped and the dialog is left without a focused button — unreachable by
' remote. The timer lands the grab after render, matching the timing that
' already works on the countdown path.
sub GrabOptionFocus()
    m.focusGrabTimer.unobserveField("fire")
    m.focusGrabTimer.control = "stop"
    if m.options.count() > 0
        m.options[m.currentButton].setFocus(true)
    end if
end sub

sub onTimer()
    m.timerCounter -= 1
    m.countDown.text = m.timerCounter.toStr() + "s"
    if m.initialGrabFocus = false and m.options.count() > 0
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
        ' No survey_input_value here (AIENG-33): Roku surveys have no
        ' committed-selection state — pressing OK submits immediately (onAccept),
        ' so at timeout/dismiss there is never an unreported selection to send.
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
        ' Same as timeout: no committed selection exists to report.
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

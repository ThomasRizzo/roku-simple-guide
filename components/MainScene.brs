sub init()
    m.statusLabel = m.top.findNode("statusLabel")
    m.channelList = m.top.findNode("channelList")
    m.infoOverlay = m.top.findNode("infoOverlay")
    m.infoBodyLabel = m.top.findNode("infoBodyLabel")
    m.videoPlayer = m.top.findNode("videoPlayer")

    m.bridgeUrl = ""
    m.channels = []
    m.tuneTask = invalid
    m.programTask = invalid

    m.channelList.observeField("itemSelected", "onChannelSelected")
    m.videoPlayer.observeField("state", "onVideoStateChanged")
    m.programTimer = m.top.findNode("programTimer")
    m.programTimer.observeField("fire", "refreshPrograms")

    loadConfig()
    m.programTimer.control = "start"
    m.channelList.setFocus(true)
end sub

sub loadConfig()
    raw = ReadAsciiFile("pkg:/config/channels.json")
    if raw = invalid or Len(raw) = 0
        setStatus("Could not read pkg:/config/channels.json", "#f87171")
        return
    end if

    cfg = ParseJson(raw)
    if cfg = invalid or type(cfg) <> "roAssociativeArray"
        setStatus("Invalid JSON in config/channels.json", "#f87171")
        return
    end if

    if cfg.bridgeUrl <> invalid
        m.bridgeUrl = cfg.bridgeUrl
    else
        m.bridgeUrl = ""
    end if

    listContent = CreateObject("roSGNode", "ContentNode")
    m.channels = []

    if cfg.channels <> invalid and type(cfg.channels) = "roArray"
        for each ch in cfg.channels
            if type(ch) = "roAssociativeArray"
                numStr = ""
                if ch.number <> invalid
                    if type(ch.number) = "roString" or type(ch.number) = "String"
                        numStr = ch.number
                    else
                        numStr = Str(ch.number).Trim()
                    end if
                end if

                nameStr = "Channel"
                if ch.name <> invalid then nameStr = ch.name
                subStr = ""
                if ch.subtitle <> invalid then subStr = ch.subtitle
                streamStr = ""
                if ch.streamUrl <> invalid then streamStr = ch.streamUrl

                itemNode = listContent.createChild("ContentNode")
                itemNode.title = nameStr
                itemNode.description = subStr
                itemNode.addFields({
                    channelNumber: numStr,
                    streamUrl: streamStr
                })

                m.channels.push({
                    number: numStr,
                    name: nameStr,
                    subtitle: subStr,
                    streamUrl: streamStr
                })
            end if
        end for
    end if

    m.channelList.content = listContent
    updateInfoText()

    if m.channels.Count() = 0
        setStatus("No channels found in config/channels.json", "#f87171")
    else
        setStatus("Press OK to watch  (" + Str(m.channels.Count()).Trim() + " channels ready)", "#facc15")
    end if
    refreshPrograms()
end sub

sub refreshPrograms()
    if m.bridgeUrl = "" then return
    if m.programTask <> invalid and m.programTask.state = "run"
        return
    end if

    m.programTask = CreateObject("roSGNode", "ProgramsTask")
    m.programTask.bridgeUrl = m.bridgeUrl
    m.programTask.observeField("ok", "onPrograms")
    m.programTask.control = "RUN"
end sub

sub onPrograms()
    if m.programTask = invalid or m.programTask.ok <> true then return
    programs = m.programTask.programs
    if programs = invalid then return
    content = m.channelList.content
    if content = invalid then return

    for i = 0 to content.getChildCount() - 1
        node = content.getChild(i)
        num = node.channelNumber
        if num <> invalid and programs.DoesExist(num)
            line = programs[num]
            if line <> invalid and line <> ""
                node.description = line
            end if
        end if
    end for
end sub

sub updateInfoText()
    bridgeDisplay = m.bridgeUrl
    if bridgeDisplay = "" then bridgeDisplay = "(not configured)"
    m.infoBodyLabel.text = "LAN Bridge URL: " + bridgeDisplay + Chr(10) + Chr(10) + "Channels loaded: " + Str(m.channels.Count()).Trim() + Chr(10) + "Config file: pkg:/config/channels.json"
end sub

sub setStatus(text as string, colorHex as string)
    m.statusLabel.text = text
    m.statusLabel.color = colorHex
end sub

sub onChannelSelected()
    idx = m.channelList.itemSelected
    if idx < 0 or idx >= m.channels.Count() then return

    ch = m.channels[idx]
    if ch.streamUrl <> ""
        playDirectStream(ch)
    else
        tuneViaBridge(ch)
    end if
end sub

sub playDirectStream(ch as object)
    setStatus("Starting stream: " + ch.number + " - " + ch.name + "...", "#facc15")

    videoContent = CreateObject("roSGNode", "ContentNode")
    videoContent.url = ch.streamUrl
    videoContent.title = ch.name
    if Instr(1, LCase(ch.streamUrl), ".m3u8") > 0
        videoContent.streamFormat = "hls"
    else
        videoContent.streamFormat = "mp4"
    end if

    m.videoPlayer.content = videoContent
    m.videoPlayer.visible = true
    m.videoPlayer.setFocus(true)
    m.videoPlayer.control = "play"
end sub

sub stopDirectStream()
    m.videoPlayer.control = "stop"
    m.videoPlayer.visible = false
    m.videoPlayer.content = invalid
    m.channelList.setFocus(true)
    setStatus("Press OK to watch", "#facc15")
end sub

sub onVideoStateChanged()
    state = m.videoPlayer.state
    if state = "error"
        errMsg = "Could not play stream"
        if m.videoPlayer.errorMsg <> invalid and m.videoPlayer.errorMsg <> ""
            errMsg = "Stream error: " + m.videoPlayer.errorMsg
        end if
        stopDirectStream()
        setStatus(errMsg, "#f87171")
    else if state = "finished"
        stopDirectStream()
    end if
end sub

sub tuneViaBridge(ch as object)
    setStatus("Tuning to " + ch.number + " - " + ch.name + "...", "#facc15")

    if m.tuneTask <> invalid
        m.tuneTask.unobserveField("result")
        m.tuneTask.control = "STOP"
    end if

    m.tuneTask = CreateObject("roSGNode", "TuneTask")
    m.tuneTask.bridgeUrl = m.bridgeUrl
    m.tuneTask.channelNumber = ch.number
    m.tuneTask.channelName = ch.name
    m.tuneTask.observeField("result", "onTuneResult")
    m.tuneTask.control = "RUN"
end sub

sub onTuneResult()
    if m.tuneTask = invalid then return
    res = m.tuneTask.result
    if res = invalid then return

    if res.ok = true
        setStatus(res.message, "#4ade80")
    else
        setStatus(res.message, "#f87171")
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false

    if m.videoPlayer.visible
        if key = "back"
            stopDirectStream()
            return true
        end if
        return false
    end if

    if m.infoOverlay.visible
        if key = "back" or key = "options"
            m.infoOverlay.visible = false
            m.channelList.setFocus(true)
            return true
        else if key = "OK"
            m.infoOverlay.visible = false
            loadConfig()
            m.channelList.setFocus(true)
            return true
        end if
        return true
    end if

    if key = "options"
        updateInfoText()
        m.infoOverlay.visible = true
        m.infoOverlay.setFocus(true)
        return true
    end if

    return false
end function

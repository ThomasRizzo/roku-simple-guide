sub init()
    m.top.functionName = "executeTune"
end sub

sub executeTune()
    baseUrl = m.top.bridgeUrl
    if baseUrl = invalid then baseUrl = ""
    baseUrl = baseUrl.Trim()

    while Right(baseUrl, 1) = "/"
        baseUrl = Left(baseUrl, Len(baseUrl) - 1)
    end while

    chNum = m.top.channelNumber
    if chNum = invalid then chNum = ""
    chNum = chNum.Trim()

    chName = m.top.channelName
    if chName = invalid then chName = ""

    if baseUrl = ""
        m.top.result = {
            ok: false,
            statusCode: 0,
            channelNumber: chNum,
            channelName: chName,
            message: "No bridgeUrl configured in config/channels.json"
        }
        return
    end if

    transfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    transfer.SetMessagePort(port)
    transfer.RetainBodyOnError(true)
    transfer.AddHeader("Content-Type", "application/json")

    if Left(LCase(baseUrl), 8) = "https://"
        transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        transfer.InitClientCertificates()
    end if

    url = baseUrl + "/api/tune/" + transfer.Escape(chNum)
    transfer.SetUrl(url)

    started = transfer.AsyncPostFromString("{}")
    if not started
        m.top.result = {
            ok: false,
            statusCode: 0,
            channelNumber: chNum,
            channelName: chName,
            message: "Could not start request to " + baseUrl
        }
        return
    end if

    msg = wait(8000, port)
    if msg = invalid
        transfer.AsyncCancel()
        m.top.result = {
            ok: false,
            statusCode: 0,
            channelNumber: chNum,
            channelName: chName,
            message: "Bridge did not respond at " + baseUrl
        }
        return
    end if

    if type(msg) = "roUrlEvent"
        code = msg.GetResponseCode()
        body = msg.GetString()
        if code >= 200 and code < 300
            parsed = invalid
            if body <> invalid and Len(body) > 0
                parsed = ParseJson(body)
            end if
            if parsed <> invalid and type(parsed) = "roAssociativeArray" and parsed.ok = false
                errText = "Bridge rejected channel " + chNum
                if parsed.error <> invalid then errText = parsed.error
                m.top.result = {
                    ok: false,
                    statusCode: code,
                    channelNumber: chNum,
                    channelName: chName,
                    message: errText
                }
            else
                m.top.result = {
                    ok: true,
                    statusCode: code,
                    channelNumber: chNum,
                    channelName: chName,
                    message: "Tuned to " + chNum + " - " + chName
                }
            end if
        else
            errMsg = "Bridge unreachable (" + Str(code).Trim() + ") at " + baseUrl
            if body <> invalid and Len(body) > 0
                parsedErr = ParseJson(body)
                if parsedErr <> invalid and type(parsedErr) = "roAssociativeArray" and parsedErr.error <> invalid
                    errMsg = "Bridge error: " + parsedErr.error
                end if
            end if
            m.top.result = {
                ok: false,
                statusCode: code,
                channelNumber: chNum,
                channelName: chName,
                message: errMsg
            }
        end if
    else
        m.top.result = {
            ok: false,
            statusCode: 0,
            channelNumber: chNum,
            channelName: chName,
            message: "Unexpected network response from " + baseUrl
        }
    end if
end sub

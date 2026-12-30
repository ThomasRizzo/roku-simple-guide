sub init()
    m.top.functionName = "fetchPrograms"
end sub

sub fetchPrograms()
    baseUrl = m.top.bridgeUrl
    if baseUrl = invalid then baseUrl = ""
    baseUrl = baseUrl.Trim()
    while Right(baseUrl, 1) = "/"
        baseUrl = Left(baseUrl, Len(baseUrl) - 1)
    end while

    if baseUrl = ""
        m.top.programs = {}
        m.top.ok = false
        return
    end if

    transfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    transfer.SetMessagePort(port)
    transfer.RetainBodyOnError(true)
    transfer.SetUrl(baseUrl + "/api/programs")

    if not transfer.AsyncGetToString()
        m.top.programs = {}
        m.top.ok = false
        return
    end if

    msg = wait(12000, port)
    programs = {}
    ok = false
    if msg <> invalid and type(msg) = "roUrlEvent"
        code = msg.GetResponseCode()
        body = msg.GetString()
        if code >= 200 and code < 300 and body <> invalid
            parsed = ParseJson(body)
            if parsed <> invalid and type(parsed) = "roAssociativeArray" and parsed.ok = true and parsed.programs <> invalid
                for each item in parsed.programs
                    if type(item) = "roAssociativeArray" and item.number <> invalid and item.line <> invalid
                        programs[item.number] = item.line
                    end if
                end for
                ok = true
            end if
        end if
    else if msg = invalid
        transfer.AsyncCancel()
    end if

    m.top.programs = programs
    m.top.ok = ok
end sub

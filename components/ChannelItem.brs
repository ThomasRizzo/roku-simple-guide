sub init()
    m.cardBorder = m.top.findNode("cardBorder")
    m.cardBg = m.top.findNode("cardBg")
    m.badgeBg = m.top.findNode("badgeBg")
    m.numberLabel = m.top.findNode("numberLabel")
    m.nameLabel = m.top.findNode("nameLabel")
    m.subtitleLabel = m.top.findNode("subtitleLabel")
    m.actionPill = m.top.findNode("actionPill")
    m.actionLabel = m.top.findNode("actionLabel")
    applyFocusStyle(false)
end sub

sub onItemContentChanged()
    if m.observedItem <> invalid
        m.observedItem.unobserveField("description")
        m.observedItem = invalid
    end if

    item = m.top.itemContent
    if item = invalid then return

    m.observedItem = item
    item.observeField("description", "applyItemText")
    applyItemText()
end sub

sub applyItemText()
    item = m.top.itemContent
    if item = invalid then return
    m.numberLabel.text = item.channelNumber
    m.nameLabel.text = item.title
    m.subtitleLabel.text = item.description
end sub

sub onFocusChanged()
    focused = m.top.itemHasFocus or (m.top.focusPercent >= 0.5)
    applyFocusStyle(focused)
end sub

sub applyFocusStyle(focused as boolean)
    if focused
        m.cardBorder.color = "#facc15"
        m.cardBg.color = "#1e3a5f"
        m.badgeBg.color = "#facc15"
        m.numberLabel.color = "#0b1220"
        m.nameLabel.color = "#ffffff"
        m.subtitleLabel.color = "#fef08a"
        m.actionPill.visible = true
        m.actionLabel.visible = true
    else
        m.cardBorder.color = "#2b3d5c"
        m.cardBg.color = "#162238"
        m.badgeBg.color = "#243656"
        m.numberLabel.color = "#f8fafc"
        m.nameLabel.color = "#f8fafc"
        m.subtitleLabel.color = "#cbd5e1"
        m.actionPill.visible = false
        m.actionLabel.visible = false
    end if
end sub

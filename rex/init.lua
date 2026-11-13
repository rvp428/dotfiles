-- Add tmux muscle memory while keeping Rex's native Command shortcuts.
local directions = { h = "left", j = "down", k = "up", l = "right" }
for key, direction in pairs(directions) do
  rex.bind("ctrl+a>" .. key, "pane.focus", { direction = direction })
  rex.bind("alt+" .. key, "pane.focus", { direction = direction })
  rex.bind("ctrl+a>shift+" .. key, "pane.resize", { direction = direction, amount = 5 })
end

rex.bind("ctrl+a>ctrl+h", "client.tab.previous")
rex.bind("ctrl+a>ctrl+l", "client.tab.next")
rex.bind("ctrl+a>c", "client.tab.new")
rex.bind("ctrl+a>n", "client.tab.next")
rex.bind("ctrl+a>p", "client.tab.previous")
-- Rex matches unshifted keys: percent is Shift+5, quote is Shift+'.
rex.bind("ctrl+a>shift+5", "pane.split", { direction = "right" })
rex.bind("ctrl+a>shift+'", "pane.split", { direction = "down" })
rex.bind("ctrl+a>z", "pane.zoom")
rex.bind("ctrl+a>x", "pane.close")
rex.bind("ctrl+a>s", "session.switch")
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })

local marker = noctalia.getenv("XDG_RUNTIME_DIR") .. "/niri-record.time"
local started, pid
function update()
    if not started then return end
    if not noctalia.readFile("/proc/" .. pid .. "/comm") then
        started = nil
        barWidget.setVisible(false)
        noctalia.setUpdateInterval(60000)
        return
    end
    local t = math.max(0, math.floor((noctalia.nowMs() - started) / 1000))
    barWidget.setText(string.format("● %02d:%02d", math.floor(t / 60), t % 60))
end
local function sync()
    local raw = noctalia.readFile(marker) or ""
    local process, ms = raw:match("^(%d+) (%d+)")
    pid, started = process, tonumber(ms)
    barWidget.setVisible(started ~= nil)
    noctalia.setUpdateInterval(started and 1000 or 60000)
    update()
end
function onIpc(event, payload) sync() end
function onClick()
    if started then noctalia.runAsync({noctalia.expandPath("~/.local/bin/niri-record"), "stop"}, function() end) end
end
barWidget.setColor("#f0a9a3")
barWidget.setTooltip("Recording · Click to stop and save")
sync()

-- Tells the dock when mpv is playing: _SXN_PLAYING on mpv's window (and
-- _SXN_PLAYING, the name the session had until 2026-12-11), 1 while
-- playing, 0 while paused or idle. The dock turns a ring on the app's icon
-- while it's 1. X11 only (window-id).
local last

local function update()
  local wid = mp.get_property_number("window-id")
  if not wid then return end
  local playing = not mp.get_property_bool("pause", false)
    and not mp.get_property_bool("idle-active", false)
  local value = playing and "1" or "0"
  local key = wid .. ":" .. value
  if key == last then return end
  last = key
  -- xprop sets one property a call.
  for _, prop in ipairs({ "_SXN_PLAYING", "_SXN_PLAYING" }) do
    mp.command_native_async({
      name = "subprocess", playback_only = false,
      args = { "xprop", "-id", tostring(wid), "-f", prop, "32c",
               "-set", prop, value },
    }, function() end)
  end
end

mp.observe_property("pause", "bool", update)
mp.observe_property("idle-active", "bool", update)
mp.observe_property("window-id", "number", update)

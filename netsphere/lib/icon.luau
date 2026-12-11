--!nonstrict

-- Icon selection and rendering for Netsphere: built-in Tabler glyph, custom
-- glyph, or custom image (optionally tinted via ui.image colorize).

local I = {}

local DEFAULT = {
  wifi_strong = "wifi",
  wifi_medium = "wifi-2",
  wifi_weak = "wifi-1",
  wifi_disconnected = "wifi-0",
  ethernet = "sitemap",
  off = "wifi-off",
}

function I.slot(S)
  if S.mode == "wired" then return "ethernet" end
  if S.mode == "off" then return "off" end
  if not S.connected then return "wifi_disconnected" end
  local signal = S.signal or 100
  if signal >= 67 then return "wifi_strong" end
  if signal >= 34 then return "wifi_medium" end
  return "wifi_weak"
end

local function resolvePath(src)
  local p = src:gsub("^file://", "")
  p = p:gsub("%%(%x%x)", function(hex)
    return string.char(tonumber(hex, 16))
  end)
  p = noctalia.expandPath(p) or p
  if p:sub(1, 1) ~= "/" then
    local pdir = noctalia.pluginDir()
    if pdir then
      p = pdir .. "/" .. p
    end
  end
  return p
end

-- cfg: { glyphs = {slot = name}, images = {slot = path}, colorize, size }
function I.node(slot, cfg)
  local image = cfg.images and cfg.images[slot]
  if type(image) == "string" and image ~= "" then
    local path = resolvePath(image)
    return ui.image({
      key = "icon:" .. path,
      path = path,
      width = cfg.size,
      height = cfg.size,
      fit = "contain",
      colorize = cfg.colorize,
    })
  end

  local glyph = cfg.glyphs and cfg.glyphs[slot]
  if not glyph or glyph == "" then glyph = DEFAULT[slot] or "wifi" end
  return ui.glyph({ key = "icon:" .. glyph, name = glyph })
end

return I

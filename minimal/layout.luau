--!nonstrict
local common = require("./lib/common.luau")

local lastLayout = nil

local function formatCase(s, mode)
  if mode == "uppercase" then
    return s:upper()
  elseif mode == "lowercase" then
    return s:lower()
  end
  return s:sub(1, 1):upper() .. s:sub(2):lower()
end

local function draw()
  if not lastLayout then
    return
  end
  local mode = noctalia.getConfig("case") or "capitalize"
  local color = common.textColor()
  barWidget.render(common.tree(barWidget.isVertical(), color, formatCase(lastLayout, mode)))
  barWidget.setVisible(true)
end

function onConfigChanged()
  draw()
end

-- stays hidden until Umbriel reports a focused workspace
barWidget.setVisible(false)

noctalia.runStream("umbriel subscribe workspaces", function(line)
  local msg = noctalia.json.decode(line)
  if type(msg) ~= "table" or type(msg.data) ~= "table" then
    return
  end
  for _, ws in ipairs(msg.data) do
    if ws.focused and ws.layout then
      lastLayout = ws.layout
      draw()
      return
    end
  end
end)

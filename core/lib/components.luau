--!nonstrict

-- Reusable GNOME Quick Settings-inspired UI pieces for Core.
-- Color roles:
--   Panel surface : surface
--   Neutral btn   : surface_container / on_surface
--   Active btn    : primary / on_primary
--   Panel arrow   : on_primary_container / surface
--   Muted badge   : error / surface (or error glyph when transparent)
--   Any hover     : hover / on_hover

local C = {}

-- Ajuste rápido de altura dos botões abaixo do slider de brilho:
local QUICK_TILE_HEIGHT = 46 -- era 54
local SEGMENTED_HEIGHT = 34 -- era 38

local hovered = {}
C.onHover = nil

function C.clearHover()
	hovered = {}
end

local function setHovered(key: string, active: boolean)
	if hovered[key] ~= active then
		hovered[key] = active
		if C.onHover then
			C.onHover()
		end
	end
end

function C.radius(): number
	local setting = noctalia.getSetting("shell.corner_radius_scale")
	local factor = (setting ~= nil) and tonumber(setting) or 1.0
	return math.floor(8 * factor + 0.5)
end

local function getBoolSetting(path: string, defaultVal: boolean): boolean
	local val = noctalia.getSetting(path)
	if val == nil then
		return defaultVal
	end
	return val == true
end

local function btnBorder(active: boolean?, isHovered: boolean): (string?, number?)
	if isHovered then
		return nil, nil
	end
	if not getBoolSetting("shell.button_borders", false) then
		return nil, nil
	end
	return active and "primary" or "outline_variant", 1
end

-- Compact square icon button (header actions, slider icons and panel arrows).
-- a: key, glyph, size, boxSize, state ("neutral"|"active"|"muted"), transparent, onClick, tooltip
function C.iconButton(a)
	local boxSize = a.boxSize or 34
	local isHovered = a.onClick ~= nil and hovered[a.key] == true
	local state = a.state or "neutral"
	local transparent = a.transparent == true

	local fill = transparent and "#00000000" or "surface_container"
	local fg = "on_surface"

	if state == "active" then
		if transparent then
			fg = "primary"
		else
			fill = "primary"
			fg = "on_primary"
		end
	elseif state == "muted" then
		if transparent then
			fg = "error"
		else
			fill = "error"
			fg = "surface"
		end
	end

	if isHovered then
		fill = "hover"
		fg = "on_hover"
	end

	local bColor, bWidth = nil, nil
	if not transparent then
		bColor, bWidth = btnBorder(state == "active", isHovered)
	end

	return ui.row({
		key = a.key,
		width = boxSize,
		height = boxSize,
		radius = C.radius(),
		fill = fill,
		border = bColor,
		borderWidth = bWidth,
		align = "center",
		justify = "center",
		tooltip = a.tooltip,
		onClick = a.onClick,
		onHover = a.onClick and function(st)
			setHovered(a.key, st == "true")
		end or nil,
	}, {
		ui.glyph({
			name = a.glyph,
			size = a.size or 18,
			color = fg,
		}),
	})
end

-- Header: avatar + user name (left); battery symbol + settings/session/close (right).
-- a: user, batteryGlyph, batteryColor, batteryTooltip, tips, onSettings, onSession, onClose
function C.header(a)
	local circularAvatar = getBoolSetting("shell.circular_avatar", true)
	local showClose = getBoolSetting("shell.show_close_buttons", true)
	local showSettings = noctalia.getConfig("hide_settings_button") ~= true
	local showSession = noctalia.getConfig("hide_session_button") ~= true
	local avatarPath = noctalia.getSetting("shell.avatar_path")
	local avatarSize = 42
	local avatarRadius = circularAvatar and 20 or C.radius()
	local buttonSize = 16

	local avatar
	local path = avatarPath and noctalia.expandPath(avatarPath)
	if path and noctalia.fileExists(path) then
		avatar = ui.image({
			key = "avatar",
			path = path,
			width = avatarSize,
			height = avatarSize,
			fit = "cover",
			radius = avatarRadius,
		})
	else
		avatar = ui.row({
			key = "avatar",
			width = avatarSize,
			height = avatarSize,
			align = "center",
			justify = "center",
			fill = "surface_container",
			radius = avatarRadius,
		}, {
			ui.glyph({ name = "user", size = 20, color = "on_surface" }),
		})
	end

	local items = {
		avatar,
		ui.label({
			key = "header-user",
			text = " " .. a.user,
			fontSize = 16,
			fontWeight = "bold",
			color = "on_surface",
			flexGrow = 1,
			maxLines = 1,
		}),
	}

	if a.batteryGlyph then
		table.insert(
			items,
			ui.row({
				key = "header-battery",
				width = 28,
				height = 34,
				align = "center",
				justify = "center",
				tooltip = a.batteryTooltip,
			}, {
				ui.glyph({
					name = a.batteryGlyph,
					size = 22,
					color = a.batteryColor or "on_surface",
				}),
			})
		)
	end

	if showSettings then
		table.insert(
			items,
			C.iconButton({
				key = "btn-settings",
				glyph = "settings",
				size = buttonSize,
				tooltip = a.tips.settings,
				onClick = a.onSettings,
			})
		)
	end

	if showSession then
		table.insert(
			items,
			C.iconButton({
				key = "btn-session",
				glyph = "power",
				size = buttonSize,
				tooltip = a.tips.session,
				onClick = a.onSession,
			})
		)
	end

	if showClose then
		table.insert(
			items,
			C.iconButton({
				key = "btn-close",
				glyph = "x",
				size = buttonSize,
				tooltip = a.tips.close,
				onClick = a.onClose,
			})
		)
	end

	return ui.row({ key = "header", gap = 6, align = "center" }, items)
end

-- Clean single-line slider row sitting on panel surface.
-- Both the left icon button and the right panel arrow have a transparent background.
-- a: key, glyph, state, value, enabled, iconTooltip, onIconClick, onChange, onEnd,
--    actionGlyph, actionTooltip, onAction
function C.sliderLine(a)
	local enabled = a.enabled ~= false
	local val = a.value or 0
	local btnSize = 36

	local rowItems = {
		C.iconButton({
			key = a.key .. "-badge",
			glyph = a.glyph,
			size = 19,
			boxSize = btnSize,
			state = a.state or "neutral",
			transparent = true,
			tooltip = a.iconTooltip,
			onClick = a.onIconClick,
		}),
		ui.slider({
			key = a.key .. "-slider",
			flexGrow = 1,
			min = 0,
			max = 100,
			step = 1,
			value = val,
			enabled = enabled,
			onChange = a.onChange,
			onDragEnd = a.onEnd,
		}),
		-- -- Percentage label
		-- ui.label({
		--   key = a.key .. "-value",
		--   text = tostring(val) .. "%",
		--   width = 36,
		--   fontSize = 13,
		--   fontWeight = "medium",
		--   color = "on_surface_variant",
		--   textAlign = "end",
		--   maxLines = 1,
		-- }),
	}

	if a.onAction then
		table.insert(
			rowItems,
			C.iconButton({
				key = a.key .. "-open",
				glyph = a.actionGlyph or "chevron-right",
				size = 18,
				boxSize = btnSize,
				state = "neutral",
				transparent = true,
				tooltip = a.actionTooltip,
				onClick = a.onAction,
			})
		)
	end

	return ui.row({
		key = a.key .. "-row",
		gap = 4,
		paddingV = 0, -- ADJUST HERE
		align = "center",
	}, rowItems)
end

-- Arrow segment used on quick tiles with an associated panel (Network, Bluetooth).
-- Normal: bg = on_primary_container, fg = surface
-- Hover : bg = hover, fg = on_hover
function C.panelArrowButton(a)
	local isHovered = hovered[a.key] == true
	return ui.row({
		key = a.key,
		width = a.width or 34,
		height = a.height or QUICK_TILE_HEIGHT,
		radius = C.radius(),
		fill = isHovered and "hover" or "on_primary_container",
		align = "center",
		justify = "center",
		tooltip = a.tooltip,
		onClick = a.onClick,
		onHover = function(st)
			setHovered(a.key, st == "true")
		end,
	}, {
		ui.glyph({
			name = a.glyph or "chevron-right",
			size = 18,
			color = isHovered and "on_hover" or "surface",
		}),
	})
end

-- Quick settings pill tile (either single toggle or split toggle + panel arrow).
-- a: key, glyph, title, subtitle, active, height, onClick, tooltip, arrow { glyph, tooltip, onClick }
function C.quickTile(a)
	local active = a.active == true
	local hasArrow = a.arrow ~= nil
	local mainKey = hasArrow and (a.key .. "-main") or a.key
	local isHovered = a.onClick ~= nil and hovered[mainKey] == true
	local height = a.height or QUICK_TILE_HEIGHT

	local fill = active and "primary" or "surface_container"
	local fg = active and "on_primary" or "on_surface"
	local subFg = active and "on_primary" or "on_surface_variant"

	if isHovered then
		fill = "hover"
		fg = "on_hover"
		subFg = "on_hover"
	end

	local bColor, bWidth = btnBorder(active, isHovered)

	local textNodes = {
		ui.label({
			text = a.title,
			fontSize = 15,
			fontWeight = "bold",
			color = fg,
			maxLines = 1,
		}),
	}
	if a.subtitle and a.subtitle ~= "" then
		table.insert(
			textNodes,
			ui.label({
				text = a.subtitle,
				fontSize = 12,
				color = subFg,
				maxLines = 1,
			})
		)
	end

	local mainNode = ui.row({
		key = mainKey,
		flexGrow = 1,
		height = height,
		gap = 9,
		paddingH = 11,
		radius = C.radius(),
		fill = fill,
		border = bColor,
		borderWidth = bWidth,
		align = "center",
		tooltip = a.tooltip,
		onClick = a.onClick,
		onHover = a.onClick and function(st)
			setHovered(mainKey, st == "true")
		end or nil,
	}, {
		ui.glyph({
			name = a.glyph,
			size = 20,
			color = fg,
		}),
		ui.column({ key = mainKey .. "-text", flexGrow = 1, justify = "center", gap = 1 }, textNodes),
	})

	if not hasArrow then
		return mainNode
	end

	return ui.row({ key = a.key, flexGrow = 1, gap = 2, align = "center" }, {
		mainNode,
		C.panelArrowButton({
			key = a.key .. "-open",
			width = 34,
			height = height,
			glyph = a.arrow.glyph,
			tooltip = a.arrow.tooltip,
			onClick = a.arrow.onClick,
		}),
	})
end

-- 3-way segmented power profile selector.
-- items: { { key, glyph, label, active, onClick, tooltip }, ... }
function C.segmentedRow(key, items)
	local children = {}
	for _, item in ipairs(items) do
		local active = item.active == true
		local isHovered = item.onClick ~= nil and hovered[item.key] == true

		local fill = active and "primary" or "surface_container"
		local fg = active and "on_primary" or "on_surface"
		if isHovered then
			fill = "hover"
			fg = "on_hover"
		end

		local bColor, bWidth = btnBorder(active, isHovered)

		table.insert(
			children,
			ui.row({
				key = item.key,
				flexGrow = 1,
				height = SEGMENTED_HEIGHT,
				gap = 6,
				paddingH = 8,
				radius = C.radius(),
				fill = fill,
				border = bColor,
				borderWidth = bWidth,
				align = "center",
				justify = "center",
				tooltip = item.tooltip,
				onClick = item.onClick,
				onHover = item.onClick and function(st)
					setHovered(item.key, st == "true")
				end or nil,
			}, {
				ui.glyph({ name = item.glyph, size = 16, color = fg }),
				ui.label({
					text = item.label,
					fontSize = 12,
					fontWeight = "medium",
					color = fg,
					maxLines = 1,
				}),
			})
		)
	end

	return ui.row({ key = key, gap = 6, align = "center" }, children)
end

-- 2-column grid helper.
function C.grid(groups)
	local rows = {}
	for i, g in ipairs(groups) do
		local cols = g.cols or 2
		local hasAny = false
		for c = 1, cols do
			if g[c] ~= nil then
				hasAny = true
				break
			end
		end
		if hasAny then
			local cells = {}
			for c = 1, cols do
				table.insert(cells, g[c] or ui.spacer({ flexGrow = 1 }))
			end
			table.insert(rows, ui.row({ key = "grid-" .. i, gap = 12 }, cells))
		end
	end
	return rows
end

return C

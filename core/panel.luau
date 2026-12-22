--!nonstrict

local sys = require("./lib/system.luau")
local C = require("./lib/components.luau")
local i18n = require("./lib/i18n.luau")

local tr = i18n.tr
local S = sys.state
local isOpen = false

-- Fallback helper for translation keys not yet added to translations/*.json
local function trOr(key, fallback)
	local v = tr(key)
	return (v ~= nil and v ~= "" and v ~= key) and v or fallback
end

-- Tabler glyph names, in one place so a wrong name is a one-line fix.
local G = {
	vol = "volume",
	volOff = "volume-off",
	bright = "brightness-high",
	arrow = "chevron-right",
	wifi = "wifi",
	wifiOff = "wifi-off",
	ethernet = "ethernet",
	bt = "bluetooth",
	btOff = "bluetooth-off",
	powerSaver = "leaf",
	powerBalanced = "scale",
	powerPerformance = "bolt",
	themeDark = "nightlight-forced",
	themeLight = "brightness-2",
	themeAuto = "contrast",
	dnd = "bell",
	dndOff = "bell-off",
	caffeine = "caffeine-on",
	caffeineOff = "caffeine-off",
	nightLight = "moon-filled",
	nightLightOff = "moon-off",
	wallpaper = "photo",
	clipboard = "clipboard",
	batteryEmpty = "battery-vertical",
	batteryCharging = "battery-vertical-charging",
}

-- ---------- Shell & Control Center shortcuts ----------

C.onHover = function()
	if isOpen then
		render()
	end
end

local function openControlCenter(tab)
	panel.close()
	noctalia.runAsync({ "noctalia", "msg", "panel-open", "control-center", tab })
end

local function openPanel(name)
	panel.close()
	noctalia.runAsync({ "noctalia", "msg", "panel-toggle", name })
end

-- ---------- battery ----------

local function batteryInfo()
	if not S.hasBattery then
		return nil, nil, nil
	end

	local pct = S.batteryPct
	local glyph = G.batteryEmpty
	local color = "on_surface"

	if S.batteryCharging then
		glyph = G.batteryCharging
		color = "primary"
	elseif pct ~= nil then
		if pct > 85 then
			glyph = "battery-vertical-4"
		elseif pct > 60 then
			glyph = "battery-vertical-3"
		elseif pct > 35 then
			glyph = "battery-vertical-2"
		elseif pct > 10 then
			glyph = "battery-vertical-1"
		else
			glyph = G.batteryEmpty
		end

		if pct <= 15 then
			color = "error"
		end
	end

	local tip = pct ~= nil and (tostring(pct) .. "%") or trOr("core.battery", "Battery")
	if S.batteryCharging then
		tip = tip .. " · " .. trOr("core.battery.charging", "Carregando")
	end

	return glyph, color, tip
end

-- ---------- sliders: audio & brightness ----------

local function audioSlider()
	local muted = S.volMuted
	local onChange, onEnd = sys.slider("vol")

	return C.sliderLine({
		key = "t-vol",
		glyph = muted and G.volOff or G.vol,
		state = muted and "muted" or "neutral",
		value = S.vol,
		enabled = S.sinkReady,
		iconTooltip = tr("core.tip.mute"),
		onIconClick = function()
			sys.toggle("vol")
		end,
		onChange = onChange,
		onEnd = onEnd,
		actionGlyph = G.arrow,
		actionTooltip = tr("core.tip.open_panel"),
		onAction = function()
			openControlCenter("audio")
		end,
	})
end

local function firstReadyMonitor()
	for _, m in ipairs(S.monitors) do
		if m.ready then
			return m
		end
	end
	return S.monitors[1]
end

local function brightnessSlider()
	local mon = firstReadyMonitor()
	local ready = mon ~= nil and mon.ready
	local onChange, onEnd
	if ready then
		onChange, onEnd = sys.monitorSlider(mon, false)
	end

	return C.sliderLine({
		key = "t-bri",
		glyph = G.bright,
		state = "neutral",
		value = mon and mon.value or 0,
		enabled = ready,
		iconTooltip = tr("core.tip.brightness_preset"),
		onIconClick = function()
			sys.applyBrightnessPreset(mon, true)
		end,
		onChange = onChange,
		onEnd = onEnd,
		actionGlyph = G.arrow,
		actionTooltip = tr("core.tip.open_panel"),
		onAction = function()
			openControlCenter("monitor")
		end,
	})
end

-- ---------- quick settings tiles (2 cols) ----------

local function netTile()
	local n = S.net
	local netArrow = {
		glyph = G.arrow,
		tooltip = tr("core.tip.open_panel"),
		onClick = function()
			openControlCenter("network")
		end,
	}

	if n.kind == "ethernet" then
		return C.quickTile({
			key = "t-net",
			glyph = G.ethernet,
			title = tr("core.ethernet"),
			subtitle = n.name ~= "" and n.name or tr("core.connected"),
			active = true,
			tooltip = tr("core.tip.network_cycle"),
			onClick = function()
				sys.cycleNetwork()
			end,
			arrow = netArrow,
		})
	end

	if n.kind == "wifi" or S.wifi then
		return C.quickTile({
			key = "t-net",
			glyph = G.wifi,
			title = tr("core.network"),
			subtitle = n.name ~= "" and n.name or tr("core.network.none"),
			active = true,
			tooltip = tr("core.tip.network_cycle"),
			onClick = function()
				sys.cycleNetwork()
			end,
			arrow = netArrow,
		})
	end

	return C.quickTile({
		key = "t-net",
		glyph = G.wifiOff,
		title = tr("core.network"),
		subtitle = tr("core.off"),
		active = false,
		tooltip = tr("core.tip.network_cycle"),
		onClick = function()
			sys.cycleNetwork()
		end,
		arrow = netArrow,
	})
end

local function btTile()
	local subtitle = tr("core.off")
	if S.bt then
		subtitle = S.btc > 0 and tr("core.bt.connected", { count = S.btc }) or tr("core.bt.none")
	end
	return C.quickTile({
		key = "t-bt",
		glyph = S.bt and G.bt or G.btOff,
		title = tr("core.bluetooth"),
		subtitle = subtitle,
		active = S.bt,
		tooltip = tr("core.tip.bt_toggle"),
		onClick = function()
			sys.toggle("bt")
		end,
		arrow = {
			glyph = G.arrow,
			tooltip = tr("core.tip.open_panel"),
			onClick = function()
				openControlCenter("bluetooth")
			end,
		},
	})
end

local function themeTile()
	local themeGlyph = G.themeDark
	local themeLabel = tr("core.theme.dark")
	if S.themeMode == "light" then
		themeGlyph = G.themeLight
		themeLabel = tr("core.theme.light")
	elseif S.themeMode == "auto" then
		themeGlyph = G.themeAuto
		themeLabel = tr("core.theme.auto")
	end

	return C.quickTile({
		key = "q-theme",
		glyph = themeGlyph,
		title = trOr("core.theme.label", "Tema"),
		subtitle = themeLabel,
		active = S.themeMode ~= "auto",
		tooltip = tr("core.tip.theme_cycle"),
		onClick = function()
			sys.cycleThemeMode()
		end,
	})
end

local function nightLightTile()
	return C.quickTile({
		key = "q-nightlight",
		glyph = S.nightLight and G.nightLight or G.nightLightOff,
		title = tr("core.night_light"),
		active = S.nightLight,
		onClick = function()
			sys.toggle("nightLight")
		end,
	})
end

local function dndTile()
	return C.quickTile({
		key = "q-dnd",
		glyph = S.dnd and G.dnd or G.dndOff,
		title = tr("core.dnd"),
		active = S.dnd,
		onClick = function()
			sys.toggle("dnd")
		end,
	})
end

local function caffeineTile()
	return C.quickTile({
		key = "q-caffeine",
		glyph = S.caffeine and G.caffeine or G.caffeineOff,
		title = tr("core.caffeine"),
		active = S.caffeine,
		onClick = function()
			sys.toggle("caffeine")
		end,
	})
end

local function wallpaperTile()
	return C.quickTile({
		key = "q-wallpaper",
		glyph = G.wallpaper,
		title = trOr("core.wallpaper", "Wallpaper"),
		active = false,
		tooltip = tr("core.tip.open_panel"),
		onClick = function()
			openPanel("wallpaper")
		end,
	})
end

local function clipboardTile()
	return C.quickTile({
		key = "q-clipboard",
		glyph = G.clipboard,
		title = trOr("core.clipboard", "Clipboard"),
		active = false,
		tooltip = tr("core.tip.open_panel"),
		onClick = function()
			openPanel("clipboard")
		end,
	})
end

local function powerProfileRow()
	if not S.hasBattery then
		return nil
	end
	local function pItem(key, profile, glyph, label)
		return {
			key = key,
			glyph = glyph,
			label = label,
			active = S.powerProfile == profile,
			onClick = function()
				sys.setPowerProfile(profile)
			end,
		}
	end

	return C.segmentedRow("power-profiles", {
		pItem("p-saver", "power-saver", G.powerSaver, tr("core.power.saver")),
		pItem("p-balanced", "balanced", G.powerBalanced, tr("core.power.balanced")),
		pItem("p-perf", "performance", G.powerPerformance, tr("core.power.performance")),
	})
end

-- ---------- header & render ----------

local function header()
	local batGlyph, batColor, batTip = batteryInfo()
	return C.header({
		user = noctalia.getenv("USER") or "user",
		batteryGlyph = batGlyph,
		batteryColor = batColor,
		batteryTooltip = batTip,
		tips = {
			settings = tr("core.tip.settings"),
			session = tr("core.tip.session"),
			close = tr("core.tip.close"),
		},
		onSettings = function()
			panel.close()
			noctalia.runAsync({ "noctalia", "msg", "settings-open" })
		end,
		onSession = function()
			openPanel("session")
		end,
		onClose = function()
			panel.close()
		end,
	})
end

function render()
	local gridRows = {
		{ netTile(), btTile() },
		{ themeTile(), nightLightTile() },
		{ dndTile(), caffeineTile() },
		{ wallpaperTile(), clipboardTile() },
	}

	local content = {
		header(),
		ui.column({ key = "sliders-col", gap = 12 }, {
			audioSlider(),
			brightnessSlider(),
		}),
		ui.column({ key = "grid-col", gap = 12 }, C.grid(gridRows)),
	}

	local pRow = powerProfileRow()
	if pRow then
		table.insert(content, pRow)
	end

	panel.render(ui.column({
		key = "panel-root",
		fill = "surface",
		padding = 0,
		gap = 20,
		radius = C.radius(),
	}, content))
end

-- Update immediately on user interaction; skip background poll renders mid-drag.
sys.onChange = function(fromUser)
	if not isOpen then
		return
	end
	if fromUser or not sys.isDragging() then
		render()
	end
end

function onOpen()
	isOpen = true
	C.clearHover()
	noctalia.setUpdateInterval(250)
	render()
	sys.open()
end

function onClose()
	isOpen = false
	C.clearHover()
	sys.close()
end

function update()
	if isOpen then
		local interval = (noctalia.getConfig("refresh_seconds") or 2) * 1000
		sys.tick(interval)
	end
end

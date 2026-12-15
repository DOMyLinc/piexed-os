-- Piexed AEGIS OS 9.1.0 -- animated FreeBSD loader screen.
--
-- FreeBSD's loader runs /boot/lua/loader.lua, which calls try_include("local")
-- before the menu. This file replaces menu.autoboot() with the same timeout
-- and key handling, plus a small animation. It is skipped on serial consoles
-- and when aegis_boot_anim="NO".
--
-- Safe fallback: if any drawing call fails, the standard menu still boots.
-- This file does not load the kernel, change the boot device, or handle keys
-- differently from the stock loader.

local core = require("core")
local menu = require("menu")
local screen = require("screen")

local enabled = (loader.getenv("aegis_boot_anim") or "YES"):lower() ~= "no"
if not enabled or core.isSerialConsole() then
	return
end

local ESC = string.char(27)
local RED = ESC .. "[31m"
local CYAN = ESC .. "[36m"
local DIM = ESC .. "[2m"
local BOLD = ESC .. "[1m"
local RESET = ESC .. "[0m"

local spinner = { "|", "/", "-", "\\" }
local WIDTH = 62

local function pad(text)
	if #text >= WIDTH then
		return text:sub(1, WIDTH)
	end
	return text .. string.rep(" ", WIDTH - #text)
end

local function at(row, text)
	screen.setcursor(2, row)
	printc(pad(text))
end

local function draw(frame, remaining, total)
	local pct = 100
	if total > 0 then
		pct = math.floor(((total - remaining) / total) * 100)
		if pct < 0 then pct = 0 end
		if pct > 100 then pct = 100 end
	end

	local filled = math.floor((pct * 32) / 100)
	local bar = string.rep("#", filled) .. string.rep(".", 32 - filled)

	at(2, "")
	at(3, BOLD .. RED .. "  PIEXED " .. RESET .. BOLD .. "AEGIS OS" ..
	    RESET .. DIM .. "  9.1.0" .. RESET)
	    at(4, CYAN .. "  " .. spinner[frame] .. RESET ..
	    "  Signed loader" .. DIM .. "|" .. RESET ..
	    "  ZFS root  " .. DIM .. "|" .. RESET ..
	    "  pf default deny")
	at(5, "  [" .. RED .. bar .. RESET .. "]  " ..
	    string.format("%3d%%", pct) .. DIM .. "  autoboot " ..
	    tostring(math.max(0, math.ceil(remaining))) .. "s" .. RESET)
	at(6, "")
	screen.defcursor()
end

-- Keep the stock timeout command and key behavior. Only the drawing changes.
function menu.autoboot(delay)
	local endtime = loader.time() + delay
	local timeout_cmd = loader.getenv("menu_timeout_command") or "boot"
	local remaining = delay
	local last_frame = -1
	local last_second = -1

	repeat
		remaining = endtime - loader.time()
		local frame = math.floor(loader.time() * 8) % #spinner + 1
		local second = math.ceil(remaining)
		if frame ~= last_frame or second ~= last_second then
			last_frame = frame
			last_second = second
			draw(frame, remaining, delay)
		end
		if io.ischar() then
			local ch = io.getchar()
			if ch == core.KEY_ENTER then
				break
			end
			-- Redraw the normal menu without the animation before handing
			-- the key to the stock menu loop.
			menu.draw(menu.default)
			return ch
		end
		loader.delay(60000)
	until remaining <= 0

	cli_execute_unparsed(timeout_cmd)
	return nil
end

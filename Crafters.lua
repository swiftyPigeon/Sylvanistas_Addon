local ADDON, ns = ...
local L = ns.L

-- The crafters' board (1.1, request #24): "On opening a profession they may publish skill and recipe
-- ids. Others whisper with a click. No craft, no auction bids. Do not assume retail
-- specialization trees exist on Forever. 'Who can make this' is currently a chat scroll. A board
-- turns that into one whisper to a named crafter."
--
-- When a player opens one of his professions, Sylvanistas reads it (its skill and the recipes he has
-- learned: their recipe and item ids, nothing else: no specialization tree is read) and asks once,
-- in a window of its own, whether to list it on the board. With his yes the board of every Sylvanistas
-- client on his realm and faction shows him (name, guild, profession and skill), and his addon
-- answers the questions only it can: who can make an item, or which recipes he has. A click on a
-- crafter whispers him (the game's own whisper, the player types it); nothing is crafted, ordered,
-- bought, sold or bid for anyone, and nothing touches the auction house.
--   W1~<guild>~<key>:<profession>:<skill>:<max>:<recipes>,...   a crafter's listing (CHANNEL; at
--                                                   their yes and after a change, then every LIST_EVERY)
--   W0~                                              he unlisted every profession (CHANNEL)
--   WQ~<ask>~i~<item id> | WQ~<ask>~t~<words>        "who can make this?" (CHANNEL, on a click)
--   WA~<ask>~<guild>~<profession>~<skill>~<recipe>:<item>,...   a listed crafter's answer:
--                                                   the recipes that make it (WHISPER to the asker)
--   WR~<key>                                         "which recipes do you have?" (WHISPER)
--   WL~<key>~<part>/<parts>~<recipe>:<item>,...      his recipes of that profession (WHISPER, a
--                                                   part each LIST_PACE); WL~<key>~0/0~: he is busy
-- Ids travel as numbers; each client names them itself (the item's name in its own language).
-- Versions before 1.1 have no handler for these and drop them.
-- A crafter the moderators took off (net-off, Moderation.lua; 1.1, review): his listing,
-- answers and recipe lists are not taken, what a client heard of him before the word shows no
-- more, and his own client sends none of them (Moderation.BLOCKED: W1, WA, WL).

local Crafters = {}
ns.Crafters = Crafters

Crafters.LIST_EVERY = 15 * 60      -- a listing is repeated this often while the player plays (1.3.0: 15 min, was 45)
Crafters.LIST_KEEP = 100 * 60      -- ...and shows this long after it was last heard (older clients repeat every 45 min)
Crafters.LIST_GAP = 10 * 60        -- a listing whose skill or recipes changed this often at most (Crafters.SendListing)
Crafters.BOARD_MAX = 400           -- crafters on the board
Crafters.PROFS_MAX = 4             -- professions a listing carries
Crafters.ASK_GAP = 15              -- our asks: one each 15 seconds...
Crafters.ASKS_PER_10MIN = 12       -- ...and 12 each 10 minutes
Crafters.ASK_WAIT = 120            -- answers to our ask are taken this long
Crafters.LIST_WAIT = 300           -- 1.3.0: a recipe list's first part, this long after we asked (a busy sender's queue)
Crafters.ANSWERS_MAX = 30          -- ...this many at most
Crafters.MATCHES_MAX = 6           -- recipes an answer names
Crafters.ANSWER_PER_MIN = 10       -- a crafter answers this many asks a minute at most...
Crafters.ANSWER_SAME = 30          -- ...the same asker once each 30 seconds
Crafters.LISTS_PER_MIN = 4         -- recipe lists sent a minute at most...
Crafters.LIST_SAME = 120           -- ...to the same player once each 2 minutes
Crafters.LIST_BYTES = 220          -- bytes of recipes in one message of a list (ids and a separator each)...
Crafters.LIST_PARTS = 16           -- ...and parts of a list at most (some 250 recipes)
Crafters.LIST_PER_MSG = 40         -- recipes a part may carry, at most, as a reader takes it
-- (1.1 review: every part of four lists a minute went into our one send queue at once, 64 messages
-- where it holds 60 and sends 50 a minute, and the oldest, our census pieces, were dropped.)
Crafters.LIST_PACE = 6             -- one part of a list each 6 seconds (10 a minute), whoever asked...
Crafters.LIST_QUEUE = 10           -- ...while our send queue holds this many at most (else it waits)
Crafters.LIST_JOBS = 2             -- lists going out or waiting their turn; beyond, the asker is told we are busy
Crafters.BUSY_PER_MIN = 4          -- such answers a minute at most
Crafters.BUSY_WAIT = 60            -- the asker may ask again this soon after
Crafters.random = math.random
Crafters.after = function(seconds, where, fn) ns.After(seconds, where, fn) end

local board = {}        -- [sender] = { guild, profs = { { key, name, rank, max, n } }, t }
local boardCount = 0
local myAsk             -- our last ask: { id, t, label, item, answers = { [sender] = { guild, prof, rank, recipes } }, count }
local askTimes = {}     -- our asks' times (the last 10 minutes)
local askCounter = 0
local answered = {}     -- [asker] = when we last answered him
local answerTimes = {}  -- our answers' times (the last minute)
local listSent = {}     -- [player .. "~" .. profession] = when we last sent him that list (3b, 2026-11-13: per profession)
local listTimes = {}
local listJobs = {}     -- { { to, key, parts, i, stalls } }: our lists going out, a part each LIST_PACE
local listPumping = false
local busyTimes = {}    -- our "busy" answers' times (the last minute)
local lists = {}        -- [crafter .. "~" .. key] = { parts = {}, n, t, recipes }: lists asked for
local asked = {}        -- [crafter .. "~" .. key] = when we asked
local busyRetried = {}  -- [crafter .. "~" .. key] = true: asked again by itself after a "busy" (once, 3b)
local lastListing, lastListingText = -math.huge, nil
local lastListingKeys  -- the professions of the listing sent last (here: the unlist reset above its use was writing a global)
-- What shows opened, per view: the Realm tab's page (main) and the small Crafters window (dock,
-- ChatDock.lua), each its own: [crafter .. "~" .. key] = true, and .mine (our own listing, 1.3.0).
local openBy = { main = {}, dock = {} }
local pendingRead       -- a profession read waiting for its data
-- 1.3.0: what the recipe lists did this session, for /syl bug (a list that never comes, traced).
local listStats = { asked = 0, askedOfUs = 0, refused = 0, sent = 0, stalled = 0, parts = 0, late = 0, busy = 0 }
local opened             -- 1.3.0: the profession in the window now { key, name, rank, craft } (its button)
local questioned = {}   -- [key] = true: asked this session (once, until answered: a closed window is no answer)

local function Grey(s) return "|cff9d9d9d" .. s .. "|r" end
local function Gold(s) return "|cffffd200" .. s .. "|r" end
local function Green(s) return "|cff40ff40" .. s .. "|r" end

-- A word of ours or someone else's as it travels: no escape code, control byte or separator.
local function Clean(s, n) return ns.Cut((tostring(s or ""):gsub("[|%c~:,%^]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")), n) end
local function Num(s, max)
	local n = tonumber(s)
	if not n or n ~= math.floor(n) or n < 0 or n > max then return nil end
	return n
end

-- Both views drawn again: the window's page and the small Crafters window (ChatDock.lua).
function Crafters.Redraw()
	if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
	if ns.ChatDock and ns.ChatDock.RedrawCrafters then ns.SafeCall("crafters window", ns.ChatDock.RedrawCrafters) end
end

local function Changed()
	ns.Fire("REALM_PAGE_CHANGED", "crafters")
	if Crafters.RefreshButton then ns.SafeCall("crafter window button", Crafters.RefreshButton) end
end

-- A name the moderators took off (net-off, Moderation.lua), in the name of `guild` when known.
local function Off(name, guild)
	local M = ns.Moderation
	return M.Hides ~= nil and M.Hides(name, guild) ~= nil
end
-- This client's own character or guild is off: the word (nothing it sends would show).
local function SelfOff()
	local M = ns.Moderation
	return M.SelfOff and M.SelfOff() or nil
end
local function Recent(times, window)
	local now = ns.Now()
	for i = #times, 1, -1 do if now - times[i] >= window then table.remove(times, i) end end
	return #times
end

---------------------------------------------------------------------------
-- Our professions: read when the player opens one (never a specialization tree)
---------------------------------------------------------------------------

local function Saved(field)
	ns.db[field] = type(ns.db[field]) == "table" and ns.db[field] or {}
	local me = ns.me or "?"
	ns.db[field][me] = type(ns.db[field][me]) == "table" and ns.db[field][me] or {}
	return ns.db[field][me]
end
-- Our yes (true) or no (false) per profession key; nil: never chosen (1.3.0: listed, as a yes).
function Crafters.Choices() return Saved("crafterChoice") end
-- 1.3.0 (the user's call): listing is on by default; going private is one click (the notice at the
-- first listing, the Go private button on our own row, the privacy page, /syl crafter off) and
-- holds for every profession, those read later too. prefs = { private = true, told = true }.
local function Prefs() return Saved("crafterPrefs") end
function Crafters.Private() return Prefs().private == true end
-- A profession of ours on the board: not private, and no "no" for it (never chosen counts as yes).
function Crafters.IsListed(key) return not Crafters.Private() and Crafters.Choices()[key] ~= false end
-- What we read of each profession: { key, name, rank, max, recipes = { { r, i, n } }, t }.
function Crafters.Mine() return Saved("crafterData") end
-- One of our recipes, by its spell id (as we read it from the profession window), or nil.
function Crafters.KnowsRecipe(spellID)
	if type(spellID) ~= "number" then return false end
	for _, prof in pairs(Crafters.Mine()) do
		if type(prof) == "table" and type(prof.recipes) == "table" then
			for _, r in ipairs(prof.recipes) do
				if type(r) == "table" and r.r == spellID then return true end
			end
		end
	end
	return false
end

local function Id(link, kind) return type(link) == "string" and tonumber(link:match(kind .. ":(%d+)")) or nil end

---------------------------------------------------------------------------
-- A recipe's materials (the user, 2026-11-13: the board showed what a recipe makes, never what it
-- takes). Read from the game, never sent: our own as we read a profession, anyone else's by its
-- recipe id where the client tells (Forever's C_TradeSkillUI.GetRecipeSchematic, as ForeverChef
-- reads Cooking). Kept per account: ns.db.crafterReagents[recipe id] = { { i = item, n = count } }.
---------------------------------------------------------------------------

Crafters.REAGENTS_MAX = 8          -- materials a recipe keeps, at most
Crafters.REAGENTS_RETRY = 30       -- a recipe the game told nothing of is asked again this much later

local reagentTried = {} -- [recipe id] = when we last asked the game and got nothing
local namesWaiting = {} -- [item id] = true: a material shown by number, its name on its way
local namesOwner        -- the item button whose tooltip showed it

local function ReagentStore()
	ns.db.crafterReagents = type(ns.db.crafterReagents) == "table" and ns.db.crafterReagents or {}
	return ns.db.crafterReagents
end

local function ReagentItem(reagent)
	if type(reagent) ~= "table" then return nil end
	local id = reagent.itemID or (type(reagent.item) == "table" and reagent.item.itemID)
	if not id and reagent.itemLink then id = Id(reagent.itemLink, "item") end
	return tonumber(id)
end

-- The game's materials for a recipe id, required slots only, one item per slot (a slot may list
-- other qualities of the same material): { { i, n } }, or nil.
local function ReadSchematic(recipe)
	local T = C_TradeSkillUI
	if not recipe or not T or type(T.GetRecipeSchematic) ~= "function" then return nil end
	local ok, s = pcall(T.GetRecipeSchematic, recipe, false)
	if not ok or type(s) ~= "table" or type(s.reagentSlotSchematics) ~= "table" then return nil end
	local out = {}
	for _, slot in ipairs(s.reagentSlotSchematics) do
		if type(slot) == "table" and slot.required ~= false and type(slot.reagents) == "table" then
			local id = ReagentItem(slot.reagents[1])
			local n = math.floor(tonumber(slot.quantityRequired) or 1)
			if id and n > 0 and #out < Crafters.REAGENTS_MAX then out[#out + 1] = { i = id, n = n } end
		end
	end
	return #out > 0 and out or nil
end

-- Classic's trade skill (or craft) window: the materials of its line `i`.
local function ReadClassicReagents(craft, i)
	local num = craft and GetCraftNumReagents or GetTradeSkillNumReagents
	local info = craft and GetCraftReagentInfo or GetTradeSkillReagentInfo
	local link = craft and GetCraftReagentItemLink or GetTradeSkillReagentItemLink
	if type(num) ~= "function" or type(link) ~= "function" then return nil end
	local okn, count = pcall(num, i)
	local out = {}
	for j = 1, math.min(okn and tonumber(count) or 0, Crafters.REAGENTS_MAX) do
		local okl, l = pcall(link, i, j)
		local id = okl and Id(l, "item") or nil
		local n = 1
		if type(info) == "function" then
			local oki, _, _, c = pcall(info, i, j)
			n = oki and math.floor(tonumber(c) or 1) or 1
		end
		if id and n > 0 then out[#out + 1] = { i = id, n = n } end
	end
	return #out > 0 and out or nil
end

-- A stored list, checked (saved data may be anything).
local function GoodReagents(g)
	if type(g) ~= "table" or #g == 0 then return nil end
	for _, m in ipairs(g) do
		if type(m) ~= "table" or not tonumber(m.i) or not tonumber(m.n) then return nil end
	end
	return g
end

-- A recipe's materials: { { i, n } }, or nil where neither we nor the game know them.
function Crafters.ReagentsOf(recipe)
	recipe = tonumber(recipe)
	if not recipe then return nil end
	local store = ReagentStore()
	local g = GoodReagents(store[recipe])
	if g then return g end
	store[recipe] = nil
	local now = ns.Now()
	if now - (reagentTried[recipe] or -math.huge) < Crafters.REAGENTS_RETRY then return nil end
	g = ReadSchematic(recipe)
	if g then store[recipe] = g else reagentTried[recipe] = now end
	return g
end

local function ItemIcon(id)
	local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	if type(fn) ~= "function" then return nil end
	local ok, icon = pcall(fn, id)
	return ok and icon or nil
end

local function ItemCount(id)
	local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
	if type(fn) ~= "function" then return nil end
	local ok, n = pcall(fn, id, true) -- (the bank too)
	return ok and tonumber(n) or nil
end

-- Someone else's profession shown in the window (a link, a guild's list, an NPC's): not ours.
local function External()
	local T = C_TradeSkillUI
	for _, f in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
		local fn = T and T[f]
		if type(fn) == "function" then
			local ok, v = pcall(fn)
			if ok and v then return true end
		end
	end
	if type(IsTradeSkillLinked) == "function" then
		local ok, v = pcall(IsTradeSkillLinked)
		if ok and v then return true end
	end
	return false
end

-- WoW: Forever's professions (C_TradeSkillUI): the base profession's id, name and skill, and every
-- recipe learned, with the item it makes. nil where the client has no such API or nothing loaded.
local function ReadModern()
	local T = C_TradeSkillUI
	if not T or type(T.GetBaseProfessionInfo) ~= "function" or type(T.GetRecipeInfo) ~= "function" then return nil end
	local ok, base = pcall(T.GetBaseProfessionInfo)
	if not ok or type(base) ~= "table" or not base.professionID or base.professionID == 0 then return nil end
	local child
	if type(T.GetChildProfessionInfo) == "function" then
		local okc, c = pcall(T.GetChildProfessionInfo)
		if okc and type(c) == "table" and (c.skillLevel or 0) > 0 then child = c end
	end
	local ids
	for _, f in ipairs({ "GetAllRecipeIDs", "GetFilteredRecipeIDs" }) do
		if not ids and type(T[f]) == "function" then
			local okr, r = pcall(T[f])
			if okr and type(r) == "table" then ids = r end
		end
	end
	local recipes = {}
	for _, id in ipairs(ids or {}) do
		local okr, info = pcall(T.GetRecipeInfo, id)
		if okr and type(info) == "table" and info.learned then
			local item
			if type(T.GetRecipeOutputItemData) == "function" then
				local oko, out = pcall(T.GetRecipeOutputItemData, id)
				if oko and type(out) == "table" then item = out.itemID end
			end
			recipes[#recipes + 1] = { r = id, i = item, n = info.name, g = ReadSchematic(id) }
		end
	end
	local skill = child or base
	return { key = tostring(base.professionID), name = base.professionName, rank = skill.skillLevel, max = skill.maxSkillLevel, recipes = recipes }
end

-- Classic Era and Anniversary: the trade skill window (GetTradeSkill*) or, for Enchanting on
-- Classic Era, the craft window (GetCraft*). What the window lists (its headers and filters apply).
local function ReadClassic(craft)
	local lineFn = craft and GetCraftDisplaySkillLine or GetTradeSkillLine
	if type(lineFn) ~= "function" then return nil end
	local name, rank, max = lineFn()
	if type(name) ~= "string" or name == "" or name == "UNKNOWN" or not rank then return nil end
	local count = craft and GetNumCrafts or GetNumTradeSkills
	local info = craft and GetCraftInfo or GetTradeSkillInfo
	local itemLink = craft and GetCraftItemLink or GetTradeSkillItemLink
	local recipeLink = craft and GetCraftRecipeLink or GetTradeSkillRecipeLink
	local recipes = {}
	for i = 1, (type(count) == "function" and count() or 0) do
		local rname, kind
		local _
		if craft then rname, _, kind = info(i) else rname, kind = info(i) end
		if rname and kind ~= "header" and kind ~= "subheader" then
			local link = type(itemLink) == "function" and itemLink(i) or nil
			local rlink = type(recipeLink) == "function" and recipeLink(i) or nil
			recipes[#recipes + 1] = { r = Id(rlink, "enchant") or Id(link, "enchant"), i = Id(link, "item"), n = rname, g = ReadClassicReagents(craft, i) }
		end
	end
	return { key = Clean(name, 24), name = name, rank = rank, max = max, recipes = recipes }
end

-- The profession open now, read (craft: the craft window).
function Crafters.Read(craft)
	if External() then return nil end
	local p = (not craft and ReadModern()) or ReadClassic(craft)
	if not p or #p.recipes == 0 then return nil end
	p.name = Clean(p.name, 24)
	p.key = Clean(p.key, 24)
	if p.name == "" or p.key == "" then return nil end
	p.rank, p.max, p.t = math.floor(tonumber(p.rank) or 0), math.floor(tonumber(p.max) or 0), ns.Now()
	-- Their materials, kept by recipe id (for every character of this account, and for the same
	-- recipe on anyone's list); not in the listing, which carries ids only.
	local store = ReagentStore()
	for _, r in ipairs(p.recipes) do
		if r.r and r.g then store[r.r] = r.g end
		r.g = nil
	end
	return p
end

-- A profession opened: kept, and listed on the board if the player said yes; asked once if not.
function Crafters.Opened(craft)
	if not ns.IsMember() or (InCombatLockdown and InCombatLockdown()) then return end
	local p = Crafters.Read(craft)
	if not p then
		-- (Someone else's profession in the window, or nothing read: no button on it.)
		if Crafters.HideButton then Crafters.HideButton() end
		return
	end
	Crafters.Mine()[p.key] = p
	opened = { key = p.key, name = p.name, rank = p.rank, craft = craft }
	ns.SafeCall("crafter window button", Crafters.PlaceButton, craft)
	-- 1.3.0: listed unless we went private or said no to this one; told once, with Go private on it.
	if Crafters.IsListed(p.key) then
		Crafters.SendListing()
		local prefs = Prefs()
		if not prefs.told then
			prefs.told = true
			ns.ShowDialog("SYLVANISTAS_CRAFTER_LISTED", ("%s %d"):format(p.name, p.rank or 0))
		end
	end
	Changed()
end

---------------------------------------------------------------------------
-- The button on the profession window (1.3.0, the user's call): Sylvanistas's round logo beside the
-- window's X. Lit with a green check while this profession is on the Crafters board, greyed with a
-- red cross while it isn't; one click either way, for this profession alone (Crafters.Choose).
-- The game's window is only read and anchored to, never changed: the button is Sylvanistas's own,
-- parented to it so it shows and hides with it. Forever's ProfessionsFrame, Classic's TradeSkillFrame,
-- or Classic Era's CraftFrame (Enchanting).
---------------------------------------------------------------------------

local windowButton
local windowName = "none" -- the window last found (/syl bug)
-- A shown window whose name says it's a profession's (Forever may name its own otherwise): one of
-- the UI's top frames, the first found.
local function FoundWindow()
	if type(EnumerateFrames) ~= "function" then return nil end
	local f = EnumerateFrames()
	while f do
		local name = f.GetName and f:GetName()
		if name and f:IsShown() and f:GetParent() == UIParent and (name:find("TradeSkill") or name:find("Profession") or name:find("Craft"))
			and not name:find("^Sylvanistas") then
			return f
		end
		f = EnumerateFrames(f)
	end
end
-- For /syl bug: where the window is and whether it draws (left, top, width, height, its alpha as seen).
local function Where(f)
	if not f then return "" end
	local l, b, w, h = f:GetRect()
	local a = f.GetEffectiveAlpha and f:GetEffectiveAlpha() or f:GetAlpha()
	return ("(at %s,%s %sx%s alpha %.2f, button %s)"):format(l and math.floor(l) or "?", (b and h) and math.floor(b + h) or "?",
		w and math.floor(w) or "?", h and math.floor(h) or "?", a or -1,
		windowButton and windowButton:IsShown() and ("shown at " .. tostring(windowButton:GetLeft() and math.floor(windowButton:GetLeft())) .. "," .. tostring(windowButton:GetTop() and math.floor(windowButton:GetTop()))
			.. " " .. windowButton:GetFrameStrata() .. " (window " .. f:GetFrameStrata() .. " " .. tostring(f:GetFrameLevel()) .. ")") or "hidden")
end
local windowFrame
local function ProfessionWindow(craft)
	local names = craft and { "CraftFrame", "ProfessionsFrame", "TradeSkillFrame" } or { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }
	for _, n in ipairs(names) do
		local f = _G[n]
		if type(f) == "table" and f.IsShown and f:IsShown() then windowName, windowFrame = n, f return f end
	end
	local f = FoundWindow()
	windowName, windowFrame = f and f:GetName() or "not found", f
	return f
end

function Crafters.RefreshButton()
	local b = windowButton
	if not b or not opened then return end
	local on = Crafters.IsListed(opened.key)
	b.icon:SetDesaturated(not on)
	b.mark:SetTexture(on and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-NotReady")
	if GameTooltip:IsOwned(b) and b:GetScript("OnEnter") then b:GetScript("OnEnter")(b) end
end

-- A profession window open now (the campfire log tells a kit crafted from a kit used).
function Crafters.WindowShown() return windowButton ~= nil and windowButton:IsShown() end

function Crafters.HideButton()
	opened = nil
	if windowButton then windowButton:Hide() end
end

function Crafters.PlaceButton(craft)
	local win = ProfessionWindow(craft)
	if not win then
		ns.Log("crafters: no profession window found for the button")
		return
	end
	if not windowButton then
		local b = ns.MakeRoundButton("SylvanistasCrafterButton", win, 28)
		b.mark = b:CreateTexture(nil, "OVERLAY", nil, 7)
		b.mark:SetSize(12, 12)
		b.mark:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
		b:SetScript("OnClick", function()
			if not opened then return end
			Prefs().told = true -- (the button says what it does: no notice after it)
			ns.SafeCall("crafter window button", Crafters.Choose, opened.key, not Crafters.IsListed(opened.key))
			Crafters.RefreshButton()
		end)
		b:SetScript("OnEnter", function(self)
			if not opened then return end
			local on = Crafters.IsListed(opened.key)
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:AddLine(L.CRAFTER_BTN_TITLE, 1, 0.82, 0)
			local what = ("%s %d"):format(opened.name or "?", opened.rank or 0)
			GameTooltip:AddLine((on and L.CRAFTER_BTN_ON or (Crafters.Private() and L.CRAFTER_BTN_PRIVATE or L.CRAFTER_BTN_OFF)):format(what), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:SetScript("OnUpdate", function(self)
			if not (self.window and self.window:IsShown()) then self:Hide() end
		end)
		windowButton = b
	end
	local b = windowButton
	-- Its own frame on UIParent, pinned to the window's top right left of its X, hiding itself when
	-- the window goes (its own OnUpdate looks: nothing of the game's window is hooked). Not a child of the
	-- window: Forever's ProfessionsFrame draws nothing of a child past its edges (the button
	-- was there, its tooltip showed, nothing drawn).
	b:SetParent(UIParent)
	-- One strata above the window's: its title bar art sits on frame levels far above its own (the
	-- button was in place, at the right spot, under it: /syl bug, 2026-10-21).
	local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
	local above = "HIGH"
	for i, name in ipairs(STRATA) do
		if name == win:GetFrameStrata() then above = STRATA[math.min(i + 1, #STRATA - 1)] break end
	end
	b:SetFrameStrata(above)
	b:SetFrameLevel(10)
	b:ClearAllPoints()
	b:SetPoint("TOPRIGHT", win, "TOPRIGHT", -30, 2)
	b.window = win
	b:Show()
	Crafters.RefreshButton()
end

-- The player's answer for one profession (the dialog), or every one (/syl crafter on|off).
function Crafters.Choose(key, yes)
	local choices = Crafters.Choices()
	local was = #Crafters.Listed()
	if key then
		choices[key] = yes and true or false
		if yes then Prefs().private = nil end
	else
		for k in pairs(Crafters.Mine()) do choices[k] = yes and true or false end
		Prefs().private = not yes or nil
		Prefs().told = true
	end
	local now = #Crafters.Listed()
	local off = SelfOff()
	if yes and off then
		-- (1.1, review: kept, and listed once the moderators put us back on.)
		ns.Print(ns.Moderation.YouText(off))
	elseif yes then
		Crafters.SendListing(true)
		ns.Print(L.CRAFTER_LISTED)
	elseif was > 0 then
		-- Unlisted: the board forgets us at once (1.1 clients), or shows what is still listed.
		if now == 0 then
			lastListing, lastListingText, lastListingKeys = -math.huge, nil, nil
			ns.Comm.Send("CHANNEL", "W0~", "crafterlist")
		else
			Crafters.SendListing(true)
		end
		ns.Print(L.CRAFTER_UNLISTED)
	elseif key == nil and not yes then
		ns.Print(L.CRAFTER_YOU_PRIVATE) -- (private before anything was listed)
	else
		ns.Print(L.CRAFTER_NOT_LISTED)
	end
	Changed()
end

-- Our professions listed, as the board shows them.
function Crafters.Listed()
	local out = {}
	for key, p in pairs(Crafters.Mine()) do
		if Crafters.IsListed(key) and type(p) == "table" then out[#out + 1] = p end
	end
	table.sort(out, function(a, b) return (a.key or "") < (b.key or "") end)
	return out
end

-- Our listing, when due (force: a new yes, or its time to be repeated, LIST_EVERY). Otherwise by
-- what changed since the one sent last (the 1.1 review: a crafter levelling sent one every 2
-- minutes, and a login two): a profession listed or taken off, CHANGED_GAP after it at the
-- soonest; its skill or how many recipes (a skill up while crafting), LIST_GAP after it; nothing,
-- LIST_EVERY (the repeat). A change too soon waits for the board's ticker.
Crafters.CHANGED_GAP = 120
local changedWaiting = false
local loginWait = false -- after login, our first listing waits for its own draw (Crafters.OnLogin)
function Crafters.SendListing(force)
	-- (1.1, review: while the moderators have us off, nothing: the next tick sends it once
	-- we are back on.)
	if not ns.IsMember() or SelfOff() then return false end
	local listed = Crafters.Listed()
	if #listed == 0 then return false end
	local head = ("W1~%s~"):format(Clean(ns.GuildInfo("player"), 72))
	local parts, keys, size = {}, {}, #head
	for i = 1, math.min(#listed, Crafters.PROFS_MAX) do
		local p = listed[i]
		local e = ("%s:%s:%d:%d:%d"):format(p.key, p.name, p.rank or 0, p.max or 0, #(p.recipes or {}))
		if size + #e + 1 <= 250 then parts[#parts + 1], keys[#keys + 1], size = e, p.key, size + #e + 1 end -- (one message)
	end
	local text, keyText = head .. table.concat(parts, ","), table.concat(keys, ",")
	local now = ns.Now()
	if not force then
		local gap = text == lastListingText and Crafters.LIST_EVERY
			or keyText ~= lastListingKeys and Crafters.CHANGED_GAP or Crafters.LIST_GAP
		if now - lastListing < gap then
			changedWaiting = text ~= lastListingText
			return false
		end
	end
	lastListing, lastListingText, lastListingKeys, changedWaiting = now, text, keyText, false
	ns.Comm.Send("CHANNEL", text, "crafterlist")
	return true
end

---------------------------------------------------------------------------
-- The board: everyone's listings (this session, from the channel)
---------------------------------------------------------------------------

function Crafters.HandleListing(dist, sender, text)
	if dist ~= "CHANNEL" or type(text) ~= "string" or #text > 255 then return end
	sender = ns.FullName(sender)
	if text == "W0~" then
		if board[sender] then
			board[sender], boardCount = nil, boardCount - 1
			Changed()
		end
		return
	end
	local guild, list = text:match("^W1~([^~]+)~([^~]+)$")
	if not guild or #guild > 72 or not ns.IsFederation(guild) then return end
	-- 1.1 (review): a name the moderators took off (net-off): not listed, and off the board.
	if Off(sender, guild) then
		if board[sender] then
			board[sender], boardCount = nil, boardCount - 1
			Changed()
		end
		return
	end
	if not ns.Data.ClaimGuild(sender, guild) then return end
	local profs = {}
	for entry in list:gmatch("[^,]+") do
		local key, name, rank, max, n = entry:match("^([^:]+):([^:]+):(%d+):(%d+):(%d+)$")
		rank, max, n = Num(rank, 9999), Num(max, 9999), Num(n, 9999)
		if key and #key <= 24 and #name <= 24 and rank and max and n and #profs < Crafters.PROFS_MAX then
			profs[#profs + 1] = { key = key, name = name, rank = rank, max = max, n = n }
		end
	end
	if #profs == 0 then return end
	if not board[sender] then
		if boardCount >= Crafters.BOARD_MAX then
			-- (The one heard longest ago goes.)
			local oldest, at = nil, math.huge
			for name, e in pairs(board) do if e.t < at then oldest, at = name, e.t end end
			if oldest then board[oldest], boardCount = nil, boardCount - 1 end
		end
		boardCount = boardCount + 1
	end
	board[sender] = { guild = guild, profs = profs, t = ns.Now() }
	Changed()
end
ns.Comm.Handle("W1", function(...) Crafters.HandleListing(...) end)
ns.Comm.Handle("W0", function(...) Crafters.HandleListing(...) end)

-- The board now, listings heard in the last LIST_KEEP: { { name, guild, profs, t } }. Never a
-- crafter the moderators took off since (1.1, review): back on, his next listing shows.
function Crafters.Board()
	local now, out = ns.Now(), {}
	for name, e in pairs(board) do
		if now - e.t > Crafters.LIST_KEEP then
			board[name], boardCount = nil, boardCount - 1
		elseif not Off(name, e.guild) then
			out[#out + 1] = { name = name, guild = e.guild, profs = e.profs, t = e.t }
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

---------------------------------------------------------------------------
-- "Who can make this?": our ask, the crafters' answers
---------------------------------------------------------------------------

-- (2026-11-13, seen in game: Forever has no global GetItemInfo, so every name came out "item N".
-- C_Item first, as Treasury.lua does; the global for clients that still have it.)
local function ItemName(id)
	local fns = { C_Item and C_Item.GetItemNameByID or false, C_Item and C_Item.GetItemInfo or false, GetItemInfo or false }
	for k = 1, 3 do
		local fn = fns[k]
		if type(fn) == "function" then
			local ok, name = pcall(fn, id)
			if ok and type(name) == "string" and name ~= "" then return name end
		end
	end
	return L.CRAFTER_ITEM_N:format(id)
end

-- An ask: an item link (or "item:<id>") or words (3 to 40 bytes). On a click or /syl craft.
function Crafters.Ask(what)
	if not ns.IsMember() then return ns.Print(L.MEMBERS_ONLY) end
	what = tostring(what or "")
	local id = tonumber(what:match("|Hitem:(%d+)") or what:match("^%s*item:(%d+)"))
	local words = not id and Clean(what, 40) or nil
	if not id and (not words or #words < 3) then return ns.Print(L.CRAFTER_ASK_HOW) end
	local now = ns.Now()
	if myAsk and now - myAsk.t < Crafters.ASK_GAP then return ns.Print(L.CRAFTER_ASK_WAIT:format(Crafters.ASK_GAP - (now - myAsk.t))) end
	if Recent(askTimes, 600) >= Crafters.ASKS_PER_10MIN then return ns.Print(L.CRAFTER_ASK_MANY) end
	askTimes[#askTimes + 1] = now
	askCounter = askCounter + 1
	local askId = ns.Codec.Base36(askCounter % 1296)
	myAsk = { id = askId, t = now, item = id, label = id and ItemName(id) or words, answers = {}, count = 0 }
	ns.Comm.Send("CHANNEL", id and ("WQ~%s~i~%d"):format(askId, id) or ("WQ~%s~t~%s"):format(askId, ns.Fold(words)), "crafterask", true)
	ns.Print(L.CRAFTER_ASKED:format(myAsk.label))
	-- (Asked from the small Crafters window: the answers show there; the window's page is left as it is.)
	if not (ns.ChatDock and ns.ChatDock.CraftersShown and ns.ChatDock.CraftersShown()) then ns.Views.ShowPage("crafters") end
	Changed()
	return myAsk
end
function Crafters.MyAsk() return myAsk end

-- Our recipes that answer an ask: an item's id, or words in the recipe's name (ours: our language).
local function Matches(kind, what)
	local out = {}
	local best
	for key, p in pairs(Crafters.Mine()) do
		if Crafters.IsListed(key) and type(p) == "table" then
			local found = {}
			for _, r in ipairs(p.recipes or {}) do
				local hit
				if kind == "i" then hit = r.i == what
				else hit = type(r.n) == "string" and ns.Fold(r.n):find(what, 1, true) ~= nil end
				if hit and #found < Crafters.MATCHES_MAX then found[#found + 1] = r end
			end
			if #found > 0 and (not best or #found > #best.found) then best = { p = p, found = found } end
		end
	end
	return best
end

-- Someone's ask on the channel: answered by whisper, 1 to 8 seconds later, when a profession we
-- listed has a recipe for it (our budget of answers allowing).
function Crafters.HandleAsk(dist, sender, text)
	if dist ~= "CHANNEL" or not ns.IsMember() or #Crafters.Listed() == 0 or SelfOff() then return end
	local askId, kind, what = text:match("^WQ~([0-9a-z][0-9a-z]?)~([it])~(.+)$")
	if not askId then return end
	if kind == "i" then
		what = Num(what, 999999999)
	else
		what = #what >= 3 and #what <= 40 and ns.Fold(Clean(what, 40)) or nil
	end
	if not what then return end
	sender = ns.FullName(sender)
	local now = ns.Now()
	if now - (answered[sender] or -math.huge) < Crafters.ANSWER_SAME then return end
	if Recent(answerTimes, 60) >= Crafters.ANSWER_PER_MIN then return end
	local best = Matches(kind, what)
	if not best then return end
	answered[sender] = now
	answerTimes[#answerTimes + 1] = now
	local entries = {}
	for _, r in ipairs(best.found) do entries[#entries + 1] = ("%d:%d"):format(r.r or 0, r.i or 0) end
	local msg = ("WA~%s~%s~%s~%d~%s"):format(askId, Clean(ns.GuildInfo("player"), 72), best.p.name, best.p.rank or 0, table.concat(entries, ","))
	Crafters.after(1 + Crafters.random() * 7, "crafter answer", function()
		ns.Comm.Whisper(sender, ns.Cut(msg, 250), "crafteranswer " .. sender)
	end)
end
ns.Comm.Handle("WQ", function(...) Crafters.HandleAsk(...) end)

local function Recipes(list, max)
	local out = {}
	for entry in tostring(list or ""):gmatch("[^,]+") do
		local r, i = entry:match("^(%d+):(%d+)$")
		r, i = Num(r, 999999999), Num(i, 999999999)
		if r and i and (r > 0 or i > 0) and #out < max then out[#out + 1] = { r = r > 0 and r or nil, i = i > 0 and i or nil } end
	end
	return out
end

-- A crafter's answer to our last ask (a whisper, within ASK_WAIT).
function Crafters.HandleAnswer(dist, sender, text)
	if dist ~= "WHISPER" or not myAsk or ns.Now() - myAsk.t > Crafters.ASK_WAIT then return end
	local askId, guild, prof, rank, list = text:match("^WA~([0-9a-z]+)~([^~]+)~([^~]+)~(%d+)~([^~]*)$")
	if askId ~= myAsk.id or not ns.IsFederation(guild) or #prof > 24 or not Num(rank, 9999) then return end
	sender = ns.FullName(sender)
	if Off(sender, guild) then return end -- (1.1, review: net-off)
	if myAsk.answers[sender] then return end
	if myAsk.count >= Crafters.ANSWERS_MAX then return end
	local recipes = Recipes(list, Crafters.MATCHES_MAX)
	if #recipes == 0 then return end
	myAsk.answers[sender] = { guild = guild, prof = prof, rank = tonumber(rank), recipes = recipes, t = ns.Now() }
	myAsk.count = myAsk.count + 1
	Changed()
end
ns.Comm.Handle("WA", function(...) Crafters.HandleAnswer(...) end)

---------------------------------------------------------------------------
-- A crafter's recipes, on a click
---------------------------------------------------------------------------

function Crafters.AskList(crafter, key)
	local k = crafter .. "~" .. key
	local now = ns.Now()
	if now - (asked[k] or -math.huge) < Crafters.LIST_SAME then return false end
	asked[k] = now
	lists[k] = { parts = {}, t = now }
	listStats.asked = listStats.asked + 1
	ns.Log("crafters: asked %s for their %s recipes", crafter, key)
	ns.Comm.Whisper(crafter, "WR~" .. key, "crafterlistask " .. k)
	-- 3b (2026-11-13, seen in game): a crafter still on 1.3.3 answers each asker once per 2 minutes
	-- whatever the profession, in silence: asked again by itself once, just after that window.
	local mine = lists[k]
	if not busyRetried[k] then
		Crafters.after(Crafters.LIST_SAME + 5, "crafter list retry after silence", function()
			if lists[k] == mine and not mine.n and not mine.busy and not busyRetried[k] then
				busyRetried[k] = true
				asked[k] = nil
				Crafters.AskList(crafter, key)
			end
		end)
	end
	Changed()
	return true
end

-- Our lists' parts, one each LIST_PACE while our send queue is short (Comm.QueueSize): the census
-- and every other message of ours keep their place. A list stalled a minute is dropped (its asker
-- asks again).
local function PumpLists()
	local job = listJobs[1]
	if not job then
		listPumping = false
		return
	end
	if ns.Comm.QueueSize and ns.Comm.QueueSize() > Crafters.LIST_QUEUE then
		job.stalls = job.stalls + 1
		if job.stalls * Crafters.LIST_PACE >= 180 then
			table.remove(listJobs, 1)
			listStats.stalled = listStats.stalled + 1
			ns.Log("crafters: recipe list for %s dropped, our send queue stayed full", job.to)
		end
	else
		job.i = job.i + 1
		ns.Comm.Whisper(job.to, ("WL~%s~%d/%d~%s"):format(job.key, job.i, #job.parts, table.concat(job.parts[job.i], ",")), "crafterlist " .. job.to .. job.i)
		if job.i >= #job.parts then table.remove(listJobs, 1) end
	end
	if not listJobs[1] then
		listPumping = false
		return
	end
	Crafters.after(Crafters.LIST_PACE, "crafter list", PumpLists)
end

function Crafters.HandleListAsk(dist, sender, text)
	if dist ~= "WHISPER" or not ns.IsMember() or SelfOff() then return end
	local key = text:match("^WR~([^~]+)$")
	local p = key and Crafters.Mine()[key]
	listStats.askedOfUs = listStats.askedOfUs + 1
	if not p or not Crafters.IsListed(key) then
		listStats.refused = listStats.refused + 1
		ns.Log("crafters: %s asked for our %s recipes: %s", tostring(sender), tostring(key), p and "not listed" or "not read on this character")
		return
	end
	sender = ns.FullName(sender)
	local now = ns.Now()
	-- 3b (2026-11-13): once per asker AND profession each LIST_SAME (it was once per asker, so a second
	-- profession asked within 2 min got silence and hung on "asking..."). The same list again that
	-- soon: silence (the asker's own wait stops it anyway).
	local sentKey = sender .. "~" .. key
	if now - (listSent[sentKey] or -math.huge) < Crafters.LIST_SAME then return end
	-- Busy (lists going out, or LISTS_PER_MIN sent this minute): he is told so, not left waiting
	-- (3b: the minute's cap was silence too); his add-on asks again by itself once.
	if #listJobs >= Crafters.LIST_JOBS or Recent(listTimes, 60) >= Crafters.LISTS_PER_MIN then
		if Recent(busyTimes, 60) < Crafters.BUSY_PER_MIN then
			busyTimes[#busyTimes + 1] = now
			ns.Comm.Whisper(sender, ("WL~%s~0/0~"):format(key), "crafterbusy " .. sender)
		end
		return
	end
	listSent[sentKey] = now
	listTimes[#listTimes + 1] = now
	-- Parts of LIST_BYTES of entries each (a message holds 255 bytes), LIST_PARTS at most.
	local parts, cur = {}, {}
	local size = 0
	for _, r in ipairs(p.recipes or {}) do
		local e = ("%d:%d"):format(r.r or 0, r.i or 0)
		if #cur > 0 and size + #e + 1 > Crafters.LIST_BYTES then
			parts[#parts + 1], cur, size = cur, {}, 0
			if #parts >= Crafters.LIST_PARTS then break end
		end
		cur[#cur + 1], size = e, size + #e + 1
	end
	if #cur > 0 and #parts < Crafters.LIST_PARTS then parts[#parts + 1] = cur end
	if #parts == 0 then return end
	listJobs[#listJobs + 1] = { to = sender, key = key, parts = parts, i = 0, stalls = 0 }
	listStats.sent = listStats.sent + 1
	if not listPumping then
		listPumping = true
		PumpLists()
	end
end
ns.Comm.Handle("WR", function(...) Crafters.HandleListAsk(...) end)

function Crafters.HandleList(dist, sender, text)
	if dist ~= "WHISPER" then return end
	local key, part, parts, list = text:match("^WL~([^~]+)~(%d+)/(%d+)~([^~]*)$")
	sender = ns.FullName(sender)
	if Off(sender) then return end -- (1.1, review: net-off)
	local l = key and lists[sender .. "~" .. key]
	part, parts = Num(part, Crafters.LIST_PARTS), Num(parts, Crafters.LIST_PARTS)
	local now = ns.Now()
	-- (Paced: a part each LIST_PACE; the first LIST_WAIT after we asked, the others ASK_WAIT after the last.)
	if not l or not part or not parts or now - (l.last or l.t) > (l.last and Crafters.ASK_WAIT or Crafters.LIST_WAIT) then
		listStats.late = listStats.late + 1
		return
	end
	if part == 0 and parts == 0 and not l.n then
		listStats.busy = listStats.busy + 1
		-- He is busy sending other players' lists: asked again by itself once, BUSY_WAIT (and a few
		-- random seconds) later (3b); after that, on a click, BUSY_WAIT later.
		local k = sender .. "~" .. key
		l.busy = now
		asked[k] = now - Crafters.LIST_SAME + Crafters.BUSY_WAIT
		if not busyRetried[k] then
			busyRetried[k] = true
			Crafters.after(Crafters.BUSY_WAIT + Crafters.random() * 10, "crafter list retry", function()
				local cur = lists[k]
				if cur and cur.busy and not cur.n then
					asked[k] = nil
					Crafters.AskList(sender, key)
				end
			end)
		end
		return Changed()
	end
	if part < 1 or part > parts then return end
	l.parts[part] = Recipes(list, Crafters.LIST_PER_MSG)
	busyRetried[sender .. "~" .. key] = nil -- (it came: a later "busy" may be retried again)
	listStats.parts = listStats.parts + 1
	l.n, l.last, l.busy = parts, now, nil
	Changed()
end
ns.Comm.Handle("WL", function(...) Crafters.HandleList(...) end)

-- The recipes a crafter sent of a profession, as far as they came: { { r, i } }, or nil.
function Crafters.ListOf(crafter, key)
	local l = lists[crafter .. "~" .. key]
	if not l then return nil end
	local out = {}
	for part = 1, l.n or 0 do
		for _, r in ipairs(l.parts[part] or {}) do out[#out + 1] = r end
	end
	return out, l
end

---------------------------------------------------------------------------
-- The page (the Realm tab)
---------------------------------------------------------------------------

-- A whisper to a crafter, the player's own, in Sylvanistas's whisper window (1.3.0: never the game's
-- chat box, Board.Whisper says why).
local function Whisper(name)
	return ns.UI.WhisperWindow(ns.TellName(name))
end
Crafters.Whisper = Whisper

-- The ask's box: Sylvanistas's own window, part of the item's name (1.3.0: never the game's chat box;
-- /syl craft typed by the player there still takes a shift-clicked link).
function Crafters.AskPrompt()
	ns.ShowDialog("SYLVANISTAS_CRAFT_ASK")
end

function Crafters.Link()
	if not ns.IsMember() then return nil end
	local n = #Crafters.Board()
	return {
		text = "|TInterface\\Icons\\Trade_BlackSmithing:14:14|t " .. Gold(L.CRAFTER_LINK),
		right = n > 0 and Grey(tostring(n)) or nil,
		onClick = function() ns.Views.ShowPage("crafters") end,
		tooltip = function(tt)
			tt:AddLine(L.CRAFTER_LINK, 1, 0.82, 0)
			tt:AddLine(L.CRAFTER_LINK_TIP, 1, 1, 1, true)
		end,
	}
end

-- Under an item's own tooltip on the page (Views' ItemButton, it.tip): the materials of the recipe
-- that makes it, with how many we hold (bags and bank). An item not yet in the client's cache is
-- named by number and asked for, so the next hover names it.
function Crafters.AddReagents(tt, it)
	if not it or not it.recipe then return end
	local g = Crafters.ReagentsOf(it.recipe)
	tt:AddLine(" ")
	if not g then
		tt:AddLine(L.CRAFTER_MATS_UNKNOWN, 0.6, 0.6, 0.6, true)
		return
	end
	tt:AddLine(L.CRAFTER_MATS, 1, 0.82, 0)
	for _, m in ipairs(g) do
		local id, need = tonumber(m.i), tonumber(m.n)
		if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then pcall(C_Item.RequestLoadItemDataByID, id) end
		local icon = ItemIcon(id)
		local have = ItemCount(id)
		local left = (icon and ("|T%s:14:14|t "):format(tostring(icon)) or "") .. ItemName(id)
		local right = have and L.CRAFTER_MATS_HAVE:format(have, need) or ("x%d"):format(need)
		local enough = have and have >= need
		tt:AddDoubleLine(left, right, 1, 1, 1, enough and 0.25 or 0.8, enough and 1 or 0.8, enough and 0.25 or 0.8)
		if left:find(L.CRAFTER_ITEM_N:format(id), 1, true) then
			-- (Named by number: the client hasn't the item yet. Redrawn when it comes, below.)
			namesWaiting[id] = true
			namesOwner = tt.GetOwner and tt:GetOwner() or nil
		end
	end
end

-- An item the tooltip named by number has come (the game's GET_ITEM_INFO_RECEIVED): the tooltip,
-- still over the same recipe, is drawn again, once for every item that came together.
local redrawSoon = false
function Crafters.ItemInfoReceived(itemID)
	itemID = tonumber(itemID)
	if not itemID or not namesWaiting[itemID] then return end
	namesWaiting[itemID] = nil
	if redrawSoon then return end
	redrawSoon = true
	Crafters.after(0.1, "crafter materials names", function()
		redrawSoon = false
		local owner = namesOwner
		if not owner or not GameTooltip:IsShown() or (GameTooltip.GetOwner and GameTooltip:GetOwner() ~= owner) then return end
		if not (owner.item and owner.item.tip == Crafters.AddReagents) then return end
		local onEnter = owner.GetScript and owner:GetScript("OnEnter")
		if onEnter then onEnter(owner) end
	end)
end
pcall(ns.RegisterEvent, "GET_ITEM_INFO_RECEIVED", function(itemID) Crafters.ItemInfoReceived(itemID) end)

local function RecipeItems(recipes)
	local items, others = {}, 0
	for _, r in ipairs(recipes) do
		if r.i then items[#items + 1] = { id = r.i, recipe = r.r, tip = Crafters.AddReagents } else others = others + 1 end
	end
	return items, others
end

---------------------------------------------------------------------------
-- Asking a crafter for one recipe (the user, 2026-11-13): a click on a recipe's item under a crafter
-- opens Sylvanistas's whisper window to them, written: the item's link, the recipe's link and its
-- materials. The player reads, edits and sends it himself (UI.WhisperText); nothing goes on its own.
---------------------------------------------------------------------------

Crafters.WHISPER_MAX = 255 -- a whisper's bytes; a link is never cut (the server drops a broken one)

-- An item's link from the game (Forever: C_Item; no global GetItemInfo there), or nil if not loaded.
function Crafters.ItemLink(id)
	local fns = { C_Item and C_Item.GetItemInfo or false, GetItemInfo or false }
	for k = 1, 2 do
		local fn = fns[k]
		if type(fn) == "function" then
			local ok, _, link = pcall(fn, id)
			if ok and type(link) == "string" and link:find("|H", 1, true) then return link end
		end
	end
	return nil
end

-- A recipe's own link (the profession's line, e.g. "[Engineering: Gold Power Core]"), or nil.
function Crafters.RecipeLink(recipe)
	if not recipe then return nil end
	local fns = { C_TradeSkillUI and C_TradeSkillUI.GetRecipeLink or false, C_Spell and C_Spell.GetSpellLink or false, GetSpellLink or false }
	for k = 1, 3 do
		local fn = fns[k]
		if type(fn) == "function" then
			local ok, link = pcall(fn, recipe)
			if ok and type(link) == "string" and link:find("|H", 1, true) then return link end
		end
	end
	return nil
end

-- The whisper, longest form that fits: item + recipe + materials, then without the materials, then
-- without the recipe's link.
function Crafters.AskText(it)
	local item = Crafters.ItemLink(it.id) or ItemName(it.id)
	local recipe = Crafters.RecipeLink(it.recipe)
	local mats = {}
	for _, m in ipairs(Crafters.ReagentsOf(it.recipe) or {}) do
		mats[#mats + 1] = ("%d %s"):format(tonumber(m.n) or 1, ItemName(tonumber(m.i)))
	end
	local base = L.CRAFTER_ASK_WHISPER:format(item)
	local tries = {}
	if recipe and #mats > 0 then tries[#tries + 1] = base .. " " .. recipe .. " " .. L.CRAFTER_ASK_MATS:format(table.concat(mats, ", ")) end
	if recipe then tries[#tries + 1] = base .. " " .. recipe end
	if #mats > 0 then tries[#tries + 1] = base .. " " .. L.CRAFTER_ASK_MATS:format(table.concat(mats, ", ")) end
	tries[#tries + 1] = base
	for _, text in ipairs(tries) do
		if #text <= Crafters.WHISPER_MAX then return text end
	end
	return base:sub(1, Crafters.WHISPER_MAX) -- (an item's name alone that long: never in practice)
end

-- Shift-click on a crafter's recipe while the small chat shows (ChatDock.lua, the user, 2026-11-13):
-- "@Crafter [item] " in its box, the rest for the player to write (the name in the line is a mention
-- for them, Mentions.lua). True when it went there; else the game's own shift-click (a chat link).
function Crafters.TagInChat(crafter, it)
	local D = ns.ChatDock
	if not crafter or not it or not it.id or not (D and D.IsShown and D.IsShown()) then return false end
	local link = Crafters.ItemLink(it.id) or ("[" .. ItemName(it.id) .. "]")
	return ns.ChatWindow.InsertText(("@%s %s "):format(ns.DisplayName(crafter), link)) == true
end

function Crafters.AskFor(crafter, it)
	if not crafter or not it or not it.id then return end
	if ns.UI and ns.UI.WhisperText then return ns.UI.WhisperText(ns.TellName(crafter), Crafters.AskText(it)) end
end

-- A crafter's recipes as an items row: a click on one asks them for it.
function Crafters.AskRow(crafter, items)
	return { indent = 2, items = items, itemHint = L.CRAFTER_ITEM_HINT:format(ns.DisplayName(crafter)),
		onItem = function(it) Crafters.AskFor(crafter, it) end,
		onShiftItem = function(it) return Crafters.TagInChat(crafter, it) end }
end

-- A crafter's name on the page, its colour saying the branch (the user, 2026-11-13: the guild only on
-- hover, the narrow window cut it): soft parchment for Sylvanistas, blood red for Sylvanistas
-- Underground (the user's picks: no Forever class has either; the first pink read as a Paladin's);
-- any other guild grey, its name still beside it (no colour of its own). Tooltips keep the guild.
Crafters.MAIN_COLOUR = "|cffe8dcc0"
Crafters.UNDERGROUND_COLOUR = "|cffc0392b"
function Crafters.NameIn(name, guild)
	local who = ns.DisplayName(name)
	if guild == ns.GUILD_NAME then return Crafters.MAIN_COLOUR .. who .. "|r" end
	if guild == ns.ALT_GUILD_NAME then return Crafters.UNDERGROUND_COLOUR .. who .. "|r" end
	return Grey(who) .. "  " .. Grey("<" .. tostring(guild) .. ">")
end

-- The page's lines; `q`, the Realm's search: crafters whose name, guild or profession holds it.
-- `view`: "dock" for the small Crafters window (ChatDock.lua): what shows opened is its own, and no
-- "Back" line (it is a window, not a page); else the Realm tab's page.
function Crafters.Lines(q, view)
	local open = openBy[view == "dock" and "dock" or "main"]
	local lines = {}
	if view ~= "dock" then lines[1] = { text = Gold(L.CHATS_BACK), onClick = function() ns.Views.ShowPage(nil) end, gapAfter = true } end
	-- The title says the colours (2026-11-13): "Sylvanistas" in the main guild's, "(Underground)" in the alt's.
	local title = L.CRAFTER_TITLE:gsub("Sylvanistas", Crafters.MAIN_COLOUR .. "Sylvanistas|r", 1)
	title = title .. " " .. Crafters.UNDERGROUND_COLOUR .. L.CRAFTER_UNDERGROUND_TAG .. "|r"
	lines[#lines + 1] = { header = true, text = title,
		tooltip = function(tt) tt:AddLine(L.CRAFTER_TITLE, 1, 0.82, 0); tt:AddLine(L.CRAFTER_ABOUT, 1, 1, 1, true) end }
	if not q then
		lines[#lines + 1] = { text = Green(L.CRAFTER_ASK), onClick = function() Crafters.AskPrompt() end,
			tooltip = function(tt) tt:AddLine(L.CRAFTER_ASK, 1, 0.82, 0); tt:AddLine(L.CRAFTER_ASK_TIP, 1, 1, 1, true) end }
		-- Our own listing, and how to change it.
		-- 1.3.0: a click opens it (each profession, its skill, its recipes, when it was read); Go private
		-- on the row, behind typing PRIVACY (Crafters.AskUnlist). Private: the way back, one click.
		local listed = Crafters.Listed()
		if Crafters.Private() then
			lines[#lines + 1] = { text = Grey(L.CRAFTER_YOU_PRIVATE),
				actions = { { text = L.CRAFTER_LIST_ME, tooltip = L.CRAFTER_LIST_ME_TIP, onClick = function()
					if next(Crafters.Mine()) == nil then
						Prefs().private = nil
						ns.Print(L.CRAFTER_HOW_LIST)
					else
						Crafters.Choose(nil, true)
					end
				end } } }
		elseif #listed > 0 then
			local names = {}
			for _, p in ipairs(listed) do names[#names + 1] = ("%s %d"):format(p.name, p.rank or 0) end
			-- 1.3.0: read but turned off (an earlier no, or the profession window's button), each with
			-- its own List when opened.
			local off = {}
			for key, p in pairs(Crafters.Mine()) do
				if type(p) == "table" and not Crafters.IsListed(key) then off[#off + 1] = p end
			end
			table.sort(off, function(a, b) return (a.name or "") < (b.name or "") end)
			local offNames = {}
			for _, p in ipairs(off) do offNames[#offNames + 1] = p.name end
			lines[#lines + 1] = { text = (open.mine and "[-] " or "[+] ") .. Grey(L.CRAFTER_YOU:format(table.concat(names, ", "))
				.. (#off > 0 and ("  ·  " .. L.CRAFTER_YOU_OFF:format(table.concat(offNames, ", "))) or "")),
				actions = { { text = L.CRAFTER_GO_PRIVATE, tooltip = L.CRAFTER_UNLIST_TIP, onClick = function() Crafters.AskUnlist() end } },
				onClick = function()
					open.mine = not open.mine or nil
					Crafters.Redraw()
				end,
				tooltip = function(tt) tt:AddLine(L.CRAFTER_YOU_TITLE, 1, 0.82, 0); tt:AddLine(L.CRAFTER_YOU_TIP, 1, 1, 1, true) end }
			if open.mine then
				for _, p in ipairs(listed) do
					local recipes = type(p.recipes) == "table" and p.recipes or {}
					lines[#lines + 1] = { indent = 1, text = Gold(p.name),
						right = Grey(L.CRAFTER_SKILL:format(p.rank or 0, p.max or 0, #recipes) .. (p.t and ("  ·  " .. ns.Ago(p.t)) or "")),
						tooltip = function(tt)
							tt:AddLine(p.name, 1, 0.82, 0)
							tt:AddLine(L.CRAFTER_MINE_TIP:format(p.rank or 0, p.max or 0, #recipes, p.t and ns.Ago(p.t) or "?"), 1, 1, 1, true)
						end }
					local items, others = RecipeItems(recipes)
					if #items > 0 then lines[#lines + 1] = { indent = 2, items = items } end
					if others > 0 then lines[#lines + 1] = { indent = 2, text = Grey(L.CRAFTER_OTHERS:format(others)) } end
				end
				for _, p in ipairs(off) do
					local key = p.key
					lines[#lines + 1] = { indent = 1, text = Grey(p.name .. "  " .. L.CRAFTER_OFF_MARK),
						right = Grey(L.CRAFTER_SKILL:format(p.rank or 0, p.max or 0, type(p.recipes) == "table" and #p.recipes or 0)),
						actions = { { text = L.CRAFTER_LIST_ONE, tooltip = L.CRAFTER_LIST_ONE_TIP:format(p.name), onClick = function() Crafters.Choose(key, true) end } } }
				end
			end
		elseif next(Crafters.Mine()) ~= nil then
			-- (Read, but each one turned down: an earlier no, kept. One click lists them all.)
			local names = {}
			for _, p in pairs(Crafters.Mine()) do if type(p) == "table" and p.name then names[#names + 1] = p.name end end
			table.sort(names)
			lines[#lines + 1] = { text = Grey(L.CRAFTER_YOU_NOT_LISTED:format(table.concat(names, ", "))),
				actions = { { text = L.CRAFTER_LIST_ME, tooltip = L.CRAFTER_LIST_ME_TIP, onClick = function() Crafters.Choose(nil, true) end } } }
		else
			lines[#lines + 1] = { text = Grey(L.CRAFTER_HOW_LIST) }
		end
		lines[#lines].gapAfter = true
		-- The answers to our last ask.
		local a = myAsk
		if a then
			local answers = {}
			for name, e in pairs(a.answers) do
				if not Off(name, e.guild) then answers[#answers + 1] = { name = name, e = e } end -- (1.1: net-off)
			end
			table.sort(answers, function(x, y)
				if x.e.rank ~= y.e.rank then return x.e.rank > y.e.rank end
				return x.name < y.name
			end)
			lines[#lines + 1] = { header = true, text = L.CRAFTER_CAN_MAKE:format(a.label),
				right = Grey(#answers == 0 and (ns.Now() - a.t < Crafters.ASK_WAIT and L.CRAFTER_WAITING or L.CRAFTER_NOBODY) or tostring(#answers)) }
			for _, x in ipairs(answers) do
				local who = ns.DisplayName(x.name)
				lines[#lines + 1] = { indent = 1, key = x.name,
					text = Crafters.NameIn(x.name, x.e.guild), right = Gold(L.CRAFTER_WHISPER) .. "  " .. Grey(("%s %d"):format(x.e.prof, x.e.rank)),
					onClick = function() Whisper(x.name) end,
					tooltip = function(tt)
						tt:AddLine(who .. "  <" .. x.e.guild .. ">", 1, 0.82, 0)
						for _, r in ipairs(x.e.recipes) do
							if r.i then tt:AddLine(ItemName(r.i), 1, 1, 1) end
						end
						tt:AddLine(L.CRAFTER_WHISPER_TIP:format(who), 0.6, 0.6, 0.6, true)
					end }
				local items = RecipeItems(x.e.recipes)
				if #items > 0 then lines[#lines + 1] = Crafters.AskRow(x.name, items) end
			end
			lines[#lines].gapAfter = true
		end
	end
	-- The board: by profession, the highest skill first.
	local byProf, profs = {}, {}
	for _, c in ipairs(Crafters.Board()) do
		for _, p in ipairs(c.profs) do
			if not q or ns.Holds(q, ns.DisplayName(c.name), c.guild, p.name) then
				local k = ns.Fold(p.name)
				if not byProf[k] then
					byProf[k] = { name = p.name, list = {} }
					profs[#profs + 1] = byProf[k]
				end
				table.insert(byProf[k].list, { c = c, p = p })
			end
		end
	end
	table.sort(profs, function(a, b) return a.name < b.name end)
	if #profs == 0 then
		lines[#lines + 1] = { text = Grey(q and L.SEARCH_NO_MATCH or L.CRAFTER_EMPTY) }
		return lines
	end
	for _, group in ipairs(profs) do
		table.sort(group.list, function(a, b)
			if a.p.rank ~= b.p.rank then return a.p.rank > b.p.rank end
			return a.c.name < b.c.name
		end)
		lines[#lines + 1] = { header = true, text = group.name, right = Grey(tostring(#group.list)) }
		for _, e in ipairs(group.list) do
			local c, p = e.c, e.p
			local who = ns.DisplayName(c.name)
			local id = c.name .. "~" .. p.key
			local opened = open[id] == true
			lines[#lines + 1] = { indent = 1, key = c.name,
				text = (opened and "[-] " or "[+] ") .. Crafters.NameIn(c.name, c.guild),
				right = Grey(L.CRAFTER_SKILL:format(p.rank, p.max, p.n)),
				onClick = function()
					open[id] = not opened or nil
					Crafters.Redraw()
				end,
				tooltip = function(tt)
					tt:AddLine(who .. "  <" .. c.guild .. ">", 1, 0.82, 0)
					tt:AddLine(L.CRAFTER_ROW_TIP:format(p.name, p.rank, p.n, ns.Ago(c.t)), 1, 1, 1, true)
				end }
			if opened then
				-- A whisper already written asking them to open this profession (the user, 2026-11-13).
				lines[#lines + 1] = { indent = 2, text = Gold(L.CRAFTER_WHISPER_TO:format(who)),
					onClick = function()
						if ns.UI and ns.UI.WhisperText then ns.UI.WhisperText(ns.TellName(c.name), L.CRAFTER_LINK_ASK:format(p.name)) else Whisper(c.name) end
					end,
					tooltip = function(tt) tt:AddLine(L.CRAFTER_WHISPER_TO:format(who), 1, 0.82, 0); tt:AddLine(L.CRAFTER_LINK_ASK_TIP, 1, 1, 1, true) end }
				local recipes, l = Crafters.ListOf(c.name, p.key)
				if not recipes or (l.busy and #recipes == 0) then
					-- (His addon busy with other players' lists: he said so; a click asks again.)
					local busy = l and l.busy
					lines[#lines + 1] = { indent = 2, text = busy and Grey(L.CRAFTER_LIST_BUSY) or Gold(L.CRAFTER_SHOW_RECIPES),
						onClick = function() Crafters.AskList(c.name, p.key) end,
						tooltip = function(tt) tt:AddLine(L.CRAFTER_SHOW_RECIPES, 1, 0.82, 0); tt:AddLine(L.CRAFTER_SHOW_RECIPES_TIP, 1, 1, 1, true) end }
				else
					local items, others = RecipeItems(recipes)
					if #items > 0 then lines[#lines + 1] = Crafters.AskRow(c.name, items) end
					local got = 0
					for part = 1, l.n or 0 do if l.parts[part] then got = got + 1 end end
					if #recipes == 0 or got < (l.n or 1) then
						local waiting = ns.Now() - (l.last or l.t) < (l.last and Crafters.ASK_WAIT or Crafters.LIST_WAIT)
						if waiting then
							lines[#lines + 1] = { indent = 2, text = Grey(L.CRAFTER_WAITING) }
						elseif not l.n then
							-- 1.3.0: nothing came back (offline, out of reach, or busy): said, and a click asks again.
							lines[#lines + 1] = { indent = 2, text = Grey(L.CRAFTER_NO_ANSWER),
								onClick = function()
									asked[c.name .. "~" .. p.key] = nil
									Crafters.AskList(c.name, p.key)
								end,
								tooltip = function(tt) tt:AddLine(L.CRAFTER_SHOW_RECIPES, 1, 0.82, 0); tt:AddLine(L.CRAFTER_NO_ANSWER_TIP, 1, 1, 1, true) end }
						else
							lines[#lines + 1] = { indent = 2, text = Grey(L.CRAFTER_LIST_PART:format(got, l.n)) }
						end
					end
					if others > 0 then lines[#lines + 1] = { indent = 2, text = Grey(L.CRAFTER_OTHERS:format(others)) } end
				end
			end
		end
		lines[#lines].gapAfter = true
	end
	return lines
end

-- Going private (1.3.0, the user's call): a click on Go private, then the word typed
-- (L.CRAFTER_PRIVATE_WORD, PRIVACY, any case), so a stray click never does it. /syl crafter off and
-- the privacy page's switch, typed or picked on purpose, need no word.
local function WordTyped(text)
	return tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""):upper() == L.CRAFTER_PRIVATE_WORD:upper()
end
function Crafters.AskUnlist()
	ns.ShowDialog("SYLVANISTAS_CRAFTER_REMOVE", L.CRAFTER_PRIVATE_WORD)
end
function Crafters.GoPrivate()
	openBy.main.mine, openBy.dock.mine = nil, nil
	Crafters.Choose(nil, false)
	Crafters.Redraw()
end
-- (The game's popup greys its button until the word is typed; Sylvanistas's own window, Dialog.lua,
-- can't: there a wrong word keeps the dialog up, with a line that says why.)
local function PrivateButton(popup)
	return popup and (popup.button1 or (popup.GetButton and popup:GetButton(1)))
end
StaticPopupDialogs["SYLVANISTAS_CRAFTER_REMOVE"] = {
	text = L.CRAFTER_PRIVATE_ASK,
	button1 = L.CRAFTER_GO_PRIVATE,
	button2 = CANCEL or "Cancel",
	hasEditBox = true,
	editBoxWidth = 160,
	maxLetters = 16,
	OnShow = function(self)
		local eb = self.editBox or self.EditBox
		if eb then eb:SetText(""); eb:SetFocus() end
		local b = PrivateButton(self)
		if b then b:Disable() end
	end,
	EditBoxOnTextChanged = function(self)
		local b = PrivateButton(self:GetParent())
		if b then b:SetEnabled(WordTyped(self:GetText())) end
	end,
	OnAccept = function(self)
		local eb = self.editBox or self.EditBox
		if not WordTyped(eb and eb:GetText()) then
			ns.Print(L.TYPE_WORD_FIRST:format(L.CRAFTER_PRIVATE_WORD))
			return true
		end
		ns.SafeCall("crafter private", Crafters.GoPrivate)
	end,
	EditBoxOnEnterPressed = function(self)
		if not WordTyped(self:GetText()) then return ns.Print(L.TYPE_WORD_FIRST:format(L.CRAFTER_PRIVATE_WORD)) end
		self:GetParent():Hide()
		ns.SafeCall("crafter private", Crafters.GoPrivate)
	end,
	EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}
-- The notice at our first listing: listed already; Go private undoes it at once.
StaticPopupDialogs["SYLVANISTAS_CRAFTER_LISTED"] = {
	text = L.CRAFTER_LISTED_NOTICE,
	button1 = L.CRAFTER_KEEP_LISTED,
	button2 = L.CRAFTER_GO_PRIVATE,
	OnCancel = function(_, _, reason)
		if reason == "clicked" then ns.SafeCall("crafter private", Crafters.AskUnlist) end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

-- The ask's box (gamepad UI).
StaticPopupDialogs["SYLVANISTAS_CRAFT_ASK"] = {
	text = L.CRAFTER_ASK_PROMPT,
	button1 = L.CRAFTER_ASK_BTN,
	button2 = CANCEL or "Cancel",
	hasEditBox = true,
	editBoxWidth = 260,
	maxLetters = 40,
	OnShow = function(self)
		local eb = self.editBox or self.EditBox
		if eb then eb:SetText(""); eb:SetFocus() end
	end,
	OnAccept = function(self)
		local eb = self.editBox or self.EditBox
		ns.SafeCall("craft ask", Crafters.Ask, eb and eb:GetText())
	end,
	EditBoxOnEnterPressed = function(self)
		local text = self:GetText()
		self:GetParent():Hide()
		ns.SafeCall("craft ask", Crafters.Ask, text)
	end,
	EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

-- `/syl crafter [on|off]`: every profession read listed or unlisted; alone, what is listed.
function Crafters.Slash(word)
	word = tostring(word or ""):lower()
	if word == "on" then
		if next(Crafters.Mine()) == nil then return ns.Print(L.CRAFTER_HOW_LIST) end
		return Crafters.Choose(nil, true)
	elseif word == "off" then
		return Crafters.Choose(nil, false)
	end
	local names = {}
	for _, p in ipairs(Crafters.Listed()) do names[#names + 1] = ("%s %d"):format(p.name, p.rank or 0) end
	ns.Print(#names > 0 and L.CRAFTER_YOU:format(table.concat(names, ", ")) or L.CRAFTER_HOW_LIST)
end

ns.RealmPages = ns.RealmPages or {}
table.insert(ns.RealmPages, { key = "crafters", Link = function() return Crafters.Link() end, Lines = function(q) return Crafters.Lines(q) end, tip = "CRAFTER" })

-- Each minute: our listing again every LIST_EVERY, or a change that waited its time; the board
-- forgets who went quiet. (Not before our login's own listing: one listing at a login.)
function Crafters.Tick()
	if not loginWait then
		if ns.Now() - lastListing >= Crafters.LIST_EVERY then
			Crafters.SendListing(true)
		elseif changedWaiting then
			Crafters.SendListing()
		end
	end
	Crafters.Board()
end

-- The profession's data can come a moment after its window opens: read then, and again when the
-- game says its list changed while the window is up.
local function Soon(craft)
	if pendingRead then return end
	pendingRead = true
	ns.After(0.5, "crafter read", function()
		pendingRead = nil
		Crafters.Opened(craft)
	end)
end
local shown = {}
-- 1.3.0: the board kept for a /reload or the next login (per realm group, SavedVariables): a
-- listing is repeated only every LIST_EVERY, so a client that forgot it at each /reload showed an
-- empty board until the next repeat. Kept as heard, until LIST_KEEP after it was last heard; only
-- what HandleListing would take comes back.
function Crafters.Restore(now)
	if not ns.rdb then return end
	now = now or ns.Now()
	local saved = ns.rdb.crafterBoard
	if type(saved) == "table" and saved ~= board then
		for name, e in pairs(saved) do
			local fine = type(name) == "string" and not name:find("[|%c]") and type(e) == "table" and type(e.guild) == "string"
				and not e.guild:find("[|%c]") and tonumber(e.t) and now - e.t <= Crafters.LIST_KEEP and type(e.profs) == "table"
			if fine and not board[name] and boardCount < Crafters.BOARD_MAX then
				local profs = {}
				for _, p in ipairs(e.profs) do
					if type(p) == "table" and type(p.key) == "string" and type(p.name) == "string" and #profs < Crafters.PROFS_MAX
						and not (p.key .. p.name):find("[|%c]") then
						profs[#profs + 1] = { key = p.key, name = p.name, rank = Num(p.rank, 9999) or 0, max = Num(p.max, 9999) or 0, n = Num(p.n, 9999) or 0 }
					end
				end
				if #profs > 0 then
					board[name] = { guild = e.guild, profs = profs, t = e.t }
					boardCount = boardCount + 1
				end
			end
		end
	end
	ns.rdb.crafterBoard = board -- (the same table: what is heard from now on is kept with it)
end

function Crafters.OnLogin()
	Crafters.Restore()
	for _, ev in ipairs({ "TRADE_SKILL_SHOW", "CRAFT_SHOW" }) do
		pcall(ns.RegisterEvent, ev, function()
			shown[ev] = true
			Soon(ev == "CRAFT_SHOW")
		end)
	end
	for ev, show in pairs({ TRADE_SKILL_CLOSE = "TRADE_SKILL_SHOW", CRAFT_CLOSE = "CRAFT_SHOW" }) do
		pcall(ns.RegisterEvent, ev, function() shown[show] = nil end)
	end
	-- (A read's own data arriving: once it is loaded, the same read, no question asked twice.)
	for ev, show in pairs({ TRADE_SKILL_LIST_UPDATE = "TRADE_SKILL_SHOW", TRADE_SKILL_UPDATE = "TRADE_SKILL_SHOW", CRAFT_UPDATE = "CRAFT_SHOW" }) do
		pcall(ns.RegisterEvent, ev, function() if shown[show] then Soon(show == "CRAFT_SHOW") end end)
	end
	-- Our listing again every LIST_EVERY (the first a minute or two after login, for what was
	-- listed before, unless a profession opened meanwhile sent it); the board forgets who went quiet.
	loginWait = true
	ns.After(60 + Crafters.random() * 60, "crafter listing", function()
		loginWait = false
		Crafters.SendListing()
	end)
	ns.Every(60, "crafter board", function() Crafters.Tick() end)
end
ns.On("LOGIN", function() Crafters.OnLogin() end)

-- Tests start from a clean state.
function Crafters.Reset()
	wipe(board); boardCount = 0
	myAsk, askCounter, pendingRead = nil, 0, nil
	wipe(askTimes); wipe(answered); wipe(answerTimes); wipe(listSent); wipe(listTimes); wipe(lists); wipe(asked); wipe(busyRetried); wipe(openBy.main); wipe(openBy.dock); wipe(questioned)
	lastListing, lastListingText, lastListingKeys, changedWaiting, loginWait = -math.huge, nil, nil, false, false
	wipe(listJobs); wipe(busyTimes); listPumping = false
	wipe(reagentTried); wipe(namesWaiting); namesOwner = nil
end

-- 1.3.0: the privacy page's line (/syl privacy): listed by default, private with one switch.
-- (At login: Consent.lua loads after this file.)
ns.On("LOGIN", function()
	if not (ns.Consent and not ns.Consent.missing and ns.Consent.Register) then return end
	ns.Consent.Register({ key = "crafters", label = "CRAFTER_CONSENT", text = "CRAFTER_CONSENT_TEXT",
		shown = function() return ns.IsMember() end,
		get = function() return not Crafters.Private() end,
		set = function(on)
			if on and next(Crafters.Mine()) == nil then Prefs().private = nil; Prefs().told = true; return end
			Crafters.Choose(nil, on and true or false)
		end })
end)

-- /syl bug: the board, our listing, and the recipe lists asked and answered this session.
function Crafters.StatusLine()
	local st = listStats
	return ("window %s  |  board %d  |  listed %d%s  |  lists: asked %d, parts in %d, late %d, busy %d  |  asked of us %d, refused %d, sent %d, stalled %d  |  queue %d"):format(
		windowName .. " " .. Where(windowFrame), boardCount, #Crafters.Listed(), Crafters.Private() and " (private)" or "", st.asked, st.parts, st.late, st.busy,
		st.askedOfUs, st.refused, st.sent, st.stalled, #listJobs)
end

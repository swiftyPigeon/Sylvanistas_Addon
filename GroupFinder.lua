local ADDON, ns = ...
local L = ns.L

-- The Group Finder (1.4.0, the user, 2026-11-30): a dungeon group among the Sylvanistas guilds. One player
-- (the leader) picks a dungeon that fits their level and their own role, and presses Search. Every
-- Sylvanistas player with the add-on whose level fits it, who is solo, outside an instance, out of combat and
-- has not turned the asks off, gets a role check: join as Tank, Healer or DPS? Those who join answer the
-- leader alone. The leader's add-on picks the group as answers come (a warlock first, for the summons, when
-- the dungeon is level 20 or more: the summon comes at 20; then a tank, a healer, damage to fill five) and
-- the leader's "Form group" sends the game's invites, tells the ones picked their role, and the others that
-- the group is full. Opened from the candle in the small chat's title bar (ChatDock.lua) and from its banner (or side tab) in
-- the game's Looking For Group window (under Custom, or under Mastercraft's "Looking For Crafter").
--   I1~<id>~<dungeon>~<min>~<max>~<level>~<name>  a search, on the channel (dungeon: a<activityID> from the
--                                                 game's group finder, or b<n> from GF.DUNGEONS)
--   I0~<id>                                       the search is over (formed or stopped), on the channel
--   I2~<id>~<roles>~<level>~<CLASS>               I join (roles: some of T, H, D), whisper to the leader
--   I3~<id>~<role>                                you're in, as that role: an invite follows (whisper)
--   I4~<id>                                       the group is full without you (whisper)
-- Older clients ignore all of them.

local GF = {}
ns.GroupFinder = GF

GF.SEARCH_FOR = 5 * 60      -- a search takes answers this long
GF.SEARCH_GAP = 30          -- seconds between two searches of ours
GF.ASK_FOR = 60             -- a role check stays up this long
GF.LEADER_GAP = 60          -- one role check from the same leader this often
GF.MAX_ANSWERS = 40
GF.SUMMON_LEVEL = 20        -- a warlock summons from this level (Classic's; the user's rule, 2026-11-30)
GF.BELOW, GF.ABOVE = 2, 2   -- a dungeon fits a level this far under its lowest and over its highest
GF.INVITE_GAP = 1.5
GF.TAB_INSET = 0            -- pixels our candle sits inside the game tab's icon place (its corners are cut instead)
GF.TAB_ICON = "Interface\\AddOns\\Sylvanistas\\media\\candletab128" -- the candle, right corners cut at 45 degrees (tools/art/cutcorners.py)
GF.SLOTS = { T = 1, H = 1, D = 3 }
GF.ROLES = { "T", "H", "D" }
-- The Group Finder's icon (the user, 2026-11-30): the candle of the banner's picture, cut square.
GF.ICON = "Interface\\AddOns\\Sylvanistas\\media\\candle128"
-- The banner's picture (the user's, 2026-11-30: a kobold's candle on a table, a skull, a soulstone): 1024 x 256,
-- the picture in rows ART_TOP to ART_BOTTOM (black above and below: a texture's sides are powers of two).
GF.CARD_ART = "Interface\\AddOns\\Sylvanistas\\media\\groupfinder"
GF.ART_W, GF.ART_TOP, GF.ART_BOTTOM = 1024, 23, 233

-- The roles a class usually plays, ticked the first time (anyone may tick any: Forever reworked the specs).
local TANKS = { WARRIOR = true, PALADIN = true, DRUID = true }
local HEALERS = { PRIEST = true, PALADIN = true, DRUID = true, SHAMAN = true }

-- Used when the game's group finder gives no dungeons or no levels (Forever's new dungeons from Blizzard's
-- overview; the original ones at their Classic levels, unverified for Forever).
GF.DUNGEONS = {
	{ "Ragefire Chasm", 13, 18 }, { "Hall of Thanes", 13, 18 }, { "Wailing Caverns", 17, 24 }, { "The Deadmines", 17, 26 },
	{ "Ruins of Lordaeron", 15, 20 }, { "Shadowfang Keep", 22, 30 }, { "Blackfathom Deeps", 24, 32 },
	{ "The Stockade", 24, 32 }, { "Excavation Site", 24, 29 }, { "City of Dalaran", 28, 33 }, { "Gnomeregan", 29, 38 },
	{ "Razorfen Kraul", 29, 38 }, { "Scarlet Monastery", 34, 45 }, { "The Drowned City", 35, 40 },
	{ "Razorfen Downs", 37, 46 }, { "Krol'dok Stronghold", 40, 45 }, { "Uldaman", 41, 51 }, { "Zul'Farrak", 42, 46 },
	{ "Maraudon", 46, 55 }, { "Alcaz Prison", 48, 53 }, { "Sunken Temple", 50, 56 }, { "Blackrock Depths", 52, 60 },
	{ "Lower Blackrock Spire", 55, 60 }, { "Blackmaw Hold", 55, 60 }, { "Dire Maul", 55, 60 },
	{ "Shaper's Terrace", 58, 60 }, { "Upper Blackrock Spire", 58, 60 }, { "Scholomance", 58, 60 }, { "Stratholme", 58, 60 },
}

local search      -- ours: { id, key, name, min, max, at, answers = { [Name-Realm] = { roles, level, class, at } }, order }
local ask         -- the role check up now: { id, leader, name, min, max, at }
local lastSearch, leaderAsked, joined = -math.huge, {}, {}
local panes = {}  -- every pane showing the finder (the small window's, the LFG window's)
local selected    -- the dungeon picked (its key)

local function Clean(s, n) return ns.Cut(tostring(s or ""):gsub("[%c|~]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""), n or 48) end
local function MyLevel() return UnitLevel and UnitLevel("player") or 1 end
local function MyClass() return UnitClass and select(2, UnitClass("player")) or "" end
local function Grouped() return IsInGroup and IsInGroup() and true or false end
local function InInstance()
	if not IsInInstance then return false end
	local inside, kind = IsInInstance()
	return inside and kind ~= "none"
end
local function InCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local function Sound(kit)
	if type(SOUNDKIT) == "table" and type(PlaySound) == "function" and SOUNDKIT[kit] then pcall(PlaySound, SOUNDKIT[kit]) end
end
local function Who(name) return ns.DisplayName and ns.DisplayName(name) or ns.ShortName(name) end
local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local function NewId()
	local n = math.random(0, 36 * 36 - 1)
	return B36:sub(math.floor(n / 36) + 1, math.floor(n / 36) + 1) .. B36:sub(n % 36 + 1, n % 36 + 1)
end

---------------------------------------------------------------------------
-- Dungeons
---------------------------------------------------------------------------

local dungeons -- [i] = { key, name, min, max }, sorted by level; built once
local function Num(v) return type(v) == "number" and not ns.IsSecret(v) and v or nil end
local function FromGame()
	local list = {}
	if not (type(C_LFGList) == "table" and type(C_LFGList.GetActivityInfoTable) == "function" and type(C_LFGList.GetAvailableActivities) == "function") then return list end
	local ok, ids = pcall(C_LFGList.GetAvailableActivities, 2)
	if not ok or type(ids) ~= "table" or #ids == 0 then ok, ids = pcall(C_LFGList.GetAvailableActivities) end
	if not ok or type(ids) ~= "table" then return list end
	local seen = {}
	for _, id in ipairs(ids) do
		local ok2, info = pcall(C_LFGList.GetActivityInfoTable, id)
		if ok2 and type(info) == "table" and (info.categoryID == nil or info.categoryID == 2) then
			local name = type(info.fullName) == "string" and not ns.IsSecret(info.fullName) and info.fullName or nil
			local lo = Num(info.minLevelSuggestion) or 0
			local hi = Num(info.maxLevelSuggestion) or 0
			if lo <= 0 then lo = Num(info.minLevel) or 0 end
			if hi <= 0 then hi = Num(info.maxLevel) or 0 end
			if name and lo > 0 and not seen[name] then
				seen[name] = true
				list[#list + 1] = { key = "a" .. id, name = Clean(name), min = lo, max = hi > 0 and hi or 60 }
			end
		end
	end
	return list
end
function GF.Dungeons()
	if dungeons then return dungeons end
	local list = FromGame()
	GF.fromGame = #list >= 5
	if not GF.fromGame then
		list = {}
		for i, d in ipairs(GF.DUNGEONS) do list[#list + 1] = { key = "b" .. i, name = d[1], min = d[2], max = d[3] } end
	end
	table.sort(list, function(a, b) if a.min ~= b.min then return a.min < b.min end return a.name < b.name end)
	dungeons = list
	return list
end
function GF.Fits(level, min, max)
	return type(level) == "number" and level >= min - GF.BELOW and level <= max + GF.ABOVE
end
function GF.ForLevel(level)
	local out = {}
	for _, d in ipairs(GF.Dungeons()) do if GF.Fits(level, d.min, d.max) then out[#out + 1] = d end end
	return out
end
local function ByKey(key)
	for _, d in ipairs(GF.Dungeons()) do if d.key == key then return d end end
	return nil
end

---------------------------------------------------------------------------
-- Roles
---------------------------------------------------------------------------

function GF.MyRoles()
	local r = ns.db and ns.db.gfRoles
	if type(r) == "string" and r:find("^[THD]+$") then return r end
	local class = MyClass()
	return (TANKS[class] and "T" or "") .. (HEALERS[class] and "H" or "") .. "D"
end
function GF.ToggleRole(role)
	local r = GF.MyRoles()
	if r:find(role, 1, true) then r = r:gsub(role, "") else r = r .. role end
	local out = ""
	for _, x in ipairs(GF.ROLES) do if r:find(x, 1, true) then out = out .. x end end
	ns.db.gfRoles = out
	GF.Changed()
end
function GF.RoleName(role) return L["GF_ROLE_" .. tostring(role)] end

-- A role's icon, the game's own (its role art, cut by GetTexCoordsForRole where the client has it).
local GAME_ROLE = { T = "TANK", H = "HEALER", D = "DAMAGER" }
local ROLE_COORDS = { T = { 0, 19 / 64, 22 / 64, 41 / 64 }, H = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 }, D = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 } }
-- The game's round role art (the Looking For Group window's shield, cross and sword), by the first of these
-- atlas names this client has (2026-11-30: the old UI-LFG-ICON-ROLES file looked nothing like it). None:
-- the old file in the pop-up, and no icon in the lines.
GF.ROLE_ATLASES = {
	T = { "groupfinder-icon-role-large-tank", "UI-LFG-RoleIcon-Tank", "roleicon-tiny-tank" },
	H = { "groupfinder-icon-role-large-heal", "UI-LFG-RoleIcon-Healer", "roleicon-tiny-healer" },
	D = { "groupfinder-icon-role-large-dps", "UI-LFG-RoleIcon-DPS", "roleicon-tiny-dps" },
}
local roleAtlas = {}
function GF.RoleAtlas(role)
	if roleAtlas[role] ~= nil then return roleAtlas[role] or nil end
	roleAtlas[role] = false
	if type(C_Texture) == "table" and type(C_Texture.GetAtlasInfo) == "function" then
		for _, a in ipairs(GF.ROLE_ATLASES[role] or {}) do
			local ok, info = pcall(C_Texture.GetAtlasInfo, a)
			if ok and info then roleAtlas[role] = a break end
		end
	end
	return roleAtlas[role] or nil
end
-- The same icon inside a line of text ("" when the client has none of them).
function GF.RoleMark(role)
	local a = GF.RoleAtlas(role)
	return a and ("|A:" .. a .. ":16:16|a") or ""
end
function GF.RoleIcon(tex, role)
	local a = GF.RoleAtlas(role)
	if a and tex.SetAtlas then
		tex:SetTexCoord(0, 1, 0, 1)
		tex:SetAtlas(a)
		return
	end
	tex:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-ROLES")
	local c = ROLE_COORDS[role]
	if type(GetTexCoordsForRole) == "function" then
		local ok, l, r, t, b = pcall(GetTexCoordsForRole, GAME_ROLE[role])
		if ok and l then c = { l, r, t, b } end
	end
	tex:SetTexCoord(c[1], c[2], c[3], c[4])
end
local function RolesText(roles)
	local out = {}
	for _, x in ipairs(GF.ROLES) do if tostring(roles):find(x, 1, true) then out[#out + 1] = GF.RoleName(x) end end
	return table.concat(out, ", ")
end

-- The group from the answers: the leader takes one of their roles, then (a dungeon of SUMMON_LEVEL or more
-- and no warlock yet) a warlock that can summon as damage, then a tank, a healer, damage; the first to answer
-- first, and players with fewer roles before those who could fill another. { { name, role } ... }, and the
-- leader's role.
function GF.Pick(s, leaderRoles, leaderClass)
	if not s then return {}, nil end
	leaderRoles = leaderRoles or GF.MyRoles()
	leaderClass = leaderClass or MyClass()
	local best, bestRole
	for _, lr in ipairs(GF.ROLES) do
		if leaderRoles:find(lr, 1, true) then
			local open = { T = GF.SLOTS.T, H = GF.SLOTS.H, D = GF.SLOTS.D }
			open[lr] = open[lr] - 1
			local picks, used = {}, {}
			local function Take(name, role)
				picks[#picks + 1] = { name = name, role = role }
				used[name] = true
				open[role] = open[role] - 1
			end
			if s.min >= GF.SUMMON_LEVEL and leaderClass ~= "WARLOCK" and open.D > 0 then
				for _, name in ipairs(s.order) do
					local a = s.answers[name]
					if a.class == "WARLOCK" and a.level >= GF.SUMMON_LEVEL and a.roles:find("D", 1, true) then Take(name, "D") break end
				end
			end
			for _, role in ipairs(GF.ROLES) do
				local cands = {}
				for i, name in ipairs(s.order) do
					local a = s.answers[name]
					if not used[name] and a.roles:find(role, 1, true) then cands[#cands + 1] = { name = name, n = #a.roles, i = i } end
				end
				table.sort(cands, function(x, y) if x.n ~= y.n then return x.n < y.n end return x.i < y.i end)
				for _, c in ipairs(cands) do
					if open[role] <= 0 then break end
					Take(c.name, role)
				end
			end
			if not best or #picks > #best then best, bestRole = picks, lr end
		end
	end
	return best or {}, bestRole
end

---------------------------------------------------------------------------
-- The leader
---------------------------------------------------------------------------

function GF.Searching() return search ~= nil and ns.Now() - search.at < GF.SEARCH_FOR end
function GF.Search()
	if GF.Searching() then return end
	if not ns.IsMember() then return ns.Print(L.MEMBERS_ONLY) end
	if not ns.Comm.ChannelReady() then return ns.Print(L.CHAN_NOT_READY) end
	local d = selected and ByKey(selected)
	if not d then return ns.Print(L.GF_PICK_DUNGEON) end
	if GF.MyRoles() == "" then return ns.Print(L.GF_PICK_ROLE) end
	local now = ns.Now()
	if now - lastSearch < GF.SEARCH_GAP then return ns.Print(L.GF_WAIT:format(math.ceil(GF.SEARCH_GAP - (now - lastSearch)))) end
	lastSearch = now
	search = { id = NewId(), key = d.key, name = d.name, min = d.min, max = d.max, at = now, answers = {}, order = {} }
	ns.Comm.Send("CHANNEL", ("I1~%s~%s~%d~%d~%d~%s"):format(search.id, d.key, d.min, d.max, MyLevel(), Clean(d.name, 40)), "gf1")
	ns.Log("group finder: searching for %s (%d-%d)", d.name, d.min, d.max)
	ns.Print(L.GF_SEARCHING:format(d.name))
	GF.Changed()
end
function GF.Stop(quiet)
	if not search then return end
	ns.Comm.Send("CHANNEL", "I0~" .. search.id, "gf1")
	search = nil
	if not quiet then ns.Print(L.GF_STOPPED) end
	GF.Changed()
end

function GF.HandleAnswer(dist, sender, text)
	if dist ~= "WHISPER" or not GF.Searching() then return end
	local id, roles, level, class = tostring(text):match("^I2~(%w+)~([THD]+)~(%d+)~(%u+)$")
	if id ~= search.id or #roles > 3 or #class > 12 then return end
	sender = ns.FullName(sender)
	if not search.answers[sender] then
		if #search.order >= GF.MAX_ANSWERS then return end
		search.order[#search.order + 1] = sender
	end
	search.answers[sender] = { roles = roles, level = tonumber(level) or 0, class = class, at = ns.Now() }
	ns.Log("group finder: %s joins as %s", sender, roles)
	Sound("IG_PLAYER_INVITE")
	GF.Changed()
end

-- "Form group": the game's invites to the ones picked (one each INVITE_GAP), their role told; the rest told
-- the group is full; the search over.
function GF.Form()
	if not search then return end
	if InCombat() then return ns.Print(L.GF_IN_COMBAT) end
	local picks = GF.Pick(search)
	if #picks == 0 then return ns.Print(L.GF_NOBODY) end
	local s, chosen = search, {}
	for i, p in ipairs(picks) do
		chosen[p.name] = true
		ns.Comm.Whisper(p.name, ("I3~%s~%s"):format(s.id, p.role), "gf3" .. p.name)
		ns.After((i - 1) * GF.INVITE_GAP + 0.5, "group invite", function()
			local target = ns.TellName(p.name)
			if C_PartyInfo and C_PartyInfo.InviteUnit then C_PartyInfo.InviteUnit(target) elseif InviteUnit then InviteUnit(target) end
		end)
	end
	for _, name in ipairs(s.order) do
		if not chosen[name] then ns.Comm.Whisper(name, "I4~" .. s.id, "gf4" .. name) end
	end
	ns.Print(L.GF_FORMED:format(s.name, #picks))
	ns.Log("group finder: formed %s with %d", s.name, #picks)
	GF.Stop(true)
end

---------------------------------------------------------------------------
-- Everyone else: the role check
---------------------------------------------------------------------------

function GF.AskOn() return not (ns.db and ns.db.gfAsk == false) end
function GF.SetAskOn(on)
	ns.db.gfAsk = on and true or false
	ns.Print(on and L.GF_ASK_ON or L.GF_ASK_OFF)
	GF.Changed()
end

function GF.HandleSearch(dist, sender, text)
	if dist ~= "CHANNEL" or not ns.IsMember() or not GF.AskOn() then return end
	local id, key, min, max, level, name = tostring(text):match("^I1~(%w+)~([ab]%d+)~(%d+)~(%d+)~(%d+)~([^~]*)$")
	min, max = tonumber(min), tonumber(max)
	if not id or not min or not max or min > max or max > 99 then return end
	sender = ns.FullName(sender)
	if sender == ns.me or GF.Searching() then return end
	if Grouped() or InInstance() or InCombat() or not GF.Fits(MyLevel(), min, max) then return end
	local now = ns.Now()
	if now - (leaderAsked[sender] or -math.huge) < GF.LEADER_GAP then return end
	if ask and now - ask.at < GF.ASK_FOR then return end -- (one role check at a time)
	leaderAsked[sender] = now
	local d = ByKey(key) -- (the dungeon's name in our own language, when our game knows it by that id)
	ask = { id = id, leader = sender, name = d and d.name or Clean(name, 40), min = min, max = max, at = now, level = tonumber(level) }
	GF.ShowRoleCheck()
end

function GF.HandleEnd(dist, sender, text)
	local id = tostring(text):match("^I0~(%w+)$")
	if dist ~= "CHANNEL" or not id or not ask then return end
	if ask.id == id and ask.leader == ns.FullName(sender) then
		ask = nil
		GF.HideRoleCheck()
	end
end

function GF.Join(roles)
	if not ask or ns.Now() - ask.at >= GF.ASK_FOR then GF.HideRoleCheck() return end
	if type(roles) ~= "string" or roles == "" then return ns.Print(L.GF_PICK_ROLE) end
	ns.db.gfRoles = roles
	if ask.preview then
		ns.Print(L.GF_TEST_JOINED:format(RolesText(roles)))
		ask = nil
		GF.HideRoleCheck()
		GF.Changed()
		return
	end
	ns.Comm.Whisper(ask.leader, ("I2~%s~%s~%d~%s"):format(ask.id, roles, MyLevel(), MyClass()), "gf2")
	joined[ask.leader .. "#" .. ask.id] = ask.name
	ns.Print(L.GF_JOINED:format(Who(ask.leader), ask.name))
	ask = nil
	GF.HideRoleCheck()
end
function GF.Decline()
	ask = nil
	GF.HideRoleCheck()
end

function GF.HandlePicked(dist, sender, text)
	if dist ~= "WHISPER" then return end
	sender = ns.FullName(sender)
	local id, role = tostring(text):match("^I3~(%w+)~([THD])$")
	if id and joined[sender .. "#" .. id] then
		ns.Print(L.GF_PICKED:format(Who(sender), joined[sender .. "#" .. id], GF.RoleName(role)))
		Sound("READY_CHECK")
		joined[sender .. "#" .. id] = nil
		return
	end
	id = tostring(text):match("^I4~(%w+)$")
	if id and joined[sender .. "#" .. id] then
		ns.Print(L.GF_FULL:format(Who(sender), joined[sender .. "#" .. id]))
		joined[sender .. "#" .. id] = nil
	end
end

ns.Comm.Handle("I1", function(...) GF.HandleSearch(...) end)
ns.Comm.Handle("I0", function(...) GF.HandleEnd(...) end)
ns.Comm.Handle("I2", function(...) GF.HandleAnswer(...) end)
ns.Comm.Handle("I3", function(...) GF.HandlePicked(...) end)
ns.Comm.Handle("I4", function(...) GF.HandlePicked(...) end)

-- The role check: a small window of our own (the dungeon, the leader, three role boxes, Join / No thanks).
local check
local function BuildRoleCheck()
	if check then return check end
	local ok, f = pcall(CreateFrame, "Frame", "SylvanistasRoleCheck", UIParent, "BasicFrameTemplate")
	if not ok or not f then f = CreateFrame("Frame", "SylvanistasRoleCheck", UIParent, "BasicFrameTemplateWithInset") end
	f:SetSize(300, 210)
	f:SetPoint("TOP", UIParent, "TOP", 0, -160)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if f.SetTitle then f:SetTitle(L.GF_CHECK_TITLE) elseif f.TitleText then f.TitleText:SetText(L.GF_CHECK_TITLE) end
	local close = f.CloseButton or _G[f:GetName() .. "CloseButton"]
	if type(close) == "table" and close.SetScript then close:SetScript("OnClick", function() GF.Decline() end) end
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.text:SetPoint("TOPLEFT", 14, -32)
	f.text:SetPoint("TOPRIGHT", -14, -32)
	f.text:SetJustifyH("CENTER")
	-- The roles as the game's Looking For Group window shows them (the user, 2026-11-30): its role icons,
	-- each one a toggle with a tick box at its corner; a role off is greyed.
	f.boxes = {}
	for i, role in ipairs(GF.ROLES) do
		local icon = CreateFrame("Button", nil, f)
		icon:SetSize(46, 46)
		icon:SetPoint("TOP", f, "TOP", (i - 2) * 86, -84)
		icon.tex = icon:CreateTexture(nil, "ARTWORK")
		icon.tex:SetAllPoints()
		GF.RoleIcon(icon.tex, role)
		icon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		local b = CreateFrame("CheckButton", nil, icon, "UICheckButtonTemplate")
		b:SetSize(22, 22)
		b:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT", -8, -8)
		b.word = b.Text or b.text
		if b.word then b.word:SetText("") end
		b.label = icon:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		b.label:SetPoint("TOP", icon, "BOTTOM", 0, -8)
		b.label:SetText(GF.RoleName(role))
		b.role, b.icon = role, icon
		b.Paint = function(self)
			local on = self:GetChecked() and true or false
			self.icon.tex:SetDesaturated(not on)
			self.icon.tex:SetAlpha(on and 1 or 0.55)
			self.label:SetTextColor(on and 1 or 0.5, on and 0.82 or 0.5, on and 0 or 0.5)
		end
		b:SetScript("OnClick", function(self) self:Paint() end)
		icon:SetScript("OnClick", function() b:SetChecked(not b:GetChecked()) b:Paint() end)
		f.boxes[i] = b
	end
	local function Button(label, x, fn)
		local okB, b = pcall(CreateFrame, "Button", nil, f, "UIPanelButtonTemplate")
		if not okB or not b then b = CreateFrame("Button", nil, f) end
		b:SetSize(120, 22)
		b:SetPoint("BOTTOM", f, "BOTTOM", x, 12)
		b:SetText(label)
		b:SetScript("OnClick", fn)
		return b
	end
	f.join = Button(L.GF_CHECK_JOIN, -64, function()
		local roles = ""
		for _, b in ipairs(f.boxes) do if b:GetChecked() then roles = roles .. b.role end end
		ns.SafeCall("group join", GF.Join, roles)
	end)
	f.no = Button(L.GF_CHECK_NO, 64, function() GF.Decline() end)
	f:SetScript("OnUpdate", function(self, elapsed)
		self.since = (self.since or 0) + elapsed
		if self.since < 1 then return end
		self.since = 0
		if not ask or ns.Now() - ask.at >= GF.ASK_FOR or InCombat() or Grouped() then GF.Decline() end
	end)
	f:Hide()
	check = f
	return f
end
function GF.ShowRoleCheck()
	if not ask then return end
	local f = BuildRoleCheck()
	f.text:SetText(L.GF_CHECK_TEXT:format(Who(ask.leader), ask.name, ask.min, ask.max))
	local mine = GF.MyRoles()
	for _, b in ipairs(f.boxes) do b:SetChecked(mine:find(b.role, 1, true) ~= nil) b:Paint() end
	f:Show()
	Sound("READY_CHECK")
	ns.Log("group finder: %s asks for %s", ask.leader, ask.name)
end
function GF.HideRoleCheck() if check then check:Hide() end end

---------------------------------------------------------------------------
-- The finder's page (the small window's and the LFG window's): lines for Views.Render, two buttons
---------------------------------------------------------------------------

local function Gold(s) return "|cffffd100" .. s .. "|r" end
local function Grey(s) return "|cff9d9d9d" .. s .. "|r" end
local function Green(s) return "|cff40ff40" .. s .. "|r" end
local function Colored(name, class)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	return c and c.colorStr and ("|c" .. c.colorStr .. name .. "|r") or name
end

function GF.Lines()
	local lines = {}
	local level = MyLevel()
	local mine = GF.MyRoles()
	if GF.Searching() then
		local s = search
		local picks, myRole = GF.Pick(s)
		local role = {}
		for _, p in ipairs(picks) do role[p.name] = p.role end
		lines[#lines + 1] = { header = true, text = L.GF_SEARCHING_HEAD:format(s.name, s.min, s.max) }
		lines[#lines + 1] = { indent = 1, text = Grey(L.GF_YOU_AS:format(myRole and GF.RoleName(myRole) or "?")),
			right = Grey(L.GF_LEFT:format(math.max(1, math.ceil((s.at + GF.SEARCH_FOR - ns.Now()) / 60)))) }
		if #s.order == 0 then lines[#lines + 1] = { indent = 1, text = Grey(L.GF_WAITING) } end
		for _, name in ipairs(s.order) do
			local a = s.answers[name]
			local pick = role[name]
			lines[#lines + 1] = { indent = 1,
				text = (pick and Green("+ ") or "  ") .. Colored(Who(name), a.class) .. Grey(("  %d  %s"):format(a.level, RolesText(a.roles))),
				right = pick and Green(GF.RoleName(pick)) or Grey(L.GF_SPARE),
				tooltip = function(tt)
					tt:AddLine(Who(name), 1, 0.82, 0)
					tt:AddLine(L.GF_ANSWER_TIP:format(a.level, RolesText(a.roles)), 1, 1, 1, true)
				end }
		end
		return lines
	end
	lines[#lines + 1] = { header = true, text = L.GF_ROLES_HEAD }
	for _, r in ipairs(GF.ROLES) do
		local on = mine:find(r, 1, true) ~= nil
		lines[#lines + 1] = { indent = 1, text = (on and Green("[x] ") or Grey("[  ] ")) .. GF.RoleMark(r) .. " " .. GF.RoleName(r),
			onClick = function() GF.ToggleRole(r) end }
	end
	local list = GF.ForLevel(level)
	lines[#lines + 1] = { header = true, text = L.GF_DUNGEONS_HEAD:format(level) }
	if #list == 0 then lines[#lines + 1] = { indent = 1, text = Grey(L.GF_NO_DUNGEONS) } end
	for _, d in ipairs(list) do
		local on = d.key == selected
		lines[#lines + 1] = { indent = 1, text = on and Gold("> " .. d.name) or ("  " .. d.name), right = Grey(("%d-%d"):format(d.min, d.max)),
			onClick = function() selected = d.key GF.Changed() end,
			tooltip = function(tt)
				tt:AddLine(d.name, 1, 0.82, 0)
				tt:AddLine(L.GF_DUNGEON_TIP:format(d.min, d.max), 1, 1, 1, true)
				if d.min >= GF.SUMMON_LEVEL then tt:AddLine(L.GF_WARLOCK_TIP, 0.6, 1, 0.6, true) end
			end }
	end
	-- (A tick box like the roles', the user, 2026-11-30.)
	lines[#lines + 1] = { header = true, text = L.GF_ASK_HEAD }
	lines[#lines + 1] = { indent = 1, text = (GF.AskOn() and Green("[x] ") or Grey("[  ] ")) .. L.GF_ASK_LINE,
		onClick = function() GF.SetAskOn(not GF.AskOn()) end,
		tooltip = function(tt)
			tt:AddLine(L.GF_ASK_HEAD, 1, 0.82, 0)
			tt:AddLine(L.GF_ASK_TIP, 1, 1, 1, true)
		end }
	return lines
end

local function PaneButton(f, label, fn)
	local ok, b = pcall(CreateFrame, "Button", nil, f, "UIPanelButtonTemplate")
	if not ok or not b then b = CreateFrame("Button", nil, f) b:SetNormalFontObject("GameFontNormalSmall") end
	b:SetHeight(22)
	b:SetText(label)
	b:SetScript("OnClick", fn)
	return b
end

-- A finder page in `parent`: a scrolled list and, under it, Search (Stop while searching) and Form group.
-- `bottom`: room left under the buttons; `top`: where the list starts (from the top).
function GF.NewPane(parent, name, bottom, top)
	local pane = CreateFrame("Frame", nil, parent)
	pane:SetAllPoints()
	local okScroll, scroll = pcall(CreateFrame, "ScrollFrame", name .. "Scroll", pane, "UIPanelScrollFrameTemplate")
	if not okScroll or not scroll then scroll = CreateFrame("ScrollFrame", name .. "Scroll", pane) end
	scroll:SetPoint("TOPLEFT", pane, "TOPLEFT", 8, -(top or 28))
	scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -28, (bottom or 20) + 26)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(260, 10)
	scroll:SetScrollChild(content)
	pane.scroll, pane.content = scroll, content
	pane.search = PaneButton(pane, L.GF_SEARCH, function()
		if GF.Searching() then GF.Stop() else ns.SafeCall("group search", GF.Search) end
	end)
	pane.form = PaneButton(pane, L.GF_FORM, function() ns.SafeCall("group form", GF.Form) end)
	pane.Layout = function(self)
		local w = math.floor(((self:GetWidth() or 300) - 20) / 2)
		self.search:ClearAllPoints()
		self.search:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 8, bottom or 20)
		self.search:SetWidth(w)
		self.form:ClearAllPoints()
		self.form:SetPoint("LEFT", self.search, "RIGHT", 4, 0)
		self.form:SetWidth(w)
	end
	pane:SetScript("OnSizeChanged", function(self) self:Layout() GF.Redraw(self) end)
	pane:HookScript("OnShow", function(self) self:Layout() GF.Redraw(self) end)
	panes[#panes + 1] = pane
	return pane
end

function GF.Redraw(pane)
	if not (pane and pane:IsVisible()) then return end
	local searching = GF.Searching()
	pane.search:SetText(searching and L.GF_STOP or L.GF_SEARCH)
	pane.search:SetEnabled(searching or selected ~= nil)
	pane.form:SetEnabled(searching and #GF.Pick(search) > 0)
	pane.content:SetWidth(math.max(100, pane.scroll:GetWidth() or 260))
	ns.Views.Render(pane.content, GF.Lines())
end

local changing = false
function GF.Changed()
	if changing then return end
	changing = true
	ns.After(0.1, "group finder", function()
		changing = false
		if search and not GF.Searching() then GF.Stop(true) ns.Print(L.GF_TIMED_OUT) end
		for _, pane in ipairs(panes) do ns.SafeCall("group finder page", GF.Redraw, pane) end
		if ns.ChatDock and ns.ChatDock.Paint then ns.ChatDock.Paint() end
	end)
end

---------------------------------------------------------------------------
-- The game's Looking For Group window: our banner under Custom (or under Mastercraft's), our page over it.
-- Our own frames only (no taint): nothing of the game's is moved, shown or hidden; hooks after it ran.
---------------------------------------------------------------------------

local banner, panel
local function Fight() return InCombat() end
local function UnderWhich(view)
	local mc = _G.MastercraftLFGBanner
	if type(mc) == "table" and mc.IsShown and mc:IsShown() then return mc end
	local last
	for _, b in ipairs(view and view.CategoryButtons or {}) do
		if b:IsShown() then
			if b.categoryID == 120 then last = b break end
			last = b
		end
	end
	return last
end
-- The picture cut to a frame's shape (never stretched): the whole width when the frame is wider than the
-- picture, its middle rows; else its whole height, cut at the sides around `midX` (0-1).
function GF.ArtCoords(w, h, midX)
	local rows = GF.ART_BOTTOM - GF.ART_TOP
	local top, bottom = GF.ART_TOP / 256, GF.ART_BOTTOM / 256
	if not (w and h and w > 0 and h > 0) then return 0, 1, top, bottom end
	local want, have = w / h, GF.ART_W / rows
	if want >= have then
		local keep = rows * have / want
		local t = GF.ART_TOP + (rows - keep) / 2
		return 0, 1, t / 256, (t + keep) / 256
	end
	local keep = want / have
	local l = math.max(0, math.min(1 - keep, (midX or 0.5) - keep / 2))
	return l, l + keep, top, bottom
end
function GF.PaintBanner()
	if not banner then return end
	local tex = banner.Icon
	if not tex then return end
	tex:SetTexture(GF.CARD_ART)
	tex:SetTexCoord(GF.ArtCoords(tex:GetWidth(), tex:GetHeight(), 0.4))
	tex:SetVertexColor(1, 1, 1, 1)
end
-- What the game's own side tab is made of, noted once for /syl bug (the user, 2026-11-30: "the tab doesn't
-- match the others"; copying its textures drew nothing visible, so ours has its own bronze frame).
function GF.CopyTabLook(t, ref)
	if t.looked or not ref then return end
	t.looked = true
	-- (/syl bug: what the game's tab is made of, to match it exactly later.)
	local parts = {}
	for _, r in ipairs({ ref:GetRegions() }) do
		if r.GetObjectType and r:GetObjectType() == "Texture" then
			local w, h = r:GetSize()
			parts[#parts + 1] = ("%s:%s%s %dx%d"):format(tostring(r:GetDrawLayer()), tostring(r.GetAtlas and r:GetAtlas() or r:GetTexture()),
				r:IsShown() and "" or "(hidden)", math.floor(w or 0), math.floor(h or 0))
		end
	end
	for _, c in ipairs({ ref:GetChildren() }) do parts[#parts + 1] = "child:" .. tostring(c.GetObjectType and c:GetObjectType()) end
	GF.tabLook = ("%s %dx%d: %s"):format(tostring(ref.GetName and ref:GetName() or "?"), math.floor(ref:GetWidth() or 0), math.floor(ref:GetHeight() or 0), table.concat(parts, ", "))
	ns.Log("group finder tab: %s", GF.tabLook)
	-- (The game's tabs' size and where its frame, icon and highlight sit, the user, 2026-11-30.)
	local w, h = ref:GetSize()
	if w and h and w > 16 and h > 16 then t:SetSize(w, h) end
	-- Ours for each of theirs: the frame, the icon, the highlight, and (2026-11-30, the user: the corner
	-- showed and the thin dark edge was missing) the OVERLAY art over the icon, copied with its colour and
	-- shown or hidden as theirs (the edge shows; the selected glow is hidden).
	local map, overlays = { [ref] = t }, {}
	for _, r in ipairs({ ref:GetRegions() }) do
		if r.GetObjectType and r:GetObjectType() == "Texture" then
			local atlas = r.GetAtlas and r:GetAtlas()
			local layer, sub = r:GetDrawLayer()
			if atlas == "common-sidetab" then map[r] = t.bg
			elseif layer == "ARTWORK" and not atlas then map[r] = t.icon
			elseif layer == "HIGHLIGHT" then map[r] = t:GetHighlightTexture()
			elseif layer == "OVERLAY" and atlas then
				local mine = t:CreateTexture(nil, "OVERLAY", nil, sub)
				mine:SetAtlas(atlas)
				mine:SetVertexColor(r:GetVertexColor())
				mine:SetAlpha(r:GetAlpha())
				if r.GetBlendMode and mine.SetBlendMode then mine:SetBlendMode(r:GetBlendMode()) end
				mine:SetShown(r:IsShown())
				map[r] = mine
				overlays[#overlays + 1] = mine
			end
		end
	end
	for from, to in pairs(map) do
		if from ~= ref and to then
			to:ClearAllPoints()
			to:SetSize(from:GetSize())
			for i = 1, from:GetNumPoints() do
				local point, rel, relPoint, x, y = from:GetPoint(i)
				to:SetPoint(point, map[rel] or t, relPoint, x, y)
			end
		end
	end
	t.overlays = overlays
	-- (The game's icons have their corners cut for the frame's bevel; ours has its right corners cut too,
	-- 2026-11-30: TAB_INSET 4 left too much black. 0 keeps it where theirs is.)
	local iw, ih = t.icon:GetSize()
	if iw and ih and iw > 20 then
		local cx, cy = 0, 0
		for from, to in pairs(map) do
			if to == t.icon and from.GetCenter and ref.GetCenter then
				local fx, fy = from:GetCenter()
				local rx, ry = ref:GetCenter()
				if fx and rx then cx, cy = fx - rx, fy - ry end
			end
		end
		t.icon:ClearAllPoints()
		t.icon:SetSize(iw - GF.TAB_INSET * 2, ih - GF.TAB_INSET * 2)
		t.icon:SetPoint("CENTER", t, "CENTER", cx, cy)
	end
end

-- Where the side tab goes: under the lowest of the window's other side tabs (small buttons on its right
-- edge), else near its top.
local function PlaceTab(t)
	local host = t.host
	local right = host and host.GetRight and host:GetRight()
	local lowest, above
	if right then
		for _, c in ipairs({ host:GetChildren() }) do
			if c ~= t and c.IsShown and c:IsShown() and c.GetLeft and c:GetLeft() and c:GetBottom()
				and math.abs(c:GetLeft() - right) < 12 and (c:GetWidth() or 99) < 70 and (c:GetHeight() or 99) < 70 then
				if not lowest or c:GetBottom() < lowest:GetBottom() then lowest, above = c, lowest
				elseif not above or c:GetBottom() < above:GetBottom() then above = c end
			end
		end
	end
	-- (The game's own gap between its tabs.)
	local gap = above and lowest and above:GetBottom() and lowest:GetTop() and (above:GetBottom() - lowest:GetTop()) or 14
	if gap < 0 or gap > 40 then gap = 14 end
	-- (The look: an unselected game tab's, else the lowest one's.)
	local ref = LFGParentFrame and LFGParentFrame.BrowsingTab
	if not (ref and ref.GetRegions) or (ref.GetChecked and ref:GetChecked()) then ref = lowest end
	ns.SafeCall("group finder tab look", GF.CopyTabLook, t, ref)
	t:ClearAllPoints()
	if lowest then t:SetPoint("TOPLEFT", lowest, "BOTTOMLEFT", 0, -gap)
	else t:SetPoint("TOPLEFT", host, "TOPRIGHT", -2, -60) end
end

function GF.PlaceBanner()
	if not banner then return end
	local view = LFGListingFrame and LFGListingFrame.CategoryView
	local under = UnderWhich(view)
	local tab = GF.tab
	banner:ClearAllPoints()
	if tab then tab:Hide() end
	if not under or not ns.IsMember() then banner:Hide() return end
	local w, h = under:GetWidth(), under:GetHeight()
	if w and w > 0 and h and h > 0 then banner:SetSize(w, h) end
	-- Room for one more row above the window's Back button? (Not with Mastercraft's banner there: 2026-11-30.)
	local back = LFGListingFrame.BackButton
	local limit = back and back.GetTop and back:GetTop() or (view.GetBottom and view:GetBottom())
	local bottom = under:GetBottom()
	local fits = bottom ~= nil and limit ~= nil and h ~= nil and bottom - 4 - h >= limit + 2
	GF.bannerFits = fits
	if not fits then
		banner:Hide()
		if tab and not (panel and panel:IsShown()) then PlaceTab(tab) tab:Show() end
		return
	end
	banner:SetPoint("TOP", under, "BOTTOM", 0, -4)
	if panel and panel:IsShown() then banner:Hide() else banner:Show() end
	GF.PaintBanner()
end
function GF.OpenPanel()
	if Fight() or not panel then return end
	panel:Show()
	if banner then banner:Hide() end
end
function GF.PanelShown() return panel ~= nil and panel:IsShown() end
function GF.ClosePanel()
	if panel then panel:Hide() end
	GF.PlaceBanner()
end
function GF.SetupLFG()
	if banner or not (LFGListingFrame and LFGListingFrame.CategoryView) then return end
	if Fight() then GF.lfgLater = true return end
	local view = LFGListingFrame.CategoryView
	local ok, b = pcall(CreateFrame, "Button", "SylvanistasLFGBanner", view, "LFGListingCategoryTemplate")
	if not ok or not b then return end
	b:SetScript("OnClick", function() GF.OpenPanel() end)
	if type(b.Icon) ~= "table" then
		b.Icon = b:CreateTexture(nil, "BACKGROUND")
		b.Icon:SetPoint("TOPLEFT", 5, -8)
		b.Icon:SetPoint("BOTTOMRIGHT", -5, 5)
	end
	if type(b.Label) ~= "table" then
		b.Label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		b.Label:SetJustifyH("LEFT")
	end
	b.Label:ClearAllPoints()
	b.Label:SetPoint("LEFT", b, "LEFT", 20, 6)
	b.Label:SetText(L.GF_BANNER)
	b.by = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.by:SetPoint("TOPLEFT", b.Label, "BOTTOMLEFT", 0, -2)
	b.by:SetText(L.GF_BANNER_BY)
	b.by:SetTextColor(0.78, 0.66, 0.42)
	b:Hide()
	banner = b
	-- The side tab (the user's option A, 2026-11-30): when the banner has no room (Mastercraft's took the
	-- last row), the candle on the window's right edge, under its other side tabs, opens the same page.
	local host = LFGListingFrame:GetParent() or LFGListingFrame
	local t = CreateFrame("Button", "SylvanistasLFGTab", LFGListingFrame)
	t:SetSize(32, 32)
	t:SetFrameLevel((host:GetFrameLevel() or 1) + 5)
	-- Drawn as the game's own side tabs are (its /syl bug, 2026-11-30: 54 x 55, the "common-sidetab" frame
	-- 54 x 60 behind, a 49 x 49 icon, "common-sidetab-hover" lit): their anchors are copied from the
	-- game's tab the first time ours shows (GF.CopyTabLook).
	t:SetSize(54, 55)
	t.bg = t:CreateTexture(nil, "BACKGROUND")
	t.bg:SetSize(54, 60)
	t.bg:SetPoint("CENTER")
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetSize(49, 49)
	t.icon:SetPoint("CENTER")
	t.icon:SetTexture(GF.TAB_ICON)
	if t.bg.SetAtlas and pcall(t.bg.SetAtlas, t.bg, "common-sidetab") and t.SetHighlightAtlas then
		pcall(t.SetHighlightAtlas, t, "common-sidetab-hover")
	else
		t.bg:SetColorTexture(0.35, 0.24, 0.1, 1) -- (a client without that art: a bronze square)
		t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	end
	-- (Its frame, border and highlight are copied from the game's own side tab the first time it shows:
	-- GF.CopyTabLook. Until then, and when there is none, a plain highlight.)
	t:SetScript("OnClick", function() GF.OpenPanel() end)
	t:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(L.GF_BANNER, 1, 0.82, 0)
		GameTooltip:AddLine(L.GF_BUTTON_TIP, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	t:SetScript("OnLeave", function() GameTooltip:Hide() end)
	t:Hide()
	t.host = host
	GF.tab = t
	-- The page: over the window's content area, as the game's own category pages.
	local p = CreateFrame("Frame", "SylvanistasLFGPanel", LFGListingFrame)
	local inset = LFGListingFrame.Inset
	if type(inset) == "table" and inset.GetWidth then
		p:SetPoint("TOPLEFT", inset, "TOPLEFT", 2, -6)
		p:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -1, 3)
	else
		p:SetPoint("TOPLEFT", view, "TOPLEFT", -2, 0)
		p:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 3, -34)
	end
	p:SetFrameLevel((view:GetFrameLevel() or 1) + 40)
	p:EnableMouse(true)
	p.solid = p:CreateTexture(nil, "BACKGROUND", nil, -1)
	p.solid:SetAllPoints()
	p.solid:SetColorTexture(0.04, 0.02, 0.05, 1) -- (solid: the game's banners never show through, 2026-11-30)
	-- The banner's picture as a strip across the page's top, under the title, fading into the dark.
	p.art = p:CreateTexture(nil, "BACKGROUND", nil, 0)
	p.art:SetPoint("TOPLEFT")
	p.art:SetPoint("TOPRIGHT")
	p.art:SetHeight(70)
	p.art:SetTexture(GF.CARD_ART)
	p.art:SetVertexColor(0.75, 0.75, 0.75, 1)
	p:SetScript("OnSizeChanged", function(self, w)
		if w and w > 0 then
			self.art:SetHeight(math.floor(w * (GF.ART_BOTTOM - GF.ART_TOP) / GF.ART_W))
			self.art:SetTexCoord(GF.ArtCoords(self.art:GetWidth(), self.art:GetHeight(), 0.5))
		end
	end)
	p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	p.title:SetPoint("TOPLEFT", 12, -8)
	p.title:SetText(L.GF_TITLE)
	p.back = PaneButton(p, BACK or "Back", function() GF.ClosePanel() end)
	p.back:SetSize(80, 22)
	p.back:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -6)
	p.pane = GF.NewPane(p, "SylvanistasLFGPane", 8, 76) -- (the list under the picture's strip)
	p:Hide()
	panel = p
	if hooksecurefunc and _G.LFGListingCategorySelection_UpdateCategoryButtons then
		hooksecurefunc("LFGListingCategorySelection_UpdateCategoryButtons", function() ns.SafeCall("group finder banner", GF.PlaceBanner) end)
	end
	view:HookScript("OnShow", function() ns.SafeCall("group finder banner", GF.PlaceBanner) end)
	view:HookScript("OnHide", function() if panel then panel:Hide() end end)
	LFGListingFrame:HookScript("OnHide", function() if panel then panel:Hide() end end)
	if LFGListingFrame.BackButton then LFGListingFrame.BackButton:HookScript("OnClick", function() if panel then panel:Hide() end end) end
	local mc = _G.MastercraftLFGBanner
	if type(mc) == "table" and mc.HookScript then
		mc:HookScript("OnShow", function() ns.SafeCall("group finder banner", GF.PlaceBanner) end)
		mc:HookScript("OnHide", function() ns.SafeCall("group finder banner", GF.PlaceBanner) end)
	end
	if view:IsShown() then GF.PlaceBanner() end
end

ns.RegisterEvent("ADDON_LOADED", function(name)
	if name == "Blizzard_GroupFinder_VanillaStyle" then ns.SafeCall("group finder lfg", GF.SetupLFG) end
end)
ns.On("LOGIN", function()
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_GroupFinder_VanillaStyle"))
		or (IsAddOnLoaded and IsAddOnLoaded("Blizzard_GroupFinder_VanillaStyle"))
	if loaded then ns.SafeCall("group finder lfg", GF.SetupLFG) end
	ns.Every(15, "group finder", function() if search and not GF.Searching() then GF.Changed() end end)
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if GF.lfgLater then GF.lfgLater = false ns.SafeCall("group finder lfg", GF.SetupLFG) end
end)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", function() if panel and panel:IsShown() then panel:Hide() end end)

-- /syl dungeon: the small window; /syl dungeon ask on|off: the role checks others send.
function GF.Slash(rest)
	local word, arg = tostring(rest or ""):lower():match("^(%S*)%s*(%S*)")
	if word == "test" then
		-- (A preview of the role check others get: nothing is sent, Join sends nothing either.)
		local d = GF.ForLevel(MyLevel())[1] or GF.Dungeons()[1]
		ask = { id = "test", leader = ns.me, name = d and d.name or "?", min = d and d.min or 1, max = d and d.max or 60, at = ns.Now(), preview = true }
		return GF.ShowRoleCheck()
	end
	if word == "ask" then
		if arg == "on" or arg == "off" then return GF.SetAskOn(arg == "on") end
		return ns.Print(GF.AskOn() and L.GF_ASK_ON or L.GF_ASK_OFF)
	end
	if ns.ChatDock and ns.ChatDock.OpenGroup then ns.ChatDock.OpenGroup() end
end

function GF.StatusLine()
	return ("dungeons %d (%s)  |  searching: %s  |  role check up: %s  |  asks %s  |  lfg banner %s"):format(
		#GF.Dungeons(), GF.fromGame and "game" or "built-in", search and (search.name .. ", " .. #search.order .. " answers") or "no",
		ask and ask.name or "no", GF.AskOn() and "on" or "off", banner and (GF.bannerFits and "a banner" or "a side tab") or "not yet")
		.. "  |  role art: " .. tostring(GF.RoleAtlas("T") or "old file")
		.. "  |  game tab: " .. tostring(GF.tabLook or "not seen")
end

-- Tests start from a clean state.
function GF.Reset()
	search, ask, selected, lastSearch = nil, nil, nil, -math.huge
	wipe(leaderAsked)
	wipe(joined)
	dungeons = nil
end
function GF.Select(key) selected = key end
function GF.State() return search, ask end

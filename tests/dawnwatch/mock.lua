-- A stand-in for the client, as far as Dawnwatch touches it, and for several clients at once : every
-- simulated guildmate runs the addon in a world of its own (its own globals, saved data, frames, chat), and
-- the guild channel between them is a list that can be delayed, dropped, repeated or forged. Lua 5.1.
-- It shows what the addon does with these answers, not what the game answers.
--
-- Strict where it is cheap to be : a widget method the client's API documentation does not list for that
-- kind of widget raises, an event it does not list cannot be registered (run.py reads both from
-- refs\wow-ui-source), frames take no templates, and a secret value cannot be compared, joined or indexed.
local known, knownEvents = ...

local sim = { uptime = 1000, server = 1800000000, timers = {}, clients = {}, bus = {}, log = {}, errors = {},
	items = {}, spells = {}, harmful = {}, maps = {}, extras = {}, extenders = {} }

-- A file tests\dawnwatch\mock_<feature>.lua adds what its feature needs of the client :
--   local sim = ...
--   sim.extend(function(client, env) env.SomeGameFunction = function() ... end end)
-- It runs for every client, each time that client's world is built (login, reload), after everything here.
-- Frame templates : name -> function(widget, client, env), which gives the widget the parts the game's template
-- would (mock_art.lua fills this). A template nobody registered raises, as it does in the game.
sim.templates = {}

function sim.extend(fn)
	sim.extenders[#sim.extenders + 1] = fn
end

local rawtype = type

------------------------------------------------------------------------------------------------------------
-- Secret values

local SECRET, kinds = {}, setmetatable({}, { __mode = "k" })
local function Refuse(what) return function() error("attempt to " .. what .. " a secret value", 2) end end
SECRET.__index, SECRET.__concat, SECRET.__add, SECRET.__lt, SECRET.__le, SECRET.__len = Refuse("index"), Refuse("concatenate"),
	Refuse("do arithmetic on"), Refuse("compare"), Refuse("compare"), Refuse("measure")
function sim.secret(kind)
	local value = setmetatable({}, SECRET)
	kinds[value] = kind or "string"
	return value
end
local function IsSecret(value) return kinds[value] ~= nil end
local function Type(value) return kinds[value] or rawtype(value) end

------------------------------------------------------------------------------------------------------------
-- Time

function sim.after(seconds, fn, every)
	local timer = { at = sim.uptime + seconds, fn = fn, every = every }
	sim.timers[#sim.timers + 1] = timer
	return timer
end

local function Flush()
	local guard = 0
	while #sim.bus > 0 do
		guard = guard + 1
		if guard > 20000 then error("the guild channel never went quiet") end
		local message = table.remove(sim.bus, 1)
		for _, client in ipairs(sim.clients) do
			if client.online and client.guild == message.guild and client.prefixes[message.prefix] then
				local verdict = sim.onDeliver and sim.onDeliver(message.from, client, message.text)
				if verdict ~= false then
					for _ = 1, (verdict == "twice" and 2 or 1) do
						client:fire("CHAT_MSG_ADDON", message.prefix, message.text, "GUILD", message.sender, "", 0, 0, "", 0)
					end
				end
			end
		end
	end
	for _, client in ipairs(sim.clients) do
		if client._dirty and sim.layout then sim.layout(client) end
	end
end
sim.flush = Flush

function sim.advance(seconds)
	local target = sim.uptime + seconds
	local guard = 0
	while true do
		Flush()
		local best
		for _, timer in ipairs(sim.timers) do
			if not timer.cancelled and timer.at <= target and (not best or timer.at < best.at) then best = timer end
		end
		if not best then break end
		guard = guard + 1
		-- every client's tickers count (since 0.38.0 patrols tick every 2 seconds too), so hours of time take many steps
		if guard > 2000000 then error("timers never ran out") end
		local step = best.at - sim.uptime
		if step > 0 then
			sim.uptime, sim.server = best.at, sim.server + step
		end
		if best.every then best.at = best.at + best.every else best.cancelled = true end
		best.fn()
	end
	sim.server, sim.uptime = sim.server + (target - sim.uptime), target
	Flush()
	local kept = {}
	for _, timer in ipairs(sim.timers) do
		if not timer.cancelled then kept[#kept + 1] = timer end
	end
	sim.timers = kept
end

-- Let a long time pass at once : every clock moves on, and every timer waits as long as it had left.
-- (A week of one-second tickers is not worth running ; what matters is what the addon makes of the new time.)
function sim.jump(seconds)
	sim.uptime, sim.server = sim.uptime + seconds, sim.server + seconds
	for _, timer in ipairs(sim.timers) do timer.at = timer.at + seconds end
end

------------------------------------------------------------------------------------------------------------
-- Widgets

local POINTS = { TOPLEFT = 1, TOP = 1, TOPRIGHT = 1, LEFT = 1, CENTER = 1, RIGHT = 1, BOTTOMLEFT = 1, BOTTOM = 1, BOTTOMRIGHT = 1 }
local LAYERS = { BACKGROUND = 1, BORDER = 1, ARTWORK = 1, OVERLAY = 1, HIGHLIGHT = 1 }
local STRATA = { BACKGROUND = 1, LOW = 1, MEDIUM = 1, HIGH = 1, DIALOG = 1, FULLSCREEN = 1, FULLSCREEN_DIALOG = 1, TOOLTIP = 1 }
local SCRIPTS = { OnEvent = 1, OnUpdate = 1, OnShow = 1, OnHide = 1, OnEnter = 1, OnLeave = 1, OnMouseDown = 1, OnMouseUp = 1, OnMouseWheel = 1,
	OnDragStart = 1, OnDragStop = 1, OnSizeChanged = 1, OnHyperlinkEnter = 1, OnHyperlinkLeave = 1, OnHyperlinkClick = 1 }
local SCRIPTS_BY_KIND = {
	Button = { OnClick = 1, PreClick = 1, PostClick = 1 },
	EditBox = { OnEnterPressed = 1, OnEscapePressed = 1, OnTextChanged = 1, OnEditFocusGained = 1, OnEditFocusLost = 1, OnTabPressed = 1, OnArrowPressed = 1 },
	AnimationGroup = { OnLoop = 1, OnPlay = 1, OnFinished = 1, OnStop = 1, OnPause = 1 },
	Alpha = { OnPlay = 1, OnFinished = 1, OnStop = 1, OnPause = 1 },
	Translation = { OnPlay = 1, OnFinished = 1, OnStop = 1, OnPause = 1 },
	Rotation = { OnPlay = 1, OnFinished = 1, OnStop = 1, OnPause = 1 },
	Scale = { OnPlay = 1, OnFinished = 1, OnStop = 1, OnPause = 1 },
}
local CREATABLE = { Frame = 1, ScrollFrame = 1, Button = 1, EditBox = 1, ModelScene = 1, DressUpModel = 1 }

local Methods = {}
local function Nothing() end
local function Need(condition, text)
	if not condition then error(text, 3) end
end
local function IsNumber(value) return rawtype(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge end
local function IsWidget(value) return rawtype(value) == "table" and rawget(value, "_kind") ~= nil end

local Widget = {}
Widget.__index = function(self, key)
	if rawtype(key) ~= "string" or not key:match("^%u") then return nil end
	local kind = rawget(self, "_kind")
	local listed = known and known[kind]
	if listed and not listed[key] then
		local problem = kind .. ":" .. key .. " is not in this client's API documentation"
		sim.errors[#sim.errors + 1] = problem
		error(problem, 2)
	end
	return Methods[key] or Nothing
end

-- A frame takes the mouse (Client:at) when EnableMouse(true) is called, when it is a button or a box (they are made
-- taking it), or when one of these scripts is set on it : this client turns the mouse on for a frame given one, as
-- the user saw in 0.20.0 (the bank's slots showed their tooltip only at their rims : an icon frame with OnEnter,
-- OnLeave and OnMouseUp set, never told EnableMouse, lay over the rest of each slot). EnableMouse(false) afterwards
-- turns it off again.
local MOUSE_SCRIPTS = { OnEnter = 1, OnLeave = 1, OnMouseDown = 1, OnMouseUp = 1 }

local function New(client, kind, name, parent)
	local widget = setmetatable({ _kind = kind, _name = name, _parent = parent, _shown = true, _scripts = {}, _events = {}, _unitEvents = {},
		_points = {}, _enabled = true, _client = client, _scale = 1, _alpha = 1,
		_mouse = (kind == "Button" or kind == "EditBox") or nil }, Widget)
	client.widgets[#client.widgets + 1] = widget
	if name then client.env[name] = widget end
	return widget
end

local function Fire(widget, script, ...)
	local handler = widget._scripts[script]
	if handler then
		handler(widget, ...)
		return true
	end
	return false
end

local function Visible(widget)
	while widget do
		if not widget._shown then return false end
		widget = widget._parent
	end
	return true
end
sim.visible = Visible

function Methods:Show()
	if not self._shown then
		self._shown = true
		Fire(self, "OnShow")
	end
end
function Methods:Hide()
	if self._shown then
		self._shown = false
		if self._client.focus == self then self._client.focus = nil end
		Fire(self, "OnHide")
	end
end
function Methods:SetShown(shown)
	Need(rawtype(shown) == "boolean", "SetShown: true or false expected, got " .. Type(shown))
	if shown then Methods.Show(self) else Methods.Hide(self) end
end
function Methods:IsShown() return self._shown end
function Methods:IsVisible() return Visible(self) end
function Methods:GetParent() return self._parent end
function Methods:SetParent(parent) Need(parent == nil or IsWidget(parent), "SetParent: not a widget") self._parent = parent end
function Methods:GetName() return self._name end
function Methods:SetScript(name, handler)
	Need(SCRIPTS[name] or (SCRIPTS_BY_KIND[self._kind] and SCRIPTS_BY_KIND[self._kind][name]), self._kind .. " has no script " .. tostring(name))
	Need(handler == nil or rawtype(handler) == "function", "SetScript: the handler must be a function")
	self._scripts[name] = handler
	if handler and MOUSE_SCRIPTS[name] then self._mouse = true end
	if name == "OnSizeChanged" and handler and not self._sizeWatched then
		-- what the frame takes its size to be now : a change from this is told (sim.layout)
		self._sizeWatched, self._lastW, self._lastH = true, self._width or 0, self._height or 0
		local list = self._client.sized or {}
		self._client.sized = list
		list[#list + 1] = self
	end
end
function Methods:GetScript(name) return self._scripts[name] end
function Methods:HookScript(name, handler)
	Need(SCRIPTS[name] or (SCRIPTS_BY_KIND[self._kind] and SCRIPTS_BY_KIND[self._kind][name]), self._kind .. " has no script " .. tostring(name))
	local before = self._scripts[name]
	self._scripts[name] = function(...)
		if before then before(...) end
		handler(...)
	end
	if MOUSE_SCRIPTS[name] then self._mouse = true end
end
function Methods:RegisterEvent(event)
	if knownEvents and not knownEvents[event] then error("Frame:RegisterEvent(): Attempt to register unknown event \"" .. tostring(event) .. "\"", 2) end
	Need(not self._client.refuse[event], "Frame:RegisterEvent(): this client refuses " .. tostring(event))
	self._events[event] = true
end
function Methods:RegisterUnitEvent(event, unit)
	if knownEvents and not knownEvents[event] then error("Frame:RegisterUnitEvent(): Attempt to register unknown event \"" .. tostring(event) .. "\"", 2) end
	Need(rawtype(unit) == "string", "RegisterUnitEvent: a unit expected")
	self._unitEvents[event] = unit
end
function Methods:UnregisterEvent(event) self._events[event], self._unitEvents[event] = nil, nil end
function Methods:IsEventRegistered(event) return self._events[event] == true or self._unitEvents[event] ~= nil end

function Methods:CreateTexture(name, layer, template)
	Need(layer == nil or LAYERS[layer], "CreateTexture: unknown layer " .. tostring(layer))
	Need(template == nil, "CreateTexture: the mock has no templates")
	local texture = New(self._client, "Texture", name, self)
	texture._layer = layer or "ARTWORK"
	return texture
end
-- A mask (Crimson Hall's crest, 0.39.1) : a texture that cuts the textures it is added to into its own shape.
function Methods:CreateMaskTexture(name, layer)
	Need(layer == nil or LAYERS[layer], "CreateMaskTexture: unknown layer " .. tostring(layer))
	local mask = New(self._client, "MaskTexture", name, self)
	mask._layer = layer or "ARTWORK"
	return mask
end
function Methods:AddMaskTexture(mask)
	Need(IsWidget(mask) and rawget(mask, "_kind") == "MaskTexture", "AddMaskTexture: a mask texture expected")
	self._masks = self._masks or {}
	self._masks[#self._masks + 1] = mask
end
function Methods:CreateFontString(name, layer, template)
	Need(layer == nil or LAYERS[layer], "CreateFontString: unknown layer " .. tostring(layer))
	Need(template == nil, "CreateFontString: the mock has no templates")
	local text = New(self._client, "FontString", name, self)
	text._layer = layer or "ARTWORK"
	return text
end
------------------------------------------------------------------------------------------------------------
-- Animations (0.21.0, for the Christmas look) : a group made on a texture or a frame, its animations, and whether
-- it plays. Nothing moves here. A repeating group starts over when a scenario says (sim.loop), and its OnLoop runs
-- then, as the game runs it each time the group starts again.

local ANIMATIONS = { Alpha = 1, Translation = 1, Rotation = 1, Scale = 1 }
local LOOPING = { NONE = 1, REPEAT = 1, BOUNCE = 1 }
local SMOOTHING = { NONE = 1, IN = 1, OUT = 1, IN_OUT = 1 }

local function Animation(client, kind, parent)
	return setmetatable({ _kind = kind, _parent = parent, _client = client, _scripts = {}, _events = {}, _unitEvents = {},
		_points = {}, _shown = true, _enabled = true, _scale = 1, _alpha = 1 }, Widget)
end
function Methods:CreateAnimationGroup(name, template)
	Need(name == nil or rawtype(name) == "string", "CreateAnimationGroup: a name is text")
	Need(template == nil, "CreateAnimationGroup: the mock has no templates")
	local group = Animation(self._client, "AnimationGroup", self)
	group._animations, group._looping = {}, "NONE"
	local list = self._client.animationGroups or {}
	self._client.animationGroups = list
	list[#list + 1] = group
	return group
end
function Methods:CreateAnimation(kind, name, template)
	Need(self._kind == "AnimationGroup", "CreateAnimation: only an animation group makes animations")
	Need(ANIMATIONS[kind], "CreateAnimation: unknown kind " .. tostring(kind))
	Need(template == nil, "CreateAnimation: the mock has no templates")
	local animation = Animation(self._client, kind, self)
	animation._duration, animation._order, animation._delay = 0, 1, 0
	self._animations[#self._animations + 1] = animation
	return animation
end
function Methods:SetLooping(mode) Need(LOOPING[mode], "SetLooping: " .. tostring(mode)) self._looping = mode end
function Methods:GetLooping() return self._looping end
function Methods:Play()
	Need(self._kind == "AnimationGroup" or ANIMATIONS[self._kind], "Play: only an animation plays")
	self._playing = true
	Fire(self, "OnPlay")
end
function Methods:Stop()
	if self._playing then
		self._playing = false
		Fire(self, "OnStop", false)
	end
end
function Methods:IsPlaying() return self._playing == true end
function Methods:SetDuration(seconds) Need(IsNumber(seconds) and seconds >= 0, "SetDuration: seconds, not negative") self._duration = seconds end
function Methods:GetDuration()
	if self._kind ~= "AnimationGroup" then return self._duration end
	-- one order after another ; within an order, the longest
	local longest = {}
	for _, animation in ipairs(self._animations) do
		local order = animation._order
		longest[order] = math.max(longest[order] or 0, animation._delay + animation._duration)
	end
	local total = 0
	for _, seconds in pairs(longest) do total = total + seconds end
	return total
end
function Methods:SetStartDelay(seconds) Need(IsNumber(seconds) and seconds >= 0, "SetStartDelay: seconds, not negative") self._delay = seconds end
function Methods:SetOrder(order) Need(IsNumber(order) and order >= 1 and order <= 100 and order % 1 == 0, "SetOrder: a whole number from 1 to 100") self._order = order end
function Methods:SetSmoothing(mode) Need(SMOOTHING[mode], "SetSmoothing: " .. tostring(mode)) self._smoothing = mode end
function Methods:SetOffset(x, y) Need(IsNumber(x) and IsNumber(y), "SetOffset: two numbers expected") self._offset = { x, y } end
function Methods:SetFromAlpha(alpha) Need(IsNumber(alpha) and alpha >= 0 and alpha <= 1, "SetFromAlpha: a number from 0 to 1") self._from = alpha end
function Methods:SetToAlpha(alpha) Need(IsNumber(alpha) and alpha >= 0 and alpha <= 1, "SetToAlpha: a number from 0 to 1") self._to = alpha end

-- Every repeating group of a client that is playing starts over once : its OnLoop runs.
function sim.loop(client)
	for _, group in ipairs(client.animationGroups or {}) do
		if group._playing and group._looping ~= "NONE" then Fire(group, "OnLoop", "FORWARD") end
	end
end

------------------------------------------------------------------------------------------------------------
-- Model scenes (0.22.0, Santa's sleigh) : a scene keeps its camera, and its actors are objects of their own (not
-- regions) with a model, a place, a turn, a size and an animation. Nothing is drawn or loaded here : an actor's
-- model is there at once, unless the client has no such model (client.models[display] = false : never) or is slow
-- to load (client.slowModels = true : until a scenario says, sim.loadModels).

-- Dress-up models (0.25.0, the Gear page) : nothing is drawn ; what a model was told is kept for the scenarios and
-- the pictures : _unit (SetUnit), _tried { { link, hand, enchant } } (TryOn, emptied by SetUnit and Undress),
-- _undressed, _sheathed, _rotation, _zoom.
local HAND_SLOTS = { MAINHANDSLOT = 1, SECONDARYHANDSLOT = 1 }
function Methods:SetUnit(unit, blend, native)
	Need(self._kind == "DressUpModel", "SetUnit: the mock's only models are dress-up models")
	Need(rawtype(unit) == "string" and unit ~= "", "SetUnit: a unit expected")
	Need(blend == nil or rawtype(blend) == "boolean", "SetUnit: blend is true or false")
	Need(native == nil or rawtype(native) == "boolean", "SetUnit: useNativeForm is true or false")
	self._unit, self._tried, self._undressed, self._units = unit, {}, false, (self._units or 0) + 1
	return true
end
function Methods:Undress()
	Need(self._kind == "DressUpModel", "Undress: a dress-up model's")
	self._tried, self._undressed = {}, true
end
function Methods:TryOn(link, hand, enchant)
	Need(self._kind == "DressUpModel", "TryOn: a dress-up model's")
	Need((rawtype(link) == "string" and link:find("^item:%d+")) or IsNumber(link), "TryOn: an item string or number expected")
	Need(hand == nil or HAND_SLOTS[hand], "TryOn: unknown hand slot " .. tostring(hand))
	Need(enchant == nil or (IsNumber(enchant) and enchant > 0), "TryOn: the enchant is a number")
	Need(self._unit ~= nil, "TryOn: the model shows nobody yet")
	-- an item the client has still to load (client.pendingItems[id]) : not put on, and the answer says so (DataPending)
	local wanted = rawtype(link) == "string" and tonumber(link:match("^item:(%d+)"))
	if self._client and self._client.pendingItems and self._client.pendingItems[wanted] then return 3 end
	self._tried[#self._tried + 1] = { link = link, hand = hand, enchant = enchant }
	return 0
end
function Methods:SetSheathed(sheathed, hide)
	Need(rawtype(sheathed) == "boolean", "SetSheathed: true or false expected")
	self._sheathed = sheathed
end
function Methods:SetRotation(radians, animate)
	Need(IsNumber(radians), "SetRotation: a number expected")
	self._rotation = radians
end
function Methods:SetPortraitZoom(zoom)
	Need(IsNumber(zoom), "SetPortraitZoom: a number expected")
	self._zoom = zoom
end
function Methods:SetKeepModelOnHide(keep) Need(rawtype(keep) == "boolean", "SetKeepModelOnHide: true or false expected") end
function Methods:ClearModel() self._unit, self._tried = nil, {} end

function Methods:CreateActor(name, template)
	Need(self._kind == "ModelScene", "CreateActor: only a model scene makes actors")
	Need(name == nil or rawtype(name) == "string", "CreateActor: a name is text")
	Need(template == nil, "CreateActor: the mock has no templates")
	local actor = Animation(self._client, "ModelSceneActor", self)
	local actors = rawget(self, "_actors") or {}
	rawset(self, "_actors", actors)
	actors[#actors + 1] = actor
	return actor
end
function Methods:SetModelByCreatureDisplayID(display, custom)
	Need(IsNumber(display) and display > 0 and display % 1 == 0, "SetModelByCreatureDisplayID: a display number expected")
	Need(custom == nil or rawtype(custom) == "boolean", "SetModelByCreatureDisplayID: true or false expected")
	local there = (self._client.models or {})[display] ~= false
	self._display, self._loaded = display, there and not self._client.slowModels
	return there
end
-- A model by its file's number (the New Year fireworks) : there, slow or missing as a display is (client.models[file]).
function Methods:SetModelByFileID(file, mips)
	Need(IsNumber(file) and file > 0 and file % 1 == 0, "SetModelByFileID: a file number expected")
	Need(mips == nil or rawtype(mips) == "boolean", "SetModelByFileID: useMips is true or false")
	local there = (self._client.models or {})[file] ~= false
	self._file, self._loaded = file, there and not self._client.slowModels
	return there
end
function Methods:IsLoaded() return self._loaded == true end
function Methods:SetPosition(x, y, z)
	Need(IsNumber(x) and IsNumber(y) and IsNumber(z), "SetPosition: three numbers expected")
	self._position = { x, y, z }
end
function Methods:SetYaw(yaw) Need(IsNumber(yaw), "SetYaw: a number expected") self._yaw = yaw end
function Methods:SetAnimation(animation, variation, speed, offset)
	Need(IsNumber(animation) and animation >= 0 and animation % 1 == 0, "SetAnimation: an animation number expected")
	Need(variation == nil or IsNumber(variation), "SetAnimation: the variation is a number")
	Need(speed == nil or (IsNumber(speed) and speed > 0), "SetAnimation: the speed is a positive number")
	Need(offset == nil or IsNumber(offset), "SetAnimation: the offset is seconds")
	self._animation, self._played = animation, (self._played or 0) + 1
end
function Methods:SetCameraPosition(x, y, z)
	Need(IsNumber(x) and IsNumber(y) and IsNumber(z), "SetCameraPosition: three numbers expected")
	self._camera = { x, y, z }
end
function Methods:SetCameraOrientationByYawPitchRoll(yaw, pitch, roll)
	Need(IsNumber(yaw) and IsNumber(pitch) and IsNumber(roll), "SetCameraOrientationByYawPitchRoll: three numbers expected")
	self._look = { yaw, pitch, roll }
end
function Methods:SetCameraFieldOfView(fov)
	Need(IsNumber(fov) and fov > 0 and fov < math.pi, "SetCameraFieldOfView: radians, between 0 and pi")
	self._fov = fov
end
function Methods:SetLightType(kind) Need(kind == 0 or kind == 1, "SetLightType: 0 (directional) or 1 (point)") self._light = kind end

-- Every actor of a client that was slow to load has its model now.
function sim.loadModels(client)
	client.slowModels = nil
	for _, widget in ipairs(client.widgets) do
		for _, actor in ipairs(rawget(widget, "_actors") or {}) do
			local model = actor._display or actor._file
			if model and (client.models or {})[model] ~= false then actor._loaded = true end
		end
	end
end

-- Lets time pass a step at a time, and after each step runs the OnUpdate of every shown frame that has one, as the
-- game does every frame (sim.advance runs the timers only).
function sim.frames(seconds, step)
	step = step or 0.1
	local done = 0
	while done < seconds - 1e-9 do
		local this = math.min(step, seconds - done)
		sim.advance(this)
		done = done + this
		for _, client in ipairs(sim.clients) do
			for _, widget in ipairs(client.widgets) do
				local handler = widget._scripts.OnUpdate
				if handler and Visible(widget) then handler(widget, this) end
			end
		end
	end
end

function Methods:SetFont(path, size, flags)
	Need(rawtype(path) == "string", "SetFont: the font file must be text")
	Need(IsNumber(size) and size > 0, "SetFont: the height must be a positive number")
	Need(flags == nil or rawtype(flags) == "string", "SetFont: the flags must be text")
	self._font = { path, size, flags or "" }
	return true
end
function Methods:GetFont() if self._font then return self._font[1], self._font[2], self._font[3] end end
function Methods:SetJustifyH(side) Need(side == "LEFT" or side == "CENTER" or side == "RIGHT", "SetJustifyH: " .. tostring(side)) self._justifyH = side end
function Methods:SetJustifyV(side) Need(side == "TOP" or side == "MIDDLE" or side == "BOTTOM", "SetJustifyV: " .. tostring(side)) self._justifyV = side end
function Methods:SetWordWrap(wrap) Need(rawtype(wrap) == "boolean", "SetWordWrap: true or false expected") self._wrap = wrap end

function Methods:SetText(text)
	Need(not IsSecret(text), "the mock's SetText takes no secret value (the addon never shows one)")
	Need(text == nil or rawtype(text) == "string" or rawtype(text) == "number", "SetText: text expected, got " .. Type(text))
	if self._kind == "FontString" or self._kind == "EditBox" then Need(self._font, self._kind .. ":SetText(): Font not set") end
	text = text == nil and "" or tostring(text)
	if self._kind == "EditBox" then
		if self._letters and self._letters > 0 and #text > self._letters then text = text:sub(1, self._letters) end
		local changed = text ~= self._text
		self._text = text
		self._cursor = nil
		if changed then Fire(self, "OnTextChanged", self._client.typing == true) end
		return
	end
	self._text = text
end
function Methods:GetText() return self._text or "" end
function Methods:SetMaxLetters(count) Need(IsNumber(count) and count >= 0, "SetMaxLetters: a number expected") self._letters = count end
function Methods:SetAutoFocus(flag) Need(rawtype(flag) == "boolean", "SetAutoFocus: true or false expected") end
function Methods:SetMultiLine(flag) Need(rawtype(flag) == "boolean", "SetMultiLine: true or false expected") self._multi = flag end
function Methods:SetTextInsets(l, r, t, b) Need(IsNumber(l) and IsNumber(r) and IsNumber(t) and IsNumber(b), "SetTextInsets: four numbers expected") end
function Methods:SetCursorPosition(at) Need(IsNumber(at), "SetCursorPosition: a number expected") self._cursor = at end
-- where the cursor stands : after the last letter, unless it was put elsewhere (SetText puts it at the end)
function Methods:GetCursorPosition()
	local length = #(self._text or "")
	return math.max(0, math.min(self._cursor or length, length))
end
-- a text put in at the cursor, the cursor after it ; no more than the box holds
function Methods:Insert(text)
	Need(rawtype(text) == "string", "Insert: text expected, got " .. Type(text))
	local old, at = self._text or "", self:GetCursorPosition()
	if self._letters and self._letters > 0 then text = text:sub(1, math.max(0, self._letters - #old)) end
	if text == "" then return end
	self._text = old:sub(1, at) .. text .. old:sub(at + 1)
	self._cursor = at + #text
	Fire(self, "OnTextChanged", self._client.typing == true)
end
function Methods:SetFocus()
	Need(self._kind == "EditBox", "SetFocus: only a box to type into can have the keyboard")
	local before = self._client.focus
	if before == self then return end
	self._client.focus = self
	-- the box that had the keyboard hears it went, then this one that it came (0.20.1, for Kit.ReadOnly)
	if before then Fire(before, "OnEditFocusLost") end
	if self._client.focus == self then Fire(self, "OnEditFocusGained") end
end
function Methods:ClearFocus()
	if self._client.focus == self then
		self._client.focus = nil
		Fire(self, "OnEditFocusLost")
	end
end
function Methods:HasFocus() return self._client.focus == self end
function Methods:GetStringWidth() return #(self._text or "") * 6 end
function Methods:SetScrollChild(child) self._scrollChild = child end
function Methods:SetVerticalScroll(value) self._verticalScroll = value end
function Methods:GetVerticalScroll() return self._verticalScroll or 0 end
function Methods:SetClipsChildren(value) self._clipsChildren = value end
function Methods:GetStringHeight() return self._font and self._font[2] or 12 end
function Methods:AddLine(text, r, g, b, wrap)
	Need(rawtype(text) == "string", "AddLine: text expected, got " .. Type(text))
	self._lines = self._lines or {}
	self._lines[#self._lines + 1] = text
end
-- the game's tooltip for a link ("item:2840") : what it would show is the link's own business
function Methods:SetHyperlink(link)
	Need(rawtype(link) == "string" and link ~= "", "SetHyperlink: a link expected")
	self._link = link
	self._lines = { link }
end
function Methods:SetOwner(owner, anchor)
	Need(IsWidget(owner), "SetOwner: not a widget")
	Need(rawtype(anchor) == "string" and anchor:match("^ANCHOR_"), "SetOwner: unknown anchor " .. tostring(anchor))
	self._lines = {}
	self._owner = owner
end
-- (0.24.0) the build's own action buttons ask GameTooltip:GetOwner() == self
function Methods:GetOwner() return self._owner end

-- Geometry as the client works it out : a side set by two points, the size where only one point sets it. In
-- UIParent's units (UIParent is client.env.UIParent, 1600 x 900 unless a test makes the screen another size) ;
-- a widget's own units are those divided by its effective scale. A frame with an OnSizeChanged script hears of a
-- new size when the scenario's clock moves on, a button is clicked or a command typed (sim.layout).
local function Dirty(widget)
	if widget._client and widget._kind ~= "FontString" and widget._kind ~= "Texture" then widget._client._dirty = true end
end
local function EffectiveScale(widget)
	local scale = 1
	while widget do
		scale = scale * (widget._scale or 1)
		widget = widget._parent
	end
	return scale
end
local function PointAt(rect, point)
	local x = point:find("LEFT") and rect[1] or point:find("RIGHT") and rect[3] or (rect[1] + rect[3]) / 2
	local y = point:find("TOP") and rect[4] or point:find("BOTTOM") and rect[2] or (rect[2] + rect[4]) / 2
	return x, y
end
local function Rect(widget, depth)
	depth = (depth or 0) + 1
	local root = widget._client and widget._client.env and widget._client.env.UIParent
	if widget == root or depth > 60 then return { 0, 0, widget._width or 0, widget._height or 0 } end
	local scale = EffectiveScale(widget)
	local wide, tall = (widget._width or 0) * scale, (widget._height or 0) * scale
	local points = widget._points
	if points.ALL then
		local other = points.ALL[1] or widget._parent or root
		local rect = other and Rect(other, depth) or { 0, 0, 0, 0 }
		return { rect[1], rect[2], rect[3], rect[4] }
	end
	local left, right, top, bottom, middleX, middleY
	for point, spec in pairs(points) do
		local other = spec[1] or widget._parent or root
		local rect = other and Rect(other, depth) or { 0, 0, 0, 0 }
		local x, y = PointAt(rect, spec[4] or point)
		x, y = x + (spec[2] or 0) * scale, y + (spec[3] or 0) * scale
		if point:find("LEFT") then left = x elseif point:find("RIGHT") then right = x else middleX = x end
		if point:find("TOP") then top = y elseif point:find("BOTTOM") then bottom = y else middleY = y end
	end
	if not next(points) then
		local base = widget._parent or root
		local rect = base and base ~= widget and Rect(base, depth) or { 0, 0, 0, 0 }
		left, top = rect[1], rect[4]
	end
	if left and not right then right = left + wide elseif right and not left then left = right - wide
	elseif not left then left = (middleX or 0) - wide / 2 right = left + wide end
	if top and not bottom then bottom = top - tall elseif bottom and not top then top = bottom + tall
	elseif not top then bottom = (middleY or 0) - tall / 2 top = bottom + tall end
	return { left, bottom, right, top }
end
sim.rect = Rect

function sim.layout(client)
	local guard = 0
	while client._dirty and guard < 10 do
		guard = guard + 1
		client._dirty = false
		for _, widget in ipairs(client.sized or {}) do
			local handler = widget._scripts.OnSizeChanged
			if handler then
				local wide, tall = widget:GetWidth(), widget:GetHeight()
				if math.abs(wide - (widget._lastW or 0)) > 0.01 or math.abs(tall - (widget._lastH or 0)) > 0.01 then
					widget._lastW, widget._lastH = wide, tall
					handler(widget, wide, tall)
				end
			end
		end
	end
end

function Methods:SetSize(width, height)
	Need(IsNumber(width) and IsNumber(height) and width >= 0 and height >= 0, "SetSize: two numbers that are not negative expected")
	self._width, self._height = width, height
	Dirty(self)
end
function Methods:SetWidth(width) Need(IsNumber(width) and width >= 0, "SetWidth: a number that is not negative expected") self._width = width Dirty(self) end
function Methods:SetHeight(height) Need(IsNumber(height) and height >= 0, "SetHeight: a number that is not negative expected") self._height = height Dirty(self) end
function Methods:GetWidth()
	if not next(self._points) then return self._width or 0 end
	local rect = Rect(self)
	return (rect[3] - rect[1]) / EffectiveScale(self)
end
function Methods:GetHeight()
	if not next(self._points) then return self._height or 0 end
	local rect = Rect(self)
	return (rect[4] - rect[2]) / EffectiveScale(self)
end
function Methods:GetSize() return self:GetWidth(), self:GetHeight() end
function Methods:SetResizable(flag) Need(rawtype(flag) == "boolean", "SetResizable: true or false expected") self._resizable = flag end
function Methods:SetResizeBounds(minW, minH, maxW, maxH)
	Need(IsNumber(minW) and IsNumber(minH) and (maxW == nil or IsNumber(maxW)) and (maxH == nil or IsNumber(maxH)), "SetResizeBounds: numbers expected")
	self._bounds = { minW, minH, maxW, maxH }
end
function Methods:StartSizing(point)
	Need(self._resizable, "StartSizing: the frame is not resizable")
	Need(point == nil or POINTS[point], "StartSizing: unknown point " .. tostring(point))
	self._sizing = true
end
function Methods:GetFrameLevel() return self._level or 1 end
function Methods:SetFrameLevel(level) Need(IsNumber(level) and level >= 0 and level <= 10000, "SetFrameLevel: a number from 0 to 10000 expected") self._level = level end
function Methods:SetFrameStrata(strata) Need(STRATA[strata], "SetFrameStrata: " .. tostring(strata)) self._strata = strata end
function Methods:GetFrameStrata()
	local widget = self
	while widget do
		if widget._strata then return widget._strata end
		widget = widget._parent
	end
	return "MEDIUM"
end
function Methods:SetToplevel(flag) Need(rawtype(flag) == "boolean", "SetToplevel: true or false expected") end
function Methods:SetScale(scale) Need(IsNumber(scale) and scale > 0, "SetScale: a positive number expected") self._scale = scale Dirty(self) end
function Methods:GetScale() return self._scale end
function Methods:GetEffectiveScale() return self._scale end
function Methods:SetAlpha(alpha) Need(IsNumber(alpha) and alpha >= 0 and alpha <= 1, "SetAlpha: a number from 0 to 1 expected") self._alpha = alpha end
function Methods:GetAlpha() return self._alpha end
function Methods:SetPoint(point, a, b, c, d)
	Need(POINTS[point], "SetPoint: unknown point " .. tostring(point))
	local relative, relativePoint
	if IsWidget(a) then
		relative = a
		a, b, c = b, c, d
	end
	if rawtype(a) == "string" then
		Need(POINTS[a], "SetPoint: unknown relative point " .. tostring(a))
		relativePoint = a
		a, b = b, c
	end
	Need(a == nil or IsNumber(a), "SetPoint: the x offset is not a usable number")
	Need(b == nil or IsNumber(b), "SetPoint: the y offset is not a usable number")
	Need(relative ~= self, "SetPoint: a region cannot be anchored to itself")
	self._points[point] = { relative, a or 0, b or 0, relativePoint or point }
	Dirty(self)
end
function Methods:ClearAllPoints() self._points = {} Dirty(self) end
function Methods:SetAllPoints(other) Need(other == nil or IsWidget(other), "SetAllPoints: not a widget") self._points = { ALL = { other, 0, 0 } } Dirty(self) end
function Methods:GetCenter() return 800, 450 end
function Methods:GetLeft() return 400 end
function Methods:GetTop() return 700 end

local function Colour(name)
	return function(self, r, g, b, a)
		Need(IsNumber(r) and IsNumber(g) and IsNumber(b) and (a == nil or IsNumber(a)), name .. ": numbers expected")
		self["_" .. name] = { r, g, b, a }
	end
end
Methods.SetTextColor, Methods.SetColorTexture, Methods.SetVertexColor = Colour("SetTextColor"), Colour("SetColorTexture"), Colour("SetVertexColor")
function Methods:SetTexture(texture)
	Need(texture == nil or rawtype(texture) == "string" or rawtype(texture) == "number", "SetTexture: a file expected")
	-- a client without the game's art says so : false, and nothing is set (an addon's own images are always there)
	if self._client.noArt and rawtype(texture) == "string" and not texture:find("Interface\\AddOns\\", 1, true) then return false end
	-- a file the player has not put where they said (client.missingFiles = { [path] = true }) : false, as above
	if self._client.missingFiles and self._client.missingFiles[texture] then return false end
	self._texture = texture
	return true
end
function Methods:GetTexture() return self._texture end
function Methods:SetAtlas(atlas)
	Need(rawtype(atlas) == "string", "SetAtlas: an atlas is named by a string")
	self._atlas, self._texture = atlas, nil
end
function Methods:SetTexCoord(...)
	for index = 1, select("#", ...) do Need(IsNumber((select(index, ...))), "SetTexCoord: numbers expected") end
	self._coords = { ... }
end
function Methods:SetBlendMode(mode)
	Need(mode == "ADD" or mode == "BLEND" or mode == "DISABLE" or mode == "MOD" or mode == "ALPHAKEY", "SetBlendMode: " .. tostring(mode))
	self._blend = mode
end
function Methods:SetDrawLayer(layer, sub) Need(LAYERS[layer], "SetDrawLayer: unknown layer " .. tostring(layer)) end
function Methods:EnableMouse(flag) Need(rawtype(flag) == "boolean", "EnableMouse: true or false expected, got " .. Type(flag)) self._mouse = flag end
function Methods:SetHyperlinksEnabled(flag) Need(rawtype(flag) == "boolean", "SetHyperlinksEnabled: true or false expected") self._hyperlinks = flag end
function Methods:EnableMouseWheel(flag) Need(rawtype(flag) == "boolean", "EnableMouseWheel: true or false expected") end
function Methods:SetMovable(flag) Need(rawtype(flag) == "boolean", "SetMovable: true or false expected") self._movable = flag end
function Methods:SetClampedToScreen(flag) Need(rawtype(flag) == "boolean", "SetClampedToScreen: true or false expected") end
function Methods:RegisterForDrag(...) for index = 1, select("#", ...) do Need(rawtype((select(index, ...))) == "string", "RegisterForDrag: button names expected") end end
function Methods:RegisterForClicks(...) for index = 1, select("#", ...) do Need(rawtype((select(index, ...))) == "string", "RegisterForClicks: click names expected") end end
function Methods:StartMoving() Need(self._movable, "StartMoving: the frame is not movable") end
function Methods:StopMovingOrSizing() self._sizing = nil end
function Methods:SetEnabled(flag) Need(rawtype(flag) == "boolean", "SetEnabled: true or false expected") self._enabled = flag end
function Methods:LockHighlight() Need(self._kind == "Button", "LockHighlight: only a button has a highlight") self._locked = true end
function Methods:UnlockHighlight() Need(self._kind == "Button", "UnlockHighlight: only a button has a highlight") self._locked = false end
function Methods:Enable() self._enabled = true end
function Methods:Disable() self._enabled = false end
function Methods:IsEnabled() return self._enabled end
-- Is the mouse over it ? A scenario puts it over a frame with client.over = frame.
function Methods:IsMouseOver() return self._client.over == self end
function Methods:Click(button)
	Need(self._kind == "Button", "Click: only a button can be clicked")
	if self._enabled and Visible(self) then Fire(self, "OnClick", button or "LeftButton", false) end
end

------------------------------------------------------------------------------------------------------------
-- A list of everything a client has on screen, for drawing a picture of it (preview.py). JSON, one object per
-- widget, in the order they were made.

local function Json(value)
	local kind = rawtype(value)
	if kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then return "0" end
		return string.format("%.4f", value)
	elseif kind == "boolean" then
		return value and "true" or "false"
	elseif kind == "string" then
		return '"' .. value:gsub('[%z\1-\31"\\]', function(char) return string.format("\\u%04x", char:byte()) end) .. '"'
	elseif kind == "table" then
		if #value > 0 or next(value) == nil then
			local items = {}
			for index = 1, #value do items[index] = Json(value[index]) end
			return "[" .. table.concat(items, ",") .. "]"
		end
		local items = {}
		for key, inner in pairs(value) do items[#items + 1] = Json(tostring(key)) .. ":" .. Json(inner) end
		return "{" .. table.concat(items, ",") .. "}"
	end
	return "null"
end

function sim.dump(client)
	local ids, out = {}, {}
	for index, widget in ipairs(client.widgets) do ids[widget] = index end
	for index, widget in ipairs(client.widgets) do
		local points = {}
		for point, spec in pairs(widget._points) do
			points[#points + 1] = { point, spec[1] and ids[spec[1]] or 0, spec[4] or point, spec[2] or 0, spec[3] or 0 }
		end
		local item = { id = index, parent = widget._parent and ids[widget._parent] or 0, kind = widget._kind, shown = widget._shown and true or false,
			w = widget._width or 0, h = widget._height or 0, scale = widget._scale or 1, alpha = widget._alpha or 1,
			level = widget._level or 0, strata = widget._strata or "", layer = widget._layer or "", points = points,
			text = widget._text or "", name = widget._name or "", enabled = widget._enabled and true or false }
		if widget._SetColorTexture then item.color = { widget._SetColorTexture[1], widget._SetColorTexture[2], widget._SetColorTexture[3], widget._SetColorTexture[4] or 1 } end
		if widget._SetVertexColor then item.vertex = { widget._SetVertexColor[1], widget._SetVertexColor[2], widget._SetVertexColor[3], widget._SetVertexColor[4] or 1 } end
		if widget._SetTextColor then item.tcolor = { widget._SetTextColor[1], widget._SetTextColor[2], widget._SetTextColor[3], widget._SetTextColor[4] or 1 } end
		if rawtype(widget._texture) == "string" then item.tex = widget._texture end
		if rawtype(widget._texture) == "number" then item.tex = "#" .. widget._texture end -- a file by its number
		if widget._coords then item.coords = widget._coords end
		for _, mask in ipairs(rawget(widget, "_masks") or {}) do
			-- the game's round portrait mask : the texture is drawn as a circle
			if rawtype(mask._texture) == "string" and mask._texture:find("TempPortraitAlphaMask", 1, true) then item.round = true end
		end
		if widget._blend then item.blend = widget._blend end
		if widget._kind == "ModelScene" then
			-- its camera and actors, for the pictures' stand-ins (0.22.0)
			local actors = {}
			for _, actor in ipairs(rawget(widget, "_actors") or {}) do
				actors[#actors + 1] = { display = actor._display or 0, loaded = actor._loaded == true, shown = actor._shown and true or false,
					pos = actor._position or { 0, 0, 0 }, yaw = actor._yaw or 0, scale = actor._scale or 1 }
			end
			item.actors, item.camera, item.fov = actors, widget._camera, widget._fov
		end
		if widget._kind == "DressUpModel" then
			item.model = { unit = widget._unit or "", tried = #(widget._tried or {}), sheathed = widget._sheathed == true }
		end
		if widget._font then item.fsize, item.fflags, item.ffile = widget._font[2], widget._font[3], widget._font[1] end
		if widget._justifyH then item.jh = widget._justifyH end
		if widget._justifyV then item.jv = widget._justifyV end
		if widget._wrap ~= nil then item.wrap = widget._wrap end
		if widget._multi then item.multi = true end
		if client.focus == widget then item.focus = true end
		if widget._template then item.template = widget._template end
		if widget._atlas then item.atlas = widget._atlas end
		if widget._checked ~= nil then item.checked = widget._checked and true or false end
		if widget._center then item.center = widget._center end
		if widget._edge then item.edge = widget._edge end
		if rawtype(rawget(widget, "dwStyle")) == "string" then item.style = rawget(widget, "dwStyle") end
		if rawtype(rawget(widget, "dwLook")) == "string" then item.look = rawget(widget, "dwLook") end
		if rawtype(rawget(widget, "dwPage")) == "string" then item.page = rawget(widget, "dwPage") end
		if widget._locked then item.locked = true end
		out[index] = Json(item)
	end
	return "[" .. table.concat(out, ",\n") .. "]"
end

------------------------------------------------------------------------------------------------------------
-- A client

local Client = {}
Client.__index = Client

local function Copy(value, seen)
	if rawtype(value) ~= "table" then
		assert(rawtype(value) ~= "function" and rawtype(value) ~= "userdata", "saved data holds something a file cannot")
		return value
	end
	seen = seen or {}
	assert(not seen[value], "saved data refers to itself")
	seen[value] = true
	local out = {}
	for key, inner in pairs(value) do
		assert(rawtype(key) == "string" or rawtype(key) == "number", "saved data has a key a file cannot hold")
		out[key] = Copy(inner, seen)
	end
	seen[value] = nil
	return out
end
sim.copy = Copy

function Client:fire(event, ...)
	if not self.online then return end
	for _, widget in ipairs(self.widgets) do
		local unit = widget._unitEvents[event]
		if widget._events[event] or (unit and unit == (...)) then
			local handler = widget._scripts.OnEvent
			if handler then handler(widget, event, ...) end
		end
	end
end

function Client:roster()
	local list = {}
	for _, other in ipairs(sim.clients) do
		if other.guild == self.guild and other.guild then
			list[#list + 1] = { other.wire, "Member", 3, other.level, "", other.zone or "Stranglethorn Vale", "", "", other.online, 0, other.class }
		end
	end
	for _, extra in ipairs(sim.extras) do
		if extra.guild == self.guild then list[#list + 1] = { extra.name, "Member", 3, extra.level or 20, "", "", "", "", false, 0, extra.class or "MAGE" } end
	end
	return list
end

local function BuildEnv(client)
	local env = {}
	client.env = env
	env._G = env
	for _, name in ipairs({ "string", "table", "math", "pairs", "ipairs", "next", "tostring", "tonumber", "select", "unpack", "pcall", "error",
		"assert", "setmetatable", "getmetatable", "rawget", "rawset", "rawequal" }) do env[name] = _G[name] end
	env.type = Type
	env.issecretvalue = IsSecret
	-- time{} and date("*t") as the game's (os.time and os.date) ; any other date format : a fixed day, as before
	env.time = function(parts)
		if rawtype(parts) == "table" then return os.time(parts) end
		return math.floor(sim.server)
	end
	env.date = function(format, at)
		if format == "*t" then return os.date("*t", math.floor(at or sim.server)) end
		if client.realDates and rawtype(format) == "string" then return os.date(format, math.floor(at or sim.server)) end
		return "2026-11-20"
	end
	env.GetTime = function() return sim.uptime end
	env.GetServerTime = function() return math.floor(sim.server + (client.skew or 0)) end
	env.IsControlKeyDown = function() return client.ctrl == true end
	env.geterrorhandler = function() return function(problem) client.errors[#client.errors + 1] = tostring(problem) end end
	-- DW_TRACE=1 : an error caught by the addon keeps where it happened (for finding one, not for the checks)
	if os and os.getenv and os.getenv("DW_TRACE") and debug and debug.traceback then
		env.pcall = function(fn, ...)
			local args, count = { ... }, select("#", ...)
			return xpcall(function() return fn(unpack(args, 1, count)) end, debug.traceback)
		end
	end
	env.hooksecurefunc = function(owner, name, hook)
		if rawtype(owner) == "string" then owner, name, hook = env, owner, name end
		local before = owner[name]
		assert(rawtype(before) == "function", "hooksecurefunc: " .. tostring(name) .. " is not a function")
		owner[name] = function(...)
			local results = { before(...) }
			hook(...)
			return unpack(results)
		end
	end
	env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
	env.WOW_PROJECT_ID = 18
	env.GetBuildInfo = function() return "1.60.1", "70959", "Nov 14 2026", 16001 end
	env.UISpecialFrames = {}
	env.SlashCmdList = {}
	env.SOUNDKIT = { RAID_WARNING = 8959, READY_CHECK = 8960, IG_QUEST_LIST_COMPLETE = 878, IG_MAINMENU_OPTION_CHECKBOX_ON = 856 }
	env.PlaySound = function(id, channel) client.sounds[#client.sounds + 1] = id end

	env.CreateFrame = function(kind, name, parent, template)
		-- a tick box is a button that keeps a tick : clicking it turns the tick before OnClick runs
		local made = kind == "CheckButton" and "Button" or kind
		assert(CREATABLE[made], "CreateFrame: the mock does not make a " .. tostring(kind))
		assert(parent == nil or IsWidget(parent), "CreateFrame: the parent is not a widget")
		local applies = {}
		if template ~= nil then
			assert(rawtype(template) == "string", "CreateFrame: a template is named by a string")
			for one in template:gmatch("[^, ]+") do
				local apply = not client.noTemplates and sim.templates[one]
				if not apply then error("CreateFrame: Couldn't find inherited node: " .. one, 2) end
				applies[#applies + 1] = apply
			end
		end
		local widget = New(client, made, name, parent)
		if kind == "CheckButton" then
			widget._checked = false
			rawset(widget, "SetChecked", function(self, on) self._checked = on and true or false end)
			rawset(widget, "GetChecked", function(self) return self._checked end)
			rawset(widget, "Click", function(self, button)
				if self._enabled and Visible(self) then
					self._checked = not self._checked
					Fire(self, "OnClick", button or "LeftButton", false)
				end
			end)
		end
		if template ~= nil then
			widget._template = template
			for _, apply in ipairs(applies) do apply(widget, client, env) end
		end
		return widget
	end
	env.UIParent = New(client, "Frame", "UIParent")
	env.UIParent._width, env.UIParent._height = 1600, 900
	env.GameTooltip = New(client, "GameTooltip", "GameTooltip")
	env.GameTooltip._shown = false
	env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) client.chat[#client.chat + 1] = text end }

	env.C_Timer = {
		After = function(seconds, fn)
			assert(IsNumber(seconds) and seconds >= 0 and rawtype(fn) == "function", "C_Timer.After: seconds and a function expected")
			sim.after(seconds, function() if client.session == env then fn() end end)
		end,
		NewTicker = function(seconds, fn)
			assert(IsNumber(seconds) and seconds > 0 and rawtype(fn) == "function", "C_Timer.NewTicker: seconds and a function expected")
			local timer = sim.after(seconds, function() if client.session == env then fn() end end, seconds)
			return { Cancel = function() timer.cancelled = true end }
		end,
	}
	-- Loading the load-on-demand addon Dawnwatch_Data (0.31.0) : its files run in this client's world, once.
	-- client.noDataAddon = true : it is not installed. client.dataAsks counts the asks, client.dataLoads the loads that ran.
	env.C_AddOns = {
		LoadAddOn = function(name)
			assert(rawtype(name) == "string", "C_AddOns.LoadAddOn: the addon's name expected")
			if name == "Dawnwatch_Data" then client.dataAsks = (client.dataAsks or 0) + 1 end
			if name ~= "Dawnwatch_Data" or client.noDataAddon then return false, "MISSING" end
			if client.dataLoaded then return true end
			for at = 1, #sim.files, 2 do
				if sim.files[at]:find("^Dawnwatch_Data\\") then
					local chunk = assert(loadstring(sim.files[at + 1], "@" .. sim.files[at]))
					setfenv(chunk, env)
					chunk("Dawnwatch_Data", {})
				end
			end
			client.dataLoaded = true
			client.dataLoads = (client.dataLoads or 0) + 1
			return true
		end,
	}
	env.C_EventUtils = { IsEventValid = function(event) return not knownEvents or knownEvents[event] == true end }
	env.EventRegistry = {
		RegisterCallback = function(_, event, fn, owner) client.callbacks[event] = client.callbacks[event] or {} table.insert(client.callbacks[event], { fn, owner }) end,
		TriggerEvent = function(_, event, ...) for _, entry in ipairs(client.callbacks[event] or {}) do entry[1](entry[2], ...) end end,
	}

	-- the player and other units
	local function Unit(token)
		if token == "player" then return client.me end
		return client.units[token]
	end
	local function Hidden(unit) return unit and unit.hidden end
	env.UnitName = function(token)
		local unit = Unit(token)
		if not unit then return nil end
		if Hidden(unit) then return sim.secret("string") end
		if unit.surname then return unit.name, unit.surname end -- this game : first name and surname, as two values
		return unit.name
	end
	env.UnitExists = function(token) return Unit(token) ~= nil end
	env.UnitIsPlayer = function(token) local unit = Unit(token) return unit ~= nil and unit.player ~= false end
	env.UnitCanAttack = function(_, token) local unit = Unit(token) return unit ~= nil and unit.hostile == true end
	env.UnitFactionGroup = function(token) local unit = Unit(token) return unit and (unit.faction or "Alliance") end
	env.UnitClass = function(token)
		local unit = Unit(token)
		if not unit then return nil end
		if Hidden(unit) then return sim.secret("string"), sim.secret("string"), sim.secret("number") end
		return unit.class and (unit.class:sub(1, 1) .. unit.class:sub(2):lower()) or nil, unit.class, 1
	end
	env.UnitLevel = function(token) local unit = Unit(token) return unit and (unit.level or 60) or 0 end
	-- as the game's : the race's name, its file name and its number (0.33.0 ; unit.race the name, unit.raceID for
	-- the two Skyborne races, 95 Alliance and 96 Horde)
	local RACES = { Human = { "Human", 1 }, Orc = { "Orc", 2 }, Dwarf = { "Dwarf", 3 }, ["Night Elf"] = { "NightElf", 4 },
		Undead = { "Scourge", 5 }, Tauren = { "Tauren", 6 }, Gnome = { "Gnome", 7 }, Troll = { "Troll", 8 }, Skyborne = { "Skyborne", 95 } }
	env.UnitRace = function(token)
		local unit = Unit(token)
		if not (unit and unit.race) then return nil end
		local known = RACES[unit.race] or { unit.race, 0 }
		return unit.race, known[1], unit.raceID or known[2]
	end
	env.UnitIsUnit = function(a, b)
		local ua, ub = Unit(a), Unit(b)
		if client.hideComparisons then return sim.secret("boolean") end
		return ua ~= nil and ua == ub
	end
	env.UnitIsDeadOrGhost = function(token) return token == "player" and (client.dead or client.ghost) or false end
	env.UnitIsGhost = function(token) return token == "player" and client.ghost or false end
	env.UnitIsFeignDeath = function() return client.feign == true end
	env.UnitPosition = function(token)
		if token ~= "player" or client.instance then return nil end
		local map = sim.maps[client.map]
		if not map then return nil end
		return map.top - client.y * map.height, map.left - client.x * map.width, 0, map.continent
	end
	env.InCombatLockdown = function() return client.combat == true end
	env.IsInInstance = function() return client.instance == true, client.instance and "party" or "none" end
	env.GetSubZoneText = function() return client.place or "" end
	env.GetMinimapZoneText = function() return client.place or "" end

	-- the guild
	env.IsInGuild = function() return client.guild ~= nil end
	env.GetGuildInfo = function() if client.guild and not client.guildLate then return client.guild, "Member", 3 end end
	env.GetGuildRosterMOTD = function() return client.motd or "" end
	env.GetNumGuildMembers = function() return client.rosterLoaded and #client:roster() or 0 end
	env.GetGuildRosterInfo = function(index) local row = client:roster()[index] if row then return unpack(row, 1, 11) end end
	env.C_GuildInfo = { GuildRoster = function()
		client.rosterAsked = (client.rosterAsked or 0) + 1
		sim.after(0.2, function()
			if client.session ~= env then return end
			client.rosterLoaded, client.guildLate = true, nil -- the roster's arrival is when the game knows the guild
			client:fire("GUILD_ROSTER_UPDATE", false)
		end)
	end }
	env.GetProfessions = function() return 1, 2 end
	env.GetProfessionInfo = function(index)
		local prof = (client.professions or {})[index]
		if prof then return prof.name, 0, prof.skill, prof.max, 0, 0, prof.line end
	end

	-- guild messages
	env.C_ChatInfo = {
		RegisterAddonMessagePrefix = function(prefix)
			if client.refusePrefix then return 3 end
			local had = client.prefixes[prefix]
			client.prefixes[prefix] = true
			return had and 1 or 0
		end,
		InChatMessagingLockdown = function() return client.lockdown == true end,
		-- an ordinary realm : addons' chat lines are restricted, always (a tournament realm allows them). This says
		-- nothing of addon messages.
		AreOutgoingAddonChatMessagesRestricted = function() return client.tournament ~= true end,
		SendAddonMessage = function(prefix, text, channel, target)
			assert(not IsSecret(prefix) and not IsSecret(text), "SendAddonMessage: secret values are not allowed")
			assert(rawtype(prefix) == "string" and rawtype(text) == "string", "SendAddonMessage: text expected")
			client.sendTries = (client.sendTries or 0) + 1
			if #text > 255 or text:find("%z") then return 2 end
			if channel ~= "GUILD" then return 4 end
			if not client.guild then return 10 end
			if client.lockdown or client.resultLockdown then return 11 end
			-- the game's own limit : ten at once, then one a second
			local bucket = client.bucket
			bucket.tokens = math.min(10, bucket.tokens + (sim.uptime - bucket.at))
			bucket.at = sim.uptime
			if bucket.tokens < 1 then return 3 end
			bucket.tokens = bucket.tokens - 1
			sim.log[#sim.log + 1] = { from = client, text = text, at = sim.uptime }
			client.sent[#client.sent + 1] = { text = text, at = sim.uptime }
			if not client.swallowed then
				sim.bus[#sim.bus + 1] = { from = client, guild = client.guild, prefix = prefix, text = text, sender = client.wire }
			end
			return 0
		end,
	}

	-- the map
	local function Vector(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
	env.CreateVector2D = Vector
	env.UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { uiMapID = map, position = Vector(x, y) } end }
	env.C_Map = {
		GetBestMapForUnit = function(token) if token == "player" and not client.instance then return client.map end end,
		GetPlayerMapPosition = function(map, token)
			if token ~= "player" or client.instance or map ~= client.map then return nil end
			if client.hidePosition then return Vector(sim.secret("number"), sim.secret("number")) end
			return Vector(client.x, client.y)
		end,
		GetMapInfo = function(map) local info = sim.maps[map] if info then return { mapID = map, name = info.name } end end,
		GetMapWorldSize = function(map) local info = sim.maps[map] if info and not client.noWorld then return info.width * (client.widthLie or 1), info.height end end,
		GetWorldPosFromMapPos = function(map, position)
			local info = sim.maps[map]
			if not info or client.noWorld then return nil end
			local x, y = position:GetXY()
			return info.continent, Vector(info.top - y * info.height, info.left - x * info.width)
		end,
		GetMapPosFromWorldPos = function(continent, position, map)
			local info = sim.maps[map]
			if not info or info.continent ~= continent then return nil end
			local wx, wy = position:GetXY()
			return map, Vector((info.left - wy) / info.width, (info.top - wx) / info.height)
		end,
		CanSetUserWaypointOnMap = function(map) return sim.maps[map] ~= nil and not client.noWaypoints end,
		SetUserWaypoint = function(point)
			assert(rawtype(point) == "table" and point.uiMapID and point.position, "SetUserWaypoint: a map point expected")
			if client.noWaypoints then return false end
			local x, y = point.position:GetXY()
			client.waypoint = { uiMapID = point.uiMapID, position = Vector(x, y) }
			client.waypointSets = (client.waypointSets or 0) + 1
			return true
		end,
		GetUserWaypoint = function() return client.waypoint end,
		HasUserWaypoint = function() return client.waypoint ~= nil end,
		ClearUserWaypoint = function() client.waypoint = nil end,
		GetUserWaypointHyperlink = function()
			local point = client.waypoint
			if not point then return nil end
			return string.format("|cffffff00|Hworldmap:%d:%d:%d|h[|A:Waypoint-MapPin-ChatIcon:13:13:0:0|a Map Pin Location]|h|r",
				point.uiMapID, math.floor(point.position.x * 10000 + 0.5), math.floor(point.position.y * 10000 + 0.5))
		end,
	}
	env.C_SuperTrack = {
		SetSuperTrackedUserWaypoint = function(flag) client.superTracked = flag end,
		IsSuperTrackingUserWaypoint = function() return client.superTracked == true end,
	}
	local world = New(client, "Frame", "WorldMapFrame")
	world._shown = false
	local canvas = New(client, "Frame", nil, world)
	canvas._width, canvas._height = 1000, 667
	rawset(world, "GetCanvas", function() return canvas end)
	rawset(world, "GetMapID", function() return client.viewedMap end)
	rawset(world, "SetMapID", function(self, map)
		client.viewedMap = map
		self:OnMapChanged()
	end)
	rawset(world, "GetCanvasScale", function() return client.canvasScale or 1 end)
	rawset(world, "OnMapChanged", function() end)
	rawset(world, "OnCanvasScaleChanged", function() end)
	client.worldMap, client.canvas = world, canvas
	-- The game refuses to show a panel for addon code during a fight (and says "interface action failed").
	-- Its own code, which runs when the player clicks a map-pin link in chat, is not refused.
	function client.openMapByGame(map)
		world:Show()
		if map then world:SetMapID(map) end
	end
	env.OpenWorldMap = function(map)
		if client.combat then
			client.blocked = (client.blocked or 0) + 1
			return
		end
		client.openMapByGame(map)
	end

	-- chat box
	local box = { shown = false, text = "" }
	function box:SetTellTarget(name) self.target = name end
	function box:SetChatType(kind) self.kind = kind end
	function box:UpdateHeader() end
	function box:SetText(text) self.text = text end
	function box:GetText() return self.text end
	function box:IsShown() return self.shown end
	function box:SetCursorPosition() end
	client.chatBox = box
	env.ChatFrameUtil = {
		ChooseBoxForSend = function() return box end,
		GetActiveWindow = function() return box.shown and box or nil end,
		OpenChat = function(text)
			if client.noChatBox then return end
			box.shown, box.text = true, text or ""
		end,
		-- as the game's : into the chat line that is open ; nothing (false) when none is (0.33.0)
		InsertLink = function(text)
			if not box.shown then return false end
			box.text = box.text .. text
			return true
		end,
	}

	-- items, spells, the death recap
	env.C_Item = {
		GetItemNameByID = function(id) if not client.itemsUnloaded then return sim.items[id] end end,
		RequestLoadItemDataByID = function(id) client.itemRequests = (client.itemRequests or 0) + 1 end,
		-- the name and the game's own link, once the client has the item ; nothing before. By number, by item string
		-- ("item:2840:0:...", whose numbers the link keeps) or by link, as the game's
		GetItemInfo = function(id)
			local body = type(id) == "string" and (id:match("|H(item:[%-%d:]+)|h") or id:match("^(item:[%-%d:]+)$")) or nil
			local number = body and tonumber(body:match("^item:(%d+)")) or tonumber(id)
			local name = number and not client.itemsUnloaded and not (client.unloaded and client.unloaded[number]) and sim.items[number]
			if not name then return nil end
			local rest = body and body:match("^item:%d+(:.*)$") or "::::::::60:::::::::"
			return name, "|cnIQ2:|Hitem:" .. number .. rest .. "|h[" .. name .. "]|h|r"
		end,
	}
	-- a click on a link in the game's chat : client.itemRef = { link, text, button }
	env.SetItemRef = function(link, text, button) client.itemRef = { link, text, button } end
	env.C_Spell = {
		GetSpellName = function(id) return sim.spells[id] end,
		GetSpellLink = function(id)
			local name = sim.spells[id]
			return name and ("|cff71d5ff|Hspell:" .. id .. ":0|h[" .. name .. "]|h|r") or nil
		end,
		IsSpellHarmful = function(id) return sim.harmful[id] == true end,
	}
	env.C_DeathRecap = {
		HasRecapEvents = function() return client.recap ~= nil end,
		GetRecapEvents = function() return client.recap end,
	}

	-- the profession book
	local function Book() return client.book and client.book.open and client.book or nil end
	env.C_TradeSkillUI = {
		IsTradeSkillLinked = function() return client.book ~= nil and client.book.linked == true end,
		IsTradeSkillGuild = function() return false end,
		IsTradeSkillGuildMember = function() return false end,
		IsNPCCrafting = function() return false end,
		IsTradeSkillReady = function() return Book() ~= nil and client.book.loading ~= true end,
		GetBaseProfessionInfo = function()
			local book = Book()
			if not book then return { professionID = 0, professionName = "" } end
			return { professionID = book.id, professionName = book.name, skillLevel = book.skill, maxSkillLevel = book.max }
		end,
		GetFilteredRecipeIDs = function()
			local book = Book()
			if not book then return {} end
			local ids = {}
			for id, recipe in pairs(book.listOverride or book.recipes) do
				if not book.filter or book.filter(id, recipe) then ids[#ids + 1] = id end
			end
			table.sort(ids)
			return ids
		end,
		GetRecipeInfo = function(id)
			local book = Book()
			local recipe = book and (book.listOverride or book.recipes)[id]
			if recipe then return { recipeID = id, name = recipe.name, learned = recipe.learned ~= false } end
		end,
		GetRecipeSchematic = function(id)
			local book = Book()
			local recipe = book and (book.listOverride or book.recipes)[id]
			if not recipe and sim.outputs and sim.outputs[id] then
				-- a recipe not in the open book : the game still says what it makes (sim.outputs)
				return { recipeID = id, outputItemID = sim.outputs[id], quantityMin = 1, quantityMax = 1, reagentSlotSchematics = {} }
			end
			if not recipe then return nil end
			local slots = {}
			for _, mat in ipairs(recipe.mats or {}) do slots[#slots + 1] = { reagents = { { itemID = mat[1] } }, quantityRequired = mat[2] } end
			return { recipeID = id, outputItemID = recipe.out, quantityMin = recipe.yield or 1, quantityMax = recipe.yield or 1, reagentSlotSchematics = slots }
		end,
		GetTradeSkillLineForRecipe = function(id)
			local book = Book()
			local recipe = book and (book.listOverride or book.recipes)[id]
			if recipe then return recipe.line or book.id, book.name, nil end
		end,
	}
	if not client.noAllRecipes then
		env.C_TradeSkillUI.GetAllRecipeIDs = function()
			local book = Book()
			if not book then return {} end
			local ids = {}
			for id in pairs(book.listOverride or book.recipes) do ids[#ids + 1] = id end
			table.sort(ids)
			return ids
		end
	end
end

sim.Vector = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end

local function Boot(client)
	local saved = client.saved or {}
	client.widgets, client.chat, client.sounds, client.errors, client.callbacks, client.prefixes, client.units = {}, {}, {}, {}, {}, {}, client.units or {}
	client.sent, client.bucket, client.focus = {}, { tokens = 10, at = sim.uptime }, nil
	BuildEnv(client)
	for _, extend in ipairs(sim.extenders) do extend(client, client.env) end
	client.session = client.env
	client.env.DawnwatchDB, client.env.DawnwatchCharDB = Copy(saved.DawnwatchDB), Copy(saved.DawnwatchCharDB)
	client.ns = {}
	client.baseline = {} -- the globals that were there before the addon loaded
	for key in pairs(client.env) do client.baseline[key] = true end
	client.dataLoaded = false
	for at = 1, #sim.files, 2 do
		-- a file the game did not have when it was started is not loaded, whatever the list of files says ; the
		-- load-on-demand addon Dawnwatch_Data's files wait for C_AddOns.LoadAddOn (0.31.0)
		if not (client.without and client.without[sim.files[at]]) and not sim.files[at]:find("^Dawnwatch_Data\\") then
			local chunk = assert(loadstring(sim.files[at + 1], "@" .. sim.files[at]))
			setfenv(chunk, client.env)
			chunk("Dawnwatch", client.ns)
		end
	end
	client.online = true
	client:fire("ADDON_LOADED", "Dawnwatch", false)
	client:fire("PLAYER_LOGIN")
	client:fire("PLAYER_ENTERING_WORLD", not client.reloaded, client.reloaded == true)
	if client.guild and not client.guildLate then client:fire("GUILD_ROSTER_UPDATE", false) end
end

-- A guildmate at the keyboard. options : guild, class, level, map, x, y, unitName (what the client calls the
-- player, when it differs from the name the realm sends), realm (tacked onto the sender's name), saved
function sim.client(name, options)
	options = options or {}
	local client = setmetatable({ name = name, wire = options.realm and (name .. "-" .. options.realm) or name,
		guild = options.guild, class = options.class or "WARRIOR", level = options.level or 40,
		map = options.map or 1434, x = options.x or 0.5, y = options.y or 0.5, rosterLoaded = options.rosterLoaded ~= false,
		refuse = options.refuse or {}, saved = options.saved, noAllRecipes = options.noAllRecipes, skew = options.skew,
		guildLate = options.guildLate }, Client)
	client.me = { name = options.unitName or name, surname = options.surname, class = client.class, level = client.level, faction = "Alliance" }
	sim.clients[#sim.clients + 1] = client
	Boot(client)
	return client
end

-- /reload : the saved data goes through a file (nothing but plain data survives), everything else starts over.
function Client:reload()
	self.saved = { DawnwatchDB = self.env.DawnwatchDB, DawnwatchCharDB = self.env.DawnwatchCharDB }
	self.reloaded = true
	Boot(self)
end

function Client:logout()
	self.saved = { DawnwatchDB = self.env.DawnwatchDB, DawnwatchCharDB = self.env.DawnwatchCharDB }
	self.online, self.session = false, nil
	for _, other in ipairs(sim.clients) do
		if other ~= self and other.online and other.guild == self.guild then other:fire("GUILD_ROSTER_UPDATE", false) end
	end
end

function Client:login()
	self.reloaded = false
	Boot(self)
	for _, other in ipairs(sim.clients) do
		if other ~= self and other.online and other.guild == self.guild then other:fire("GUILD_ROSTER_UPDATE", false) end
	end
end

function Client:slash(text)
	local command, rest = text:match("^(/%S+)%s*(.*)$")
	for key, handler in pairs(self.env.SlashCmdList) do
		local index = 1
		while self.env["SLASH_" .. key .. index] do
			if self.env["SLASH_" .. key .. index] == command then
				local result = handler(rest or "")
				sim.layout(self)
				return result
			end
			index = index + 1
		end
	end
	error("no such slash command : " .. tostring(command))
end

function Client:moveTo(map, x, y, place)
	self.map, self.x, self.y, self.place = map, x, y, place or self.place
end

function Client:die()
	self.dead = true
	self:fire("PLAYER_DEAD")
end

function Client:release(x, y)
	self.dead, self.ghost = false, true
	self.x, self.y = x or 0.9, y or 0.1 -- the graveyard
end

function Client:revive()
	self.dead, self.ghost = false, false
	self:fire("PLAYER_UNGHOST")
end

-- Put a unit behind a token ("target", "mouseover", "nameplate3") and tell the addon.
function Client:unit(token, unit)
	self.units[token] = unit
	if unit and unit.aims then self.units[token .. "target"] = self.me end
	if token == "target" then self:fire("PLAYER_TARGET_CHANGED")
	elseif token == "mouseover" then self:fire("UPDATE_MOUSEOVER_UNIT")
	elseif token == "focus" then self:fire("PLAYER_FOCUS_CHANGED")
	elseif unit then self:fire("NAME_PLATE_UNIT_ADDED", token) end
end

-- A message arriving on the guild channel as if `sender` had sent it.
function Client:hear(sender, text)
	self:fire("CHAT_MSG_ADDON", "Dawnwatch", text, "GUILD", sender, "", 0, 0, "", 0)
end

local function Label(widget)
	local says = rawget(widget, "dwSays")
	if rawtype(says) == "string" and says ~= "" then return says end
	if widget._text and widget._text ~= "" then return widget._text end
	for _, other in ipairs(widget._client.widgets) do
		if other._parent == widget and other._kind == "FontString" and other._text and other._text ~= "" then return other._text end
	end
	return nil
end

-- The visible, enabled button with that label (the first, when several carry it).
function Client:button(label)
	for _, widget in ipairs(self.widgets) do
		if widget._kind == "Button" and Visible(widget) and Label(widget) == label then return widget end
	end
	return nil
end

function Client:click(label)
	local button = self:button(label)
	if not button then error("no visible button \"" .. label .. "\"", 2) end
	if not button._enabled then error("the button \"" .. label .. "\" is disabled", 2) end
	-- the mouse lands on what lies on top : a visible button laid over this one (SetAllPoints, a higher level), such
	-- as the game's secure button over one of Dawnwatch's (0.40.2, UI\GameButton.lua Overlay), takes the click
	for _, widget in ipairs(self.widgets) do
		local all = widget ~= button and widget._kind == "Button" and widget._points and widget._points.ALL
		if all and all[1] == button and Visible(widget) and widget._enabled and (widget._level or 1) > (button._level or 1) then
			button = widget
			break
		end
	end
	button:Click()
	sim.layout(self)
end

-- Drag a window's grip (Kit.Grip, window.dwGrip) until the window is that size, as the client would : within the
-- bounds the window was given.
function Client:resize(window, width, height)
	local grip = rawget(window, "dwGrip")
	if not grip then error("that window has no grip", 2) end
	grip._scripts.OnMouseDown(grip, "LeftButton")
	if not window._sizing then error("the grip did not start sizing the window", 2) end
	local bounds = window._bounds or {}
	width = math.max(bounds[1] or 0, math.min(bounds[3] or width, width))
	height = math.max(bounds[2] or 0, math.min(bounds[4] or height, height))
	window:SetSize(width, height)
	sim.layout(self)
	grip._scripts.OnMouseUp(grip, "LeftButton")
	sim.layout(self)
end

-- The screen is another size now (another resolution or UI scale), as the client tells it.
function Client:screen(width, height)
	self.env.UIParent._width, self.env.UIParent._height = width, height
	self._dirty = true
	self:fire("DISPLAY_SIZE_CHANGED")
	sim.layout(self)
end

-- Put the mouse over every visible button and box, one after the other, and take it away again : every
-- tooltip the addon has is drawn once. Returns how many showed a tooltip.
function Client:hoverAll()
	local shown, tooltip = 0, self.env.GameTooltip
	for index = 1, #self.widgets do
		local widget = self.widgets[index]
		if (widget._kind == "Button" or widget._kind == "EditBox" or widget._kind == "Frame") and Visible(widget) and widget._scripts.OnEnter then
			tooltip._shown, tooltip._lines = false, nil
			widget._scripts.OnEnter(widget)
			if tooltip._shown and tooltip._lines and #tooltip._lines > 0 then shown = shown + 1 end
			if widget._scripts.OnLeave then widget._scripts.OnLeave(widget) end
		end
	end
	return shown
end

-- Put the mouse over one widget (or the visible button with that label) and take it away : the tooltip's lines
-- as it showed them, or nil when none showed.
function Client:hover(target)
	local widget = target
	if rawtype(target) == "string" then widget = self:button(target) end
	if not widget then error("nothing to point at: " .. tostring(target), 2) end
	local tooltip = self.env.GameTooltip
	tooltip._shown, tooltip._lines = false, nil
	if widget._scripts.OnEnter then widget._scripts.OnEnter(widget) end
	local lines = tooltip._shown and tooltip._lines or nil
	if widget._scripts.OnLeave then widget._scripts.OnLeave(widget) end
	return lines
end

-- The frame that takes the mouse at a point of the screen (UIParent's units, from its bottom left), as the client
-- chooses it : of the frames shown that take the mouse (MOUSE_SCRIPTS) and hold the point, the one drawn on top.
-- On top : the higher strata, then the higher frame level (a frame's level is its parent's and one more, unless
-- set), then the frame made last. nil when no frame takes it there.
local STRATA_RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local function Layer(widget)
	local chain = {}
	while widget do
		chain[#chain + 1] = widget
		widget = widget._parent
	end
	local strata, level = "MEDIUM", 0
	for index = #chain, 1, -1 do
		strata = chain[index]._strata or strata
		level = chain[index]._level or (level + 1)
	end
	return STRATA_RANK[strata] or 3, level
end
function Client:at(x, y)
	local best, bestStrata, bestLevel
	for _, widget in ipairs(self.widgets) do
		local kind = widget._kind
		-- a model takes the mouse as a frame does, when it asks for it (the Gear page's and the Gear Guide's 3D models)
		if (kind == "Frame" or kind == "Button" or kind == "EditBox" or kind == "ModelScene" or kind == "DressUpModel") and widget._mouse and Visible(widget) then
			local rect = Rect(widget)
			if x >= rect[1] and x < rect[3] and y > rect[2] and y <= rect[4] then
				local strata, level = Layer(widget)
				if not best or strata > bestStrata or (strata == bestStrata and level >= bestLevel) then
					best, bestStrata, bestLevel = widget, strata, level
				end
			end
		end
	end
	return best
end

-- Put the mouse at a point of a widget (its middle, or dx, dy from it in UIParent's units) and take it away : the
-- frame that took the mouse there, and the tooltip's lines as it showed them (nil when none showed).
function Client:pointAt(widget, dx, dy)
	local rect = Rect(widget)
	local taker = self:at((rect[1] + rect[3]) / 2 + (dx or 0), (rect[2] + rect[4]) / 2 + (dy or 0))
	if not taker then return nil, nil end
	return taker, self:hover(taker)
end

function Client:wheel(widget, delta)
	local handler = widget._scripts.OnMouseWheel
	if not handler then error("that widget does not take the mouse wheel", 2) end
	handler(widget, delta)
end

function Client:drag(widget)
	if not widget._scripts.OnDragStart then error("that widget cannot be dragged", 2) end
	widget._scripts.OnDragStart(widget, "LeftButton")
	widget._scripts.OnDragStop(widget)
end

-- Press Enter in a box.
function Client:enter(tag)
	local box = self:box(tag)
	if not box then error("no visible box \"" .. tag .. "\"", 2) end
	box._scripts.OnEnterPressed(box)
end

-- The box to type into that the addon tagged with that name.
function Client:box(tag)
	for _, widget in ipairs(self.widgets) do
		if widget._kind == "EditBox" and rawget(widget, "dwTag") == tag and Visible(widget) then return widget end
	end
	return nil
end

function Client:type(tag, text)
	local box = self:box(tag)
	if not box then error("no visible box \"" .. tag .. "\"", 2) end
	self.typing = true
	box:SetText(text)
	self.typing = false
end

-- A text as it reads on screen : icons, links and colours written into it left out.
local function Shown(text)
	text = text:gsub("%s?|T.-|t%s?", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
	return text
end

-- Is that text on screen (in any visible text of the addon's windows) ?
function Client:sees(text)
	for _, widget in ipairs(self.widgets) do
		if (widget._kind == "FontString" or widget._kind == "EditBox") and widget._text and Visible(widget)
			and (widget._text:find(text, 1, true) or (widget._text:find("|", 1, true) and Shown(widget._text):find(text, 1, true))) then return true end
	end
	return false
end

function Client:said(text)
	for _, line in ipairs(self.chat) do
		if line:find(text, 1, true) then return true end
	end
	return false
end

-- Click a link printed in chat : Client:link("addon:Dawnwatch:map:1")
function Client:link(link)
	local kind = link:match("^(%a+):")
	if kind == "addon" then
		self.env.EventRegistry:TriggerEvent("SetItemRef", link, "", "LeftButton", nil)
	elseif kind == "worldmap" then
		local map, x, y = link:match("^worldmap:(%d+):(%d+):(%d+)")
		self.env.C_Map.SetUserWaypoint(self.env.UiMapPoint.CreateFromCoordinates(tonumber(map), tonumber(x) / 10000, tonumber(y) / 10000))
		self.openMapByGame(tonumber(map))
	end
end

-- Maps of the mock world. Positions in yards : `left` and `top` are the world coordinates of the map's
-- top-left corner, as the client's conversion gives them (first value grows north, second grows west).
sim.maps[1434] = { name = "Stranglethorn Vale", continent = 0, left = 2000, top = -9000, width = 6380, height = 4254 }
sim.maps[1431] = { name = "Duskwood", continent = 0, left = 800, top = -10000, width = 2700, height = 1800 }
sim.maps[1445] = { name = "Dustwallow Marsh", continent = 1, left = -1000, top = -2000, width = 5250, height = 3500 }
sim.maps[1415] = { name = "Eastern Kingdoms", continent = 0, left = 18000, top = 11000, width = 40000, height = 27000 }

return sim

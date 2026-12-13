-- Dawnwatch: names in their class colour, for the pages that list guildmates (0.18.0 ; what the raid pages shared
-- before 0.31.0, when the raid tools went : the rest of it lives on in attic\dawnwatch-0.30-raid-tools).
local ADDON, ns = ...

local U, Compat = ns.Util, ns.Compat

local RaidUI = {}
ns.RaidUI = RaidUI

-- A guildmate's name in their class's colour (a name the roster does not know stays as it is).
function RaidUI.Name(name, class)
	if not class then
		local member = ns.Roster.Get(name)
		class = member and member.class
	end
	return U.ClassText(class, name)
end

-- "Wed 24 Dec, 20:00"
function RaidUI.When(at)
	return (Compat.DateText("%a %d %b, %H:%M", at) or "?")
end

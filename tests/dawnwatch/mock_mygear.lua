-- The mock's part for 0.41.0, My Gear :
--   client.bagLinks = { [bag] = { [slot] = "12345:0:0:0:0:0:0" } }    what the bags hold, slot by slot (C_Container ;
--                                                                        bags 0 to 4)
--   client.bankLinks = { [bag] = { [slot] = "..." } }                    the bank's (bag -1, and 5 to 11)
--   client.quests = { { id, title, choices = { item, ... }, rewards = { item, ... } } }   the quest log (C_QuestLog)
--   sim.itemFacts[id] = { quality, item level, required level }          what C_Item.GetItemInfo says beyond the name
--   sim.itemKinds[id] = { equip location, class, subclass }              (mock_auto.lua) ; now by link too
local sim = ...

sim.itemFacts = sim.itemFacts or {}

sim.extend(function(client, env)
	local function Link(body)
		local id = tonumber(body:match("^(%d+)"))
		return "|cff1eff00|Hitem:" .. body .. "::::|h[" .. tostring(sim.items[id] or "item") .. "]|h|r"
	end
	local function Bag(bag)
		if bag == -1 or bag > 4 then return client.bankLinks and client.bankLinks[bag] end
		return client.bagLinks and client.bagLinks[bag]
	end
	env.C_Container = env.C_Container or {}
	env.C_Container.GetContainerNumSlots = function(bag)
		local contents = Bag(bag)
		if not contents then return bag == 0 and 16 or 0 end
		local most = 16
		for slot in pairs(contents) do if slot > most then most = slot end end
		return most
	end
	env.C_Container.GetContainerItemLink = function(bag, slot)
		local contents = Bag(bag)
		local body = contents and contents[slot]
		return body and Link(body) or nil
	end

	local function Quest(questID)
		for _, quest in ipairs(client.quests or {}) do
			if quest.id == questID then return quest end
		end
		return nil
	end
	env.C_QuestLog = env.C_QuestLog or {}
	env.C_QuestLog.GetNumQuestLogEntries = function()
		local count = #(client.quests or {})
		return count, count
	end
	env.C_QuestLog.GetInfo = function(index)
		local quest = client.quests and client.quests[index]
		if not quest then return nil end
		return { title = quest.title, questID = quest.id, isHeader = false, level = quest.level or 20 }
	end
	local function Count(field) return function(questID) local quest = Quest(questID) return quest and #(quest[field] or {}) or 0 end end
	local function Info(field)
		return function(at, questID)
			local quest = Quest(questID)
			local id = quest and quest[field] and quest[field][at]
			if not id then return nil end
			-- name, texture, count, quality, usable, item
			return sim.items[id] or "", 130000 + id, 1, 2, true, id
		end
	end
	env.GetNumQuestLogChoices, env.GetNumQuestLogRewards = Count("choices"), Count("rewards")
	env.GetQuestLogChoiceInfo, env.GetQuestLogRewardInfo = Info("choices"), Info("rewards")
	env.GetQuestLogItemLink = function(kind, at, questID)
		local quest = Quest(questID)
		local id = quest and quest[kind == "choice" and "choices" or "rewards"] and quest[kind == "choice" and "choices" or "rewards"][at]
		return id and Link(id .. ":0:0:0:0:0:0") or nil
	end

	-- by link as by number : the equip location, class and subclass the scenario gave
	local instant = env.C_Item.GetItemInfoInstant
	env.C_Item.GetItemInfoInstant = function(text)
		local linked = type(text) == "string" and tonumber(text:match("|Hitem:(%d+)"))
		if linked and sim.items[linked] then return instant(linked) end
		return instant(text)
	end
	-- the quality, item level and required level of an item, beyond its name and link
	local info = env.C_Item.GetItemInfo
	env.C_Item.GetItemInfo = function(id)
		local name, link = info(id)
		if not name then return nil end
		local facts = sim.itemFacts[tonumber(tostring(link):match("item:(%d+)"))] or {}
		return name, link, facts[1] or 2, facts[2] or 20, facts[3] or 15
	end
end)

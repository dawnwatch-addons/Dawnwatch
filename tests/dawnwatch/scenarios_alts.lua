-- Scenarios for 0.42.0, automatic alt linking (the user, 2026-12-19 : "automatic alt tracking/linking (if they have
-- dawnwatch and it is detected that they are an alt in the same guild)"). One account is one DawnwatchDB : a character
-- logs out, another of the same account logs in with that file. Joined to scenarios.lua by run.py. Every name is
-- invented.

-- The account's file goes from one character to the next : `from` logs out, `to` logs in (made the first time).
local function Switch(sim, from, to, name, options)
	from:logout()
	if to then
		to.saved = to.saved or {}
		to.saved.DawnwatchDB = from.saved.DawnwatchDB
		to:login()
	else
		options = options or {}
		options.guild = options.guild or GUILD
		options.saved = { DawnwatchDB = from.saved.DawnwatchDB }
		to = sim.client(name, options)
	end
	sim.advance(30)
	return to
end

local function Window(client)
	local window = client.env.DawnwatchAlts
	return window ~= nil and window:IsShown()
end

scenario("alts 0.42.0: the account's other character in the guild is found, asked about once, linked and unlinked", function(sim, check)
	local A, B = Guild(sim, 2)
	A.level, A.me.level = 60, 60
	A.ns.Store.Set("shareProfile", true)
	sim.advance(5)
	check(not Window(A), "a character alone on its account : nothing to ask")
	check(A.ns.Alts.IsMine("Song Sky") and not A.ns.Alts.IsMine("Brann Oakheart"), "the character itself is the account's own ; a guildmate is not")

	-- the same account, another character in the guild
	local alt = Switch(sim, A, nil, "Ash Sky", { class = "MAGE", level = 22 })
	alt.ns.Store.Set("shareProfile", true)
	local others = alt.ns.Alts.Others()
	check(#others == 1 and others[1].name == "Song Sky", "the account's other character in this guild is found", #others)
	check(alt.ns.Alts.IsMine("Song Sky") and alt.ns.Alts.IsMine("Ash Sky"), "both are the account's own")
	check(Window(alt) and alt:sees("Dawnwatch found more of your characters in " .. GUILD) and alt:sees("Song Sky"),
		"it asks by itself, naming the other character")
	check(alt.ns.Alts.Suggested() == "Song Sky", "the main suggested : the highest level (no time played known)")
	check(alt.ns.Store.Char().profile.main == nil, "nothing is linked before the player says yes")
	check(alt:sees("your account is never named"), "the window says what is told and what is not")
	alt.ns.Alts.SetPlayed(3600)
	check(alt.ns.Alts.Suggested() == "Ash Sky", "time played comes before level once it is known")
	alt.ns.Alts.SetPlayed(nil)

	-- yes, with the main suggested
	alt:click("Link")
	sim.advance(30)
	check(alt.ns.Store.Char().profile.main == "Song Sky" and alt:said("Linked: this character is an alt of Song Sky"),
		"linked : this character says it is an alt of the main")
	check(alt.ns.Roster.MainOf("Ash Sky") == "Song Sky", "its own roster shows it under the main")
	check(B.ns.Roster.MainOf("Ash Sky") == "Song Sky" and B.ns.Roster.AltsOf("Song Sky")[1] == "Ash Sky",
		"a guildmate hears it with the alt's profile : the alt under its main")
	check(alt:sees("Song Sky (this one)") == false and alt:sees("is the main"), "the window shows the link made")
	check(alt.ns.Alts.Describe():find("linked, main Song Sky", 1, true) ~= nil, "/dw diag tells the link", alt.ns.Alts.Describe())

	-- the main logs in again : nothing to ask, nothing claimed of itself
	alt:click("Close")
	A = Switch(sim, alt, A)
	check(not Window(A), "the main is not asked again")
	check(A.ns.Store.Char().profile.main == nil and A.ns.Alts.Linked(), "the main claims nothing, and knows it is linked")

	-- unlink from the main : the alt takes back what the link said on its next login
	A:slash("/dw alts")
	sim.advance(1)
	check(Window(A) and A:sees("Song Sky (this one) is the main"), "/dw alts shows the link")
	A:click("Unlink")
	sim.advance(1)
	check(not A.ns.Alts.Linked() and A:said("Unlinked"), "unlinked")
	alt = Switch(sim, A, alt)
	check(alt.ns.Store.Char().profile.main == nil, "the alt's claim the link had set is taken back")
	sim.advance(30)
	check(B.ns.Roster.MainOf("Ash Sky") == nil, "the guild hears it no longer")

	-- never : not asked again
	check(Window(alt) and alt:button("Never") ~= nil, "unlinked, it asks again")
	alt:click("Never")
	alt:reload()
	sim.advance(30)
	check(not Window(alt), "Never : not asked again")
	check(alt.ns.Store.Char().profile.main == nil, "and nothing claimed")
	alt:slash("/dw alts")
	sim.advance(1)
	check(Window(alt) and alt:button("Link") ~= nil, "/dw alts still links them")
end)

scenario("alts 0.42.0: a hand claim that differs is the player's to settle ; never in a fight ; never a prospect", function(sim, check)
	local A, B = Guild(sim, 2)
	local alt = Switch(sim, A, nil, "Ash Sky", { class = "MAGE", level = 22 })
	alt:click("Not Now")
	-- the alt already says by hand it is an alt of a guildmate
	alt.ns.Store.Char().profile.main = "Brann Oakheart"
	alt.ns.Roster.ProfileChanged()
	alt.ns.Alts.Link("Song Sky", { "Song Sky" })
	sim.advance(1)
	local clash = alt.ns.Alts.Conflict()
	check(clash and clash.hand == "Brann Oakheart" and clash.link == "Song Sky", "a hand claim that differs is kept, and named as a clash")
	check(alt.ns.Store.Char().profile.main == "Brann Oakheart", "the link does not overwrite it")
	alt:slash("/dw alts")
	sim.advance(1)
	check(alt:sees("Which stands?") and alt:button("The Link") ~= nil and alt:button("My Own Claim") ~= nil, "the window asks which stands")
	alt:click("The Link")
	sim.advance(1)
	check(alt.ns.Store.Char().profile.main == "Song Sky" and not alt.ns.Alts.Conflict(), "the link stands : the claim is the main")

	-- the same again, keeping the hand claim
	alt.ns.Store.Char().profile.main = "Brann Oakheart"
	alt.ns.Roster.ProfileChanged()
	check(alt.ns.Alts.Conflict() ~= nil, "a clash again")
	alt.ns.Alts.Resolve("hand")
	check(alt.ns.Store.Char().profile.main == "Brann Oakheart" and not alt.ns.Alts.Linked() and not alt.ns.Alts.Conflict(),
		"the own claim stands : this character leaves the link")

	-- in a fight : the question waits
	local fen = Switch(sim, alt, nil, "Fen Sky", { class = "ROGUE", level = 30 })
	fen:click("Not Now")
	fen.combat = true
	fen:reload()
	fen.combat = true
	sim.advance(40)
	check(not Window(fen), "no window in a fight")
	fen.combat = false
	sim.advance(15)
	check(Window(fen), "asked once the fight is over")

	-- the account's own characters are never prospects, guild or no guild
	local list = fen.ns.Store.AccountPart("characters")
	list["Wren Sky"] = { guild = nil, class = "HUNTER", level = 12, seen = fen.ns.Now() }
	check(fen.ns.Alts.IsMine("Wren Sky"), "a guildless character of the account is the account's own")
	check(#fen.ns.Alts.Others() == 2, "only those in this guild are offered for linking", #fen.ns.Alts.Others())
	check(fen.ns.Alts.Describe():find("characters known", 1, true) ~= nil, "/dw diag", fen.ns.Alts.Describe())
end)

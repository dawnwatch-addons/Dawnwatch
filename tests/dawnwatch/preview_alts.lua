-- Pictures for 0.42.0 : the window that asks about the account's other characters in the guild (Joss Fen's account
-- also holds Edda Stone and Finn Alder, as if they had logged in there before). Then the same linked.
local J = folk[10]
local list = J.ns.Store.AccountPart("characters")
list["Edda Stone"] = { guild = GUILD, class = "PALADIN", level = 46, seen = J.ns.Now() }
list["Finn Alder"] = { guild = GUILD, class = "HUNTER", level = 37, seen = J.ns.Now() }
J.ns.Fire("ALTS_ASK")
sim.advance(1)
shot("alts-ask", J, "DawnwatchAlts")
J.ns.Alts.Link("Edda Stone", { "Edda Stone", "Finn Alder" })
sim.advance(1)
shot("alts-linked", J, "DawnwatchAlts")
J.ns.Alts.Unlink()
list["Edda Stone"], list["Finn Alder"] = nil, nil
J.env.DawnwatchAlts:Hide()
sim.advance(1)

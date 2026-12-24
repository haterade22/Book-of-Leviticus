--[[mudlet
type: script
name: Tutorial Tools
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- The tutorial's lessons, chapter 6: everything that is not a fight. Form and markup: 037_Tutorial.lua. After a change
-- run `python tools/tutorial_pages.py`.

local function count(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

ataxiaTutorial.addChapter({
  key = "tools",
  title = "Tools and upkeep",
  blurb = "names and colours, windows, supplies, gear, travel, updates, when something breaks",
  lessons = {
    {
      id = "tools.names",
      title = "Who is who",
      text = {
        "The package keeps a book of players: city, class, level and your own notes. It colours their names in the game text "
          .. "by city, and your enemies in their own way. Stormhammer, the raid calls and the basher use the book too.",
        "It fills itself with the people you ask for. {qwp} asks for everybody who is online.",
      },
      steps = {
        { "qwp", "fill the book with everybody who is online. The first time takes a minute" },
        { "anss", "how many names, and the colours" },
      },
      cmds = {
        { "whois <name>", "one person, fresh from the game" },
        { "an noteadd <name> <text>", "your note on a person" },
        { "an noteshow <name>", "your notes; {an noteremove <name> <n>} deletes one" },
        { "an class <class>", "everybody you know of this class" },
        { "anhl <city> <colour>", "the colour of a city. Also: rogues, enemies" },
        { "an prio <city|enemies>", "which colour wins for an enemy with a city" },
      },
      check = {
        { "the book has names in it", function() return count(ataxiaNDB.players) > 0 end },
      },
    },
    {
      id = "tools.screen",
      title = "The windows",
      text = {
        "Chat, the map, the hunt and your limbs always have a window. The full set puts more round the game text: the room, "
          .. "your afflictions, the target, and the Why tab with the decisions. You can drag and resize each, and they keep "
          .. "their place.",
      },
      steps = {
        { "levi setup gui <on|off>", "the full set. Then close Mudlet and start it again: it is built at the start" },
      },
      cmds = {
        { "zshow", "the list of windows; with a name it opens that one again" },
        { "zfix <name>", "a window that you cannot find: back to its first place" },
        { "zgui", "build all of them again" },
        { "levi layout", "the places of the windows, kept for each screen size by itself; {levi layout save} stores them now" },
        { "levibars <on|off>", "the bars for health, mana, willpower, endurance and the cape; the first use builds them" },
        { "aconfig roomshorten <off|normal|notmanual>", "shorter room text while the basher is on" },
      },
    },
    {
      id = "tools.supplies",
      title = "Supplies",
      text = {
        "A fight that is lost for an empty vial is the worst one. Look before you go.",
      },
      cmds = {
        { "elist", "your elixirs and salves: sips left, by kind" },
        { "vlist", "the same for venoms" },
        { "levi setup sipping", "when the game sips health and mana, and eats moss" },
        { "stocklog", "what the stockings gave you, in December" },
        { "stocklog extras", "items you hold twice and need once, with their ids" },
        { "levi sceptre", "the gems for your Sceptre of Environments: what it has, and a click to put them in" },
        { "levi sceptre tradein", "the spare gems you hold, less a reserve of 12, for 2 bound credits each. {levi sceptre tradein go} sends it, and that is your one confirmation" },
        { "levi talismans", "what each talisman you have started still needs: pieces you hold, what you can combine, what is missing" },
        { "levi talismans want <keyword>", "put a talisman on your wanted list; it comes first in the report. {levi talismans unwant <keyword>} takes it off" },
        { "levi talismans wanted", "only the wanted list, and where each one stands" },
      },
    },
    {
      id = "tools.gear",
      title = "Gear",
      text = {
        "Three tools read what you own. Each asks the game about every item, so start them when you stand somewhere safe, and "
          .. "wait until they are done.",
        "{catalog scan} makes a list of your artefacts, talismans and special items. {gearaudit} reads your gear, gives each "
          .. "piece points and names the best one for each slot. {armour} changes the paragons in your armour by a profile "
          .. "with a name.",
      },
      warn = {
        "{gearaudit scrap go} destroys gear for good: all but the best piece of each set, slot and category. "
          .. "{gearaudit scrap go tagged} takes every piece with the game's junk tag too, also a best one. Look at the list that {gearaudit scrap} shows first. A tag of your own "
          .. "keeps a piece: GEAR TAG <id> keep.",
      },
      cmds = {
        { "catalog scan", "read everything; {catalog show} prints it" },
        { "gearaudit", "read your gear; {gearaudit bis} names the best for each slot" },
        { "gearaudit scrap", "show what you can scrap for ephemera, after a {gearaudit} in the same session. {gearaudit scrap go} does it" },
        { "gearaudit restore", "show the gear that you wear and what a restore costs. {gearaudit restore go} does it, with Armoursmithing" },
        { "gearaudit help", "its other commands" },
        { "armour scan", "which paragons you own" },
        { "armour help", "profiles, and the change before a hunt" },
        { "aconfig artefact scan", "the powers that the combat code counts with" },
      },
    },
    {
      id = "tools.cards",
      title = "Cards and talismans",
      text = {
        "The hunt can use some legend cards and talismans by itself. {bash cards} shows each rule, ON or OFF, and why one "
          .. "did not go. The jokers are ON at the start: a joker refills Icosse or Matic when that card is empty, in a "
          .. "clear room outside the tower and in the tower's own card round. A joker is drawn only after the game's LDECK LIST "
          .. "has shown it this session.",
        "The black diamond (cracked in an empty room of an area hunt; the hunt kills the elemental that comes) and the "
          .. "horn of the Hunt (on a boss or a mob of your danger list, only while GROUP says you lead) start OFF: turn "
          .. "them on with {bash cards diamond on} and {bash cards horn on} if you own them. The others start OFF too.",
        "The crumpled map is never used by itself: {lvmap newthera} unfurls it and touches the place.",
      },
      cmds = {
        { "bash cards", "the rules and their state" },
        { "bash cards diamond off", "a rule OFF; on turns it ON again" },
        { "bash cards horntype undead", "the denizen type of your target, for the horn" },
        { "bash cards matic on", "Matic also outside the tower (seasone, xylthus, covenant the same)" },
        { "lvmap newthera", "the crumpled map: unfurl, then touch the place" },
      },
    },
    {
      id = "tools.travel",
      title = "Travel",
      text = {
        "Walking is the mapper's work: {!goto <room or area>}, and {!mstop} to stop. Tell it once what you own, with its own "
          .. "settings ({!mconfig}): eagle wings, atavian wings, a dash. It takes the fast way then, and {sd} knows your wings.",
        "Earrings take you to a partner in one word. The package reads them and makes an alias for each: h and the first "
          .. "three letters of the name, so {!hara} goes to Arador. Two partners with the same three letters get none.",
      },
      cmds = {
        { "levi setup earrings auto", "find your earrings and make the aliases" },
        { "levi setup earrings", "the list, with the alias of each" },
        { "sd", "your wings" },
      },
    },
    {
      id = "tools.chatlog",
      title = "Chat records",
      text = {
        "Clan, party, city, guild and house chat are recorded to the chatlog folder in your Mudlet profile. "
          .. "Tells start OFF and says are never recorded. The files hold other players' words: keep them on this machine.",
        "{levi chatlog} shows the folder and today's line count in UTC. These records are leads for review; "
          .. "player advice stays advice until a game record supports it.",
      },
      cmds = {
        { "levi chatlog", "show the recording settings, folder and line count" },
        { "levi chatlog <on|off>", "start or stop chat recording" },
        { "levi chatlog tells <on|off>", "include or exclude private tells; says stay off" },
      },
    },
    {
      id = "tools.flag",
      title = "Report a problem",
      text = {
        "Something went wrong in a fight and you do not know why? Type {levi flag} and a short note. It saves one file in the "
          .. "wades/flags folder of your Mudlet profile: your note, the version, your room, health, class, afflictions and the "
          .. "last 200 lines of the game window. It sends nothing to the game.",
        "The flag is for reporting problems to the maintainer team of the package. It is not a setting and it changes "
          .. "nothing for you. A file that holds your game text stays on this machine until you send it to the team.",
      },
      cmds = {
        { "levi flag <note>", "save a problem report with your note" },
        { "levi flag", "the same, with no note" },
      },
    },
    {
      id = "tools.share",
      title = "Share your wade data",
      text = {
        "Your wades can make LEVI better for your class: we have records of few classes. Type {levi share}. It writes one file with your "
          .. "wade records and shows three links: read it, open its folder, open the page where you can send it.",
        "Nothing is sent by itself. In the file: all your recorded wades, the newest 3 MB, with the time of each: class, race, level, stats, boons, "
          .. "damage, afflictions, defences, denizens, deaths, lives, rewards, what LEVI chose, and a random number that ties your files together. Not in it: your name, gold, chat and rooms. "
          .. "The page is public, so read the file first. Mudlet stands still for a few seconds while it is written.",
        "It works the other way too: the boon screen uses numbers that the LEVI team measured. LEVI reads the newest ones from its public GitHub "
          .. "page, at most once a day when Mudlet starts. That sends nothing about you; GitHub sees your internet address, as each web page does. "
          .. "{levi stats off} ends it.",
        "After a wade that ended at ripple 5 or deeper LEVI asks if it may learn from your wades. After a yes, each such wade ends with a link "
          .. "that writes the file. It asks three times at most, and a no is final.",
      },
      cmds = {
        { "levi share", "write the file and show the links; you send it by hand, if you want to" },
        { "levi share on", "write the file, and show a link for it after each wade; you still send it by hand" },
        { "levi stats", "whose numbers the boon screen uses, and of which day" },
        { "levi stats now", "look for newer numbers now" },
        { "levi stats off", "do not look for newer numbers ({levi stats on} starts it again)" },
        { "levi share off", "no link after a wade, no question, and the random number is forgotten" },
      },
    },
    {
      id = "tools.pillage",
      title = "Pillage a caravan",
      text = {
        "A caravan in your room can be pillaged. Type {pillage} once: it sends CARAVAN PILLAGE, waits for the game's answer, adds up what you take and pillages again, until the caravan is an empty husk.",
        "It stops by itself, and says why, when you leave the room, when a player attacks you, when you lose a lot of health fast, or when the game does not answer within 30 seconds. Caravans are open PK: watch the room.",
      },
      cmds = {
        { "pillage", "start the loop in a room with a caravan" },
        { "pillage stop", "stop it" },
        { "pillage status", "the takes of this run" },
        { "pillage fight off", "turn the attack and health guards off for this session (on again with pillage fight on)" },
      },
    },
    {
      id = "tools.update",
      title = "Updates and your settings",
      text = {
        "Nothing updates by itself. The newest package is on the public page (type {sysupdate} for the link): remove the old one in "
          .. "the Package Manager, install the new one, restart Mudlet once. An update replaces the code and nothing else: your settings, lists, profiles and the name book lie in your Mudlet profile, outside of the package.",
        "So never edit a script inside Book_of_Leviticus: the next update takes it away. Write your own aliases and triggers outside "
          .. "of that folder, in your profile. They can use everything that this tutorial shows, with {!expandAlias} in Lua.",
        "New things come several times a week. The tutorial tells you when a page has new commands; it marks them in the menu "
          .. "with a ! ({atut}).",
      },
      steps = {
        { "sysupdate", "the link to the newest package" },
        { "levi setup save", "write your settings now, before you close Mudlet by force" },
        { "atut remind <days>", "20 to 30 days between two reminders" },
      },
    },
    {
      id = "tools.broken",
      title = "When something is wrong",
      text = {
        "1. {why}. Most of \"it does nothing\" is a hold with a reason.",
        "2. {pp on} turns the curing on. {bash pause} holds the basher, and the same word lets it go on: its answer says "
          .. "which it did.",
        "3. {levi setup status} shows every setting. Look for a weapon that is \"not set\".",
        "4. {res} forgets what the package believes about your target. {reset prios} puts the order of your cures back.",
        "5. Close the profile and open it again. Your settings are loaded fresh.",
        "6. Still wrong? Open an issue on the GitHub page of the package. Say the version, your class, what you typed, and "
          .. "copy the lines from the game. A file of {fightlog} says more than a description.",
      },
      cmds = {
        { "levi setup status", "every setting on one page" },
        { "levi setup guide", "the reference: every command by part" },
      },
      check = {
        { "curing is on", function() return ataxia.settings.paused ~= true end },
      },
    },
  },
})

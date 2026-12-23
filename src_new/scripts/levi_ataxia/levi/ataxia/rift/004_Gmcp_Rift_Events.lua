--[[mudlet
type: script
name: Gmcp Rift Events
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Gmcp Related
- Rift
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

function outRift_addedItem()
  if gmcp.Char.Items.Add.location == "inv" then
    local herbName = returnHerbName(gmcp.Char.Items.Add.item.name)
		
    if herbName then
      local herbAmount = extractNumberFromString(gmcp.Char.Items.Add.item.name) or 1

      ataxia_countOutrift(herbName, herbAmount, "item")
      
      if ataxiaTemp.outriftTimer then killTimer(ataxiaTemp.outriftTimer) end
      ataxiaTemp.outriftTimer = tempTimer(2, [[ataxiaTemp.outriftTimer = nil]])
    end
  end
end
registerAnonymousEventHandler("gmcp.Char.Items.Add", "outRift_addedItem")

function outRift_removedItem()
  if gmcp.Char.Items.Remove.location == "inv" then
    local herbName = returnHerbName(gmcp.Char.Items.Remove.item.name)
    
    if herbName then
      local herbAmount = extractNumberFromString(gmcp.Char.Items.Remove.item.name) or 1
      -- Once for each item. Until v4.7.810 an item that had just come in was taken off twice, against a double count of
      -- the line and the item; that double count is gone (ataxia_countOutrift, 003).
      ataxiaTemp.outrifted[herbName] = ataxiaTemp.outrifted[herbName] - herbAmount
      if ataxiaTemp.outrifted[herbName] < 0 then
       ataxiaTemp.outrifted[herbName] = 0
      end
      if not ataxiaTemp.outriftTimer then ataxia_precacheQueue() end
    end
  end
end

registerAnonymousEventHandler("gmcp.Char.Items.Remove", "outRift_removedItem")

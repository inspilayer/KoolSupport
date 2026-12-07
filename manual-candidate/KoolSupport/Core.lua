-- KoolSupport Base API v1. This module never casts spells or controls another client.
KoolSupport = KoolSupport or {}
local KS = KoolSupport
KS.API_VERSION = 1
KS.VERSION = "1.2.0-rc.21"
KS.modules = KS.modules or {}
KS.moduleOrder = KS.moduleOrder or {}
KS.pages = KS.pages or {}
KS.pageOrder = KS.pageOrder or {}

local function database()
  KoolSupportDB = KoolSupportDB or {}
  KoolSupportDB.core = KoolSupportDB.core or {}
  KoolSupportDB.core.enabled = KoolSupportDB.core.enabled or {}
  return KoolSupportDB
end

function KS:GetDatabase()
  return database()
end

function KS:IsInCombat()
  return type(InCombatLockdown) == "function" and InCombatLockdown() or false
end

function KS:RegisterModule(def)
  assert(type(def) == "table" and type(def.id) == "string" and def.id:match("^[%w_]+$"), "invalid module id")
  assert(type(def.title) == "string" and def.title ~= "", "module title required")
  assert(not self.modules[def.id], "module already registered: " .. def.id)
  assert(def.apiVersion == self.API_VERSION, "incompatible KoolSupport API version")
  def.requires = def.requires or {}
  self.modules[def.id] = def
  self.moduleOrder[#self.moduleOrder + 1] = def.id
  return def
end

function KS:GetModule(id)
  return self.modules[id]
end

function KS:IsModuleEnabled(id, visited)
  local def = self.modules[id]
  if not def then return false, "Not installed" end
  visited = visited or {}
  if visited[id] then return false, "Circular module dependency" end
  visited[id] = true
  local selected = database().core.enabled[id]
  if selected == false or (selected == nil and def.defaultEnabled == false) then
    visited[id] = nil
    return false, "Disabled"
  end
  for _,dep in ipairs(def.requires) do
    local available, why = self:IsModuleEnabled(dep, visited)
    if not available then
      visited[id] = nil
      return false, "Requires " .. dep .. " (" .. (why or "unavailable") .. ")"
    end
  end
  visited[id] = nil
  return true
end

function KS:SetModuleEnabled(id, newValue)
  if self:IsInCombat() then return false, "Module settings cannot change in combat" end
  local def = self.modules[id]
  if not def then return false, "Module not installed" end
  if newValue then
    for _,dep in ipairs(def.requires) do
      local ok, why = self:IsModuleEnabled(dep)
      if not ok then return false, "Enable " .. dep .. " first: " .. (why or "not available") end
    end
  else
    for otherId, other in pairs(self.modules) do
      if otherId ~= id then
        local active = self:IsModuleEnabled(otherId)
        if active then
          for _,dep in ipairs(other.requires) do
            if dep == id then return false, "Disable " .. otherId .. " first" end
          end
        end
      end
    end
  end
  local wasEnabled = self:IsModuleEnabled(id)
  database().core.enabled[id] = not not newValue
  local isEnabled = self:IsModuleEnabled(id)
  if wasEnabled ~= isEnabled then
    local fn = isEnabled and def.onEnable or def.onDisable
    if type(fn) == "function" then pcall(fn, def, self) end
  end
  if type(self.RefreshUI) == "function" then self:RefreshUI() end
  return true
end

function KS:RegisterPage(page)
  assert(type(page) == "table" and type(page.id) == "string", "page id required")
  assert(type(page.title) == "string" and type(page.build) == "function", "page title/build required")
  assert(not self.pages[page.id], "page already registered: " .. page.id)
  if page.moduleId then assert(self.modules[page.moduleId], "page owner must register first") end
  self.pages[page.id] = page
  self.pageOrder[#self.pageOrder + 1] = page.id
end

function KS:CanOpenPage(id)
  local page = self.pages[id]
  if not page then return false end
  if not page.moduleId then return true end
  return self:IsModuleEnabled(page.moduleId)
end

-- Convenient ledger shortcut; only stages a note, never ignores a player.
SLASH_KSGUILTYFOREVER1="/gf"
SlashCmdList=SlashCmdList or {}
SlashCmdList.KSGUILTYFOREVER=function(raw)
 local verb,name=(raw or ""):match("^%s*(%S+)%s+(.+)%s*$")
 if verb and verb:lower()=="enemy" then
  name=name:match("^%s*(.-)%s*$")
  if KSGuiltyForever and KSGuiltyForever.PrepareEditor
    and KSGuiltyForever:PrepareEditor(name,"enemy") then
   KS:Open("guilty_forever")
   return
  end
  if print then print("Guilty Forever: enter a valid character name. Usage: /gf enemy CharacterName") end
  return
 end
 KS:Open("guilty_forever")
end

SLASH_KOOLSUPPORT1 = "/kool"
SlashCmdList = SlashCmdList or {}
SlashCmdList.KOOLSUPPORT = function(text)
  local page = (text or ""):lower():match("^%s*(.-)%s*$")
  if page == "" then page = "home" end
  if page == "attune" or page == "keys" then page = "attunements" end
  if page == "quest" or page == "quests" or page == "qc" then page = "quest_checker" end
  if page == "guilty" or page == "gf" or page == "ignore" then page = "guilty_forever" end
  -- Passive status: does NOT invoke a refresh (unlike /kool combo).
  if page == "combostatus" or page == "combostats" then
    if KSStealth and type(KSStealth.ComboHealthText)=="function" then
      print("KoolSupport "..KS.VERSION.."  "..KSStealth:ComboHealthText())
      if type(KSStealth.ComboDiagnosticText)=="function" then
        print("  "..KSStealth:ComboDiagnosticText())
      end
    else print("KoolSupport: combo status unavailable. This install may be missing the updated KS Stealth file; check that only one KoolSupport addon folder is installed, then /reload.") end
    return
  end
  if page == "combo" or page == "combodiag" then
    if KSStealth and KSStealth.UpdateAll and KSStealth.ComboDiagnosticText then
      KSStealth:UpdateAll()
      print("KoolSupport "..KS.VERSION.."  "..KSStealth:ComboDiagnosticText())
    else
      print("KoolSupport: combo diagnostics unavailable.")
    end
    return
  end
  if page == "dies" or page == "diecheck" then
    local A=KSAfflictions
    if not A or type(A.DiagnosticLine)~="function" then
      print("KoolSupport: KS Afflictions diagnostics are unavailable.")
      return
    end
    -- Read-only, explicitly requested. May be called in combat; any protected
    -- value is only passed to issecretvalue and never printed or compared.
    if type(A.RefreshAll)=="function" then pcall(A.RefreshAll,A) end
    print("KoolSupport "..KS.VERSION.."  KS Afflictions ("..
      A:Store().displayMode..")")
    print("  "..A:DiagnosticLine("target"))
    print("  "..A:DiagnosticLine("focus"))
    if C_NamePlate and type(C_NamePlate.GetNamePlates)=="function" and
        type(A.PlateUnit)=="function" then
      local ok,plates=pcall(C_NamePlate.GetNamePlates)
      if ok and type(plates)=="table" then
        local count=0
        for _,plate in ipairs(plates) do
          local token=A:PlateUnit(plate)
          if token then
            count=count+1
            print("  Visible plate "..count..": "..A:DiagnosticLine(token))
            if count>=2 then break end
          end
        end
      end
    end
    print("  0 tracked DoTs can mean a spell has not ticked yet or the tracker could not confirm it.")
    return
  end
  if page == "builder" or page == "macros" then page = "macro_workshop" end
  if page == "suite" then page = "macro_suite" end
  if page == "spellbook" then page = "full_spellbook" end
  if page == "support" or page == "setup" then page = "support_session" end
  KS:Open(page)
end

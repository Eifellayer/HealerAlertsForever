"""Runs the addon against a mocked client: python3 -I tests/test_addon.py (needs lupa).
With --html FILE it also writes the settings window, laid out by the addon itself, as a page."""
import pathlib
import re
import sys
import lupa

ADDON = pathlib.Path(__file__).resolve().parent.parent / "HealerAlertsForever"
FILES = [l.strip() for l in (ADDON / "HealerAlertsForever.toc").read_text().splitlines() if l.strip().endswith(".lua")]
MOCK = r'''
now=100; sent={}; secret={}; locked=false; raid=false; grouped=true; instance=true; harmful={}; combat=true
mouse=nil; mouseover=nil; target=nil; printed={}; widgets={}; build=16001; role="HEALER"; class="DRUID"; form=nil
threat=0; hidden=true; health=100; mana=100; dead=false; noflash=false; tick=nil; pct=77
H=setmetatable({},{__tostring=function() return "HIDDEN" end,__lt=function() error("secret compare") end,__le=function() error("secret compare") end,
 __add=function() error("secret math") end,__mul=function() error("secret math") end,__div=function() error("secret math") end})
names={party1={"Anna"},party2={"Bo","Realm"},player={"Me"},npc={"Boar"}}
SPELL_FAILED_LINE_OF_SIGHT="LOS"; LE_PARTY_CATEGORY_INSTANCE=2; lfg=false
unpack=unpack or table.unpack
local function real(u) if u=="mouseover" then return mouseover elseif u=="target" then return target elseif u=="boss1" then return threat==3 and not unseen and "npc" or nil end return names[u] and u end
function wipe(t) for k in pairs(t) do t[k]=nil end end
function print(t) printed[#printed+1]=t end
function issecretvalue(v) return v~=nil and (v==H or secret[v]==true) end
function GetTime() return now end
client="deDE"
function GetLocale() return client end
function GetBuildInfo() return "1","1","d",build end
function UnitExists(u) return real(u)~=nil end
function UnitIsPlayer(u) return real(u)~="npc" end
function UnitIsUnit(a,b) if a=="targettarget" then return totme==true elseif a=="boss1target" then return true end return real(a)==real(b) end
function UnitInParty(u) return grouped and real(u)~="npc" end
function UnitInRaid() return false end
function UnitName(u) return names[real(u)][1],names[real(u)][2] end
function UnitClass(u) return "x",u=="player" and class or "PRIEST" end
function UnitCanAttack(_,u) return real(u)=="npc" end
function UnitGroupRolesAssigned() return role end
function UnitAffectingCombat() return combat end
function InCombatLockdown() return combat end
function UnitThreatSituation() return threat end
function UnitHealth() return hidden and H or health end
function UnitHealthMax() return 100 end
function UnitPower() return hidden and H or mana end
function UnitPowerMax() return 1000 end
function UnitPowerPercent(u,p,b,c) assert(c==9) return pct end
CurveConstants={ScaleTo100=9}
sounds=0
SOUNDKIT={RAID_WARNING=8959,READY_CHECK=8960}; files={}; played={}; noping=false
function PlaySound(id,channel) assert(channel=='Master') if noping and id>200000 then return false end sounds=sounds+1 played[#played+1]=id return true end
function PlaySoundFile(path,channel) assert(channel=='Master') local name=path:match("[^\\]+$") if files[name] then sounds=sounds+1 played[#played+1]=name return true end end
function CreateColor(...) return {...} end
function UnitIsDeadOrGhost() return dead end
function GetShapeshiftFormID() return form end
function GetCVarBool() return noflash end
RAID_CLASS_COLORS={DRUID={r=1,g=.49,b=.04},PRIEST={r=1,g=1,b=1}}
function IsInRaid() return raid end
function IsInGroup(c) if c==2 then return lfg end return grouped end
kind="party"
function IsInInstance() return instance,kind end
function GetMouseFoci() return {mouse} end
function unitframe(u) return {GetAttribute=function() return nil end,GetParent=function() return {GetAttribute=function(_,k) return k=="unit" and u or nil end} end} end
-- spells: id = cost; the player can pay when real mana (0-1000) covers it
costs={[1]=50,[2]=190,[3]=400}; realmana=1000; catform=false
C_SpellBook={GetNumSpellBookSkillLines=function() return 1 end,GetSpellBookSkillLineInfo=function() return {itemIndexOffset=0,numSpellBookItems=3} end,
 GetSpellBookItemInfo=function(i) return {spellID=i} end}
C_Spell={IsSpellHarmful=function(id) return harmful[id] end,GetSpellName=function(id) return ({[430]="Trinken",[29166]="Anregen",[20484]="Wiedergeburt",[20739]="Wiedergeburt",[2006]="Auferstehung"})[id] end,
 GetSpellPowerCost=function(id) return {{type=0,cost=costs[id]}} end,
 IsSpellUsable=function(id) if catform then return false,false end local ok=realmana>=costs[id] return ok,not ok end}
drinking=false
AuraUtil={FindAuraByName=function(n) return drinking and n or nil end}
C_Timer={NewTicker=function(_,f) tick=f end}
C_ChatInfo={InChatMessagingLockdown=function() return locked end,
 SendChatMessage=function(m,c,_,n) sent[#sent+1]=c..":"..tostring(n)..":"..m end}
C_LossOfControl={GetActiveLossOfControlData=function(i) return effects[i] end}; effects={}
function cc(kind,unit) effects={{locType=kind}} event("LOSS_OF_CONTROL_ADDED",unit or "player",1) end
SlashCmdList={}
Settings={RegisterCanvasLayoutCategory=function() return {} end,RegisterAddOnCategory=function() end}
function CreateFrame(kind,_,parent)
  local w={kind=kind,scripts={},parent=parent,shown=true,points={}}
  widgets[#widgets+1]=w
  local m={
    SetScript=function(s,e,f) s.scripts[e]=f end,
    CreateFontString=function(s,_,_,font) local t=CreateFrame("Text",nil,s) t.font=font return t end,
    CreateTexture=function(s) return CreateFrame("Texture",nil,s) end,
    SetText=function(s,t) s.text=t end, GetText=function(s) return s.text end,
    SetFormattedText=function(s,f,v) s.text=string.format(f,v) end,
    Show=function(s) s.shown=true end, Hide=function(s) s.shown=false if s.scripts.OnHide then s.scripts.OnHide(s) end end, SetShown=function(s,v) s.shown=v and true or false end,
    IsShown=function(s) return s.shown end, HasFocus=function(s) return s.focus end,
    SetSize=function(s,a,b) s.w,s.h=a,b end, SetWidth=function(s,a) s.w=a end, SetHeight=function(s,b) s.h=b end,
    ClearAllPoints=function(s) s.points={} end, SetPoint=function(s,p,a,b,c,d) if type(a)=="number" then s.points[#s.points+1]={p,a,b} else s.points[#s.points+1]={p,c or 0,d or 0} end end,
    SetBackdropColor=function(s,...) s.bg={...} end, SetBackdropBorderColor=function(s,...) s.edge={...} end,
    SetTextColor=function(s,...) s.color={...} end, SetJustifyH=function(s,j) s.justify=j end,
    SetTexture=function(s,t) s.texture=t end, SetVertexColor=function(s,...) s.color={...} end,
    SetValue=function(s,v) s.value_=v end, SetAlpha=function(s,v) assert(v>=0 and v<=1) s.alpha=v end}
  return setmetatable(w,{__index=function(_,k)
    if m[k] then return m[k] end
    if k:match("^%u") then return function() end end end})
end
UIParent=CreateFrame("Root"); STANDARD_TEXT_FONT="font"
LowHealthFrame=CreateFrame("Low"); LowHealthFrame.shown=false
function event(...) for _,w in ipairs(widgets) do if w.kind=="Frame" and w.scripts.OnEvent then w.scripts.OnEvent(w,...) end end end
function cast(name,spell) event("UNIT_SPELLCAST_SENT","player",name,"guid",spell or 1) end
function err(n,step,m) for _=1,n do now=now+(step or 0.5); event("UI_ERROR_MESSAGE",1,m or "LOS") end end
function wait(s) now=now+(s or 1)
 -- an enemy that never casts hits the player
 if threat==3 and casting==nil and not nohit then event("UNIT_COMBAT","player","WOUND","",8,1) end tick() end
-- nth is needed where several buttons have the same words, as in the two lists of languages.
function press(label,nth) for _,w in ipairs(widgets) do if w.kind=="Button" and rawget(w,"label") and w.label.text==label then nth=(nth or 1)-1 if nth==0 then w.scripts.OnClick(w) return end end end error("no button "..label) end
function glow() for _,w in ipairs(widgets) do if w.scripts.OnUpdate and not rawget(w,"text") then return w end end end
function words() for _,w in ipairs(widgets) do if w.scripts.OnUpdate and rawget(w,"text") then return w end end end
function off(...) for _,k in ipairs{...} do HealerAlertsForeverDB[k]=false end end
combat=false
'''
SIGHT = "außer Sicht / Out of line of sight"
P1 = "PARTY:nil:Anna: " + SIGHT
MANA = "PARTY:nil:Wenig Mana / Low mana"
AGGRO = "PARTY:nil:Aggro auf mir / Aggro on me"
HEALTH = "PARTY:nil:Wenig Leben / Low health"
count = 0


def start(saved=""):
    lua = lupa.LuaRuntime()
    lua.execute(MOCK + saved)
    lua.execute("ns={}; function load_file(p) assert(loadfile(p))('HealerAlertsForever',ns) end")
    for file in FILES:
        lua.globals().load_file(str(ADDON / file))
    lua.execute('event("ADDON_LOADED","HealerAlertsForever")')
    return lua


def run(name, code, expected, saved="", tag="[Healer Alerts] ", icons=False):
    global count
    # expected holds "CHANNEL:target:message"; the short name stands in front of the message.
    expected = [":".join([*e.split(":", 2)[:2], tag + e.split(":", 2)[2]]) for e in expected]
    lua = start(saved)
    if not icons and "settings=" not in saved: lua.execute("HealerAlertsForeverDB.icons=false")
    try:
        lua.execute(code)
    except Exception as error:
        raise SystemExit(f"FAILED {name}: {error}")
    result = list(lua.globals().sent.values())
    if result != expected:
        raise SystemExit(f"FAILED {name}: {result}")
    count += 1


# line of sight
run("mouseover, three failures", 'mouseover="party1" err(3)', [P1])
run("two failures", 'mouseover="party1" err(2)', [])
run("unit frame under the mouse", 'mouse=unitframe("party1") err(3)', [P1])
run("target", 'target="party1" err(3)', [P1])
run("cast name wins over target", 'target="party2" for i=1,3 do cast("Anna") err(1) end', [P1])
run("cast name with realm", 'for i=1,3 do cast("Bo-Realm") err(1) end', ["PARTY:nil:Bo: " + SIGHT])
run("range error ignored", 'mouseover="party1" err(9,0.5,"RANGE")', [])
run("too slow", 'mouseover="party1" err(9,5)', [])
run("hammering sends once", 'mouseover="party1" err(29,0.5)', [P1])
run("again after the pause", 'mouseover="party1" err(44,0.5)', [P1, P1])
run("players counted separately", 'mouseover="party1" err(2) mouseover="party2" err(2)', [])
run("attack ignored", 'harmful[9]=true target="party1" for i=1,3 do cast("",9) err(1) end', [])
run("self", 'mouseover="player" err(3)', [])
run("npc", 'mouseover="npc" err(3)', [])
run("not in a group", 'grouped=false mouseover="party1" err(3)', [])
run("chat locked, then free", 'locked=true mouseover="party1" err(3) locked=false err(1)', [P1])
run("hidden name", 'secret.Anna=true mouseover="party1" err(3)', [])
run("hidden error text", 'secret.LOS=true mouseover="party1" err(3)', [])
run("raid", 'raid=true mouseover="party1" err(3)', [P1.replace("PARTY", "RAID")])
run("group finder", 'lfg=true mouseover="party1" err(3)', [P1.replace("PARTY", "INSTANCE_CHAT")])
SAY = P1.replace("PARTY", "SAY")
run("battleground", 'kind="pvp" lfg=true raid=true mouseover="party1" err(3)', [SAY])
run("battleground, no whisper either", 'kind="pvp" mouseover="party1" err(3)', [SAY], 'HealerAlertsForeverDB={sightChannel="whisper"}')
run("battleground, switched off", 'kind="pvp" lfg=true mouseover="party1" err(3)', [P1.replace("PARTY", "INSTANCE_CHAT")], 'HealerAlertsForeverDB={battlegroundSay=false}')
run("battleground, chat locked", 'kind="pvp" locked=true mouseover="party1" err(3)', [])
run("hidden kind of instance", 'kind=H mouseover="party1" err(3)', [P1])
run("arena", 'kind="arena" mouseover="party1" err(3)', [P1])
run("whisper", 'mouseover="party2" err(3)', ["WHISPER:Bo-Realm:Bo: " + SIGHT], 'HealerAlertsForeverDB={sightChannel="whisper"}')
run("own text", 'mouseover="party1" err(3)', ["PARTY:nil:Hey Anna!"], 'HealerAlertsForeverDB={textSight="Hey {name}!"}')
run("without the short name", 'mouseover="party1" err(3)', [P1], "HealerAlertsForeverDB={tag=false}", tag="")
run("short name dropped when too long", 'mouseover="party1" err(3)', ["PARTY:nil:" + "x" * 245], 'HealerAlertsForeverDB={textSight="' + "x" * 245 + '"}', tag="")
run("german only", 'mouseover="party1" err(3)', ["PARTY:nil:Anna: außer Sicht"], 'HealerAlertsForeverDB={language="de"}')
run("not the healer", 'role="DAMAGER" mouseover="party1" err(3)', [])
run("role changed in the group", 'role="TANK" mouseover="party1" err(3) role="HEALER" now=now+20 err(3) role="DAMAGER" now=now+20 err(3)', [P1])
run("damage dealer stays silent", 'role="DAMAGER" combat=true threat=3 realmana=100 wait() wait(2) cc("STUN") event("READY_CHECK","x",30) event("PLAYER_DEAD") assert(sounds==0 and not glow())', [])
run("low mana told after becoming the healer", 'role="DAMAGER" realmana=100 wait() role="HEALER" wait()', [MANA])
BUTTON = """function knob() for _,w in ipairs(widgets) do if w.kind=="Button" and w.w==170 then return w end end end
function click() local w=knob() w.scripts.OnClick(w) end """
run("no role: silent, button shown as off", BUTTON + 'role="NONE" wait() mouseover="party1" err(3) assert(knob().shown and knob().label.text=="Heiler-Meldungen: AUS")', [])
run("no role: switched on by hand", BUTTON + 'role="NONE" wait() click() mouseover="party1" err(3) assert(knob().label.text=="Heiler-Meldungen: AN")', [P1])
run("no role: switched off again", BUTTON + 'role="NONE" wait() click() click() mouseover="party1" err(3)', [])
run("no role: warning needs the button", BUTTON + 'off("aggro") role="NONE" combat=true threat=3 wait() wait(2) assert(sounds==0) click() wait() assert(sounds==1)', [])
run("button gone with a role, role wins", BUTTON + 'role="NONE" wait() click() role="DAMAGER" wait() assert(not knob().shown) mouseover="party1" err(3)', [])
run("no button with a role", BUTTON + 'wait() assert(not knob())', [])
run("next group starts off", BUTTON + 'role="NONE" wait() click() grouped=false wait() assert(not knob().shown) grouped=true wait() mouseover="party1" err(3)', [])
run("button not wanted", BUTTON + 'role="NONE" wait() assert(not knob())', [], "HealerAlertsForeverDB={roleButton=false}")
run("hidden role counts as none", BUTTON + 'role=H wait() assert(knob().shown) click() mouseover="party1" err(3)', [P1])
run("choice survives a reload", 'role="NONE" wait() mouseover="party1" err(3)', [P1], "HealerAlertsForeverDB={manualOn=true}")
run("healer role wins over the form", 'form=1 mouseover="party1" err(3)', [P1])
run("instances only", 'instance=false mouseover="party1" err(3)', [])
run("outside: no glow, sound or button", BUTTON + 'instance=false combat=true threat=3 realmana=100 wait() wait(2) assert(sounds==0 and not glow()) role="NONE" wait() assert(not knob())', [])
run("outside when wanted", 'HealerAlertsForeverDB.instancesOnly=false instance=false mouseover="party1" err(3)', [P1])
run("older settings get the new defaults once", """local d=HealerAlertsForeverDB assert(d.instancesOnly and not d.drinkDone and d.manaPercent==35 and d.sight==false and d.textAggro=="Hilfe")
d.instancesOnly=false d.drinkDone=true ns.LoadSettings() assert(not d.instancesOnly and d.drinkDone)""", [],
    "HealerAlertsForeverDB={instancesOnly=false,drinkDone=true,icons=true,manaPercent=35,sight=false,textAggro='Hilfe'}")
run("broken settings repaired", 'mouseover="party1" err(3)', [P1], 'HealerAlertsForeverDB={sightAttempts="x"}')
run("switched off", 'SlashCmdList.HEALERALERTSFOREVER("aus") mouseover="party1" err(3)', [])

# mana, hidden by the client: the 190 mana spell stands for 20 % of 1000
run("mana fine", "wait() realmana=250 wait()", [])
run("mana low once", "wait() realmana=150 wait() wait() wait(60)", [MANA])
run("mana low again after recovery", "wait() realmana=150 wait() realmana=900 wait() realmana=100 wait(30)", [MANA, MANA])
run("mana flicker within the pause", "wait() realmana=150 wait() realmana=200 wait() realmana=150 wait()", [MANA])
run("cat form says nothing", "wait() catform=true realmana=10 wait()", [])
run("no fitting spell", "costs={[1]=10,[2]=20,[3]=30} realmana=0 wait()", [])
run("mana readable", "hidden=false mana=190 wait()", [MANA])
run("spell list survives combat", "wait() combat=true realmana=150 wait()", [MANA])
run("mana empty", "off('mana') HealerAlertsForeverDB.empty=true realmana=40 wait()", ["PARTY:nil:Kein Mana mehr / Out of mana"])
run("mana after a change of form in combat", "combat=false wait() combat=true event('SPELLS_CHANGED') realmana=150 wait()", [MANA])
# aggro
run("aggro once", "combat=true threat=3 wait() wait(2) wait() wait(60)", [AGGRO])
run("no aggro while tank", 'role="TANK" HealerAlertsForeverDB.healerOnly=false combat=true threat=3 wait() wait(2)', [])
run("no aggro in bear form", "form=5 combat=true threat=3 wait() wait(2)", [])
run("threat hidden, enemy targets me", 'combat=true threat=H target="npc" totme=true wait() wait(3)', [AGGRO])
run("aggro for a moment only", "combat=true for i=1,9 do threat=3 wait(0.4) wait(0.4) threat=0 wait(0.4) end", [])
run("threat hidden, a short look", 'combat=true threat=H target="npc" for i=1,9 do totme=true wait(0.4) wait(1.5) totme=false wait(0.4) end', [])
run("threat hidden, a spell on me", 'UnitCastingInfo=function() return H end combat=true threat=H target="npc" totme=true wait() wait(9)', [])
run("aggro reasons kept", "HealerAlertsForeverDB.debug=true combat=true for i=1,30 do threat=3 wait() wait(2) threat=0 wait(30) end local l=table.concat(HealerAlertsForeverDB.debugLog) assert(l:find('AGGRO: threat 3, boss1: Boar') and l:find('Aggro sent to PARTY') and l:find('aggro over'))", [AGGRO]*30)
run("threat hidden, nobody", 'combat=true threat=H target="npc" wait() wait(9)', [])
# spells on a random player, such as Mana Burn
CAST = 'casting=false UnitCastingInfo=function() if casting then return "Mana Burn" end end combat=true '
BURN = CAST + 'for i=1,6 do threat=3 casting=true for n=1,8 do wait(0.4) end casting=false wait(0.4) wait(0.4) wait(0.4) '
run("spell on me, threat known", BURN + 'threat=0 wait(0.4) end assert(sounds==0)', [])
run("spells on me one after another", BURN + 'end assert(sounds==0)', [])
run("spell on me, threat hidden", CAST + 'threat=H target="npc" totme=true for i=1,6 do casting=true for n=1,8 do wait(0.4) end casting=false wait(0.4) wait(1.2) end assert(sounds==0)', [])
run("spell from an enemy nobody sees", 'unseen=true combat=true for i=1,5 do threat=3 for n=1,9 do wait(0.4) end threat=0 wait(0.4) end', [])
HIT = CAST + 'function hit(n) for i=1,n do event("UNIT_COMBAT","player","WOUND","",H,8) end end function burst(s) casting=true for n=1,s do wait(1) end end '
for _known, _set in (("known", 'threat=3 '), ("hidden", 'threat=H target="npc" totme=true ')):
    run("caster stays on me, threat " + _known, HIT + _set + 'for i=1,4 do burst(3) hit(1) casting=false wait(0.4) end assert(sounds==1)', [AGGRO])
    run("caster without hits, threat " + _known, HIT + _set + 'for i=1,4 do burst(3) casting=false wait(0.4) end', [])
run("random caster looks away in between", HIT + 'threat=H target="npc" for i=1,9 do totme=true burst(3) hit(1) totme=false wait(0.4) end', [])
run("area damage during one spell", HIT + 'threat=3 burst(3) hit(9) casting=false threat=0 wait(0.4)', [])
run("heals and other players are no hits", HIT + 'threat=3 for i=1,4 do burst(3) event("UNIT_COMBAT","player","HEAL","",H,8) event("UNIT_COMBAT","party1","WOUND","",H,8) event("UNIT_COMBAT","player",H,"",H,8) casting=false wait(0.4) end', [])
HIDE = 'UnitIsUnit=function(a,b) if a:match(".target$") then return H end return a==b end '
run("spells on me, look hidden", HIDE + BURN + 'end assert(sounds==0)', [])
run("aggro, look hidden", HIDE + 'combat=true threat=3 wait() wait(1.5) assert(sounds==1)', [AGGRO])
run("aggro from an enemy nobody sees", 'unseen=true combat=true threat=3 wait() wait(3) wait(1)', [AGGRO])
run("enemy hits on after its spell", HIT + 'threat=3 casting=true wait() wait(3) casting=false wait(1) hit(1) wait(1.5) for i=1,5 do hit(1) wait(1) end', [AGGRO])
run("enemy lingers after its spell", HIT + 'threat=3 casting=true wait() wait(3) casting=false hit(1) wait(1) wait(1.5) wait(3) threat=0 wait() assert(sounds==0)', [])
run("two random spells, the enemy idles in between", HIT + 'threat=3 for i=1,2 do burst(3) casting=false hit(1) for n=1,3 do wait(0.8) end end threat=0 wait() assert(sounds==0)', [])
PLATES = """nohit=true look={} spell={} UnitExists=function(u) return u=="player" or u:find("party") and not u:find("target") or look[u]~=nil end
UnitCanAttack=function(_,u) return look[u]~=nil end UnitIsPlayer=function(u) return look[u]==nil end UnitName=function() return H end UnitGUID=function() return H end
UnitIsUnit=function() return H end UnitThreatSituation=function(_,u) if u then return look[u] and 3 or 0 end return threat end
UnitCastingInfo=function(u) return spell[u] end combat=true threat=3
function hit(n) for i=1,n do event("UNIT_COMBAT","player","WOUND","",H,8) end end """
run("another enemy glances after a spell", PLATES + 'look.nameplate1=1 spell.nameplate1=H wait() wait(2) look.nameplate1=nil spell.nameplate1=nil look.nameplate2=1 hit(1) wait(0.4) wait(2) look.nameplate2=nil look.nameplate3=1 wait(0.4) wait(2) look.nameplate3=nil threat=0 wait() assert(sounds==0)', [])
run("melee enemy next to a caster", PLATES + 'look.nameplate1=1 spell.nameplate1=H look.nameplate2=1 for i=1,5 do hit(1) wait() end assert(sounds==1)', [AGGRO])
run("melee enemy hurts", PLATES + 'look.nameplate2=1 wait(0.4) hit(1) wait(0.8) wait(0.4) assert(sounds==1)', [AGGRO])
run("enemy still running to me", PLATES + 'look.nameplate2=1 wait(0.4) wait(2) assert(sounds==0) wait(1.2) assert(sounds==1)', [AGGRO])
run("target is not counted twice", PLATES + 'look.nameplate1=1 look.target=1 spell.nameplate1=H wait() spell.nameplate1=nil wait(1.5) wait(2) assert(sounds==0)', [])
run("new enemy on an old nameplate", PLATES + 'look.nameplate1=1 spell.nameplate1=H wait() spell.nameplate1=nil event("NAME_PLATE_UNIT_REMOVED","nameplate1") now=now+6 wait() hit(1) wait(1.5) assert(sounds==1)', [AGGRO])
run("aggro goes on while it casts", CAST + 'threat=3 wait() wait(3) for i=1,9 do casting=true wait(3) casting=false wait(3) end assert(sounds==1)', [AGGRO])
run("different enemies look in turn", 'UnitGUID=function() return guid end combat=true threat=H target="npc" totme=true for i=1,9 do guid="g"..i wait(0.4) wait(1.5) end', [])
run("aggro again within the pause", "combat=true for i=1,3 do threat=3 wait() wait(2) threat=0 wait() end", [AGGRO])
# loss of control
def cc(de, en): return [f"PARTY:nil:{de} / {en}"]
ANY = cc("Bin im CC oder gesilenced", "CC'd or silenced")
run("stunned", 'cc("STUN")', cc("Betäubt", "Stunned"))
run("silenced", 'cc("SILENCE")', cc("Gesilenced, keine Heilung", "Silenced, no heals"))
run("spell school locked", 'cc("SCHOOL_INTERRUPT")', cc("Gesilenced, keine Heilung", "Silenced, no heals"))
run("rooted", 'cc("ROOT")', cc("Bewegungsunfähig", "Rooted"))
run("unknown effect", 'cc("SLEEP")', ANY)
run("hidden effect", 'cc(H)', ANY)
run("hidden index", 'event("LOSS_OF_CONTROL_ADDED","player",H)', ANY)
run("disarmed", 'cc("DISARM")', [])
run("someone else", 'cc("STUN","party1")', [])
run("two effects in a row", 'cc("ROOT") now=now+2 cc("STUN") now=now+9 cc("STUN")', cc("Bewegungsunfähig", "Rooted") + cc("Betäubt", "Stunned"))
run("same effect within the pause", 'cc("STUN") now=now+15 cc("STUN") now=now+6 cc("STUN")', cc("Betäubt", "Stunned") * 2)
run("own text for every effect", 'HealerAlertsForeverDB.textControl="CC!" cc("STUN")', ["PARTY:nil:CC!"])
run("control switched off", 'off("control") cc("STUN")', [])
run("client without that api", 'C_LossOfControl=nil event("LOSS_OF_CONTROL_ADDED","player",1)', ANY)
# casts on others
CASTS = """function begin(name,spell) cast(name,spell) event("UNIT_SPELLCAST_START","player","guid",spell) end
function land(name,spell) cast(name,spell) event("UNIT_SPELLCAST_SUCCEEDED","player","guid",spell) end """
RES = cc("Anna: Wiederbelebung läuft", "Resurrecting you")
run("resurrection told once", CASTS + 'begin("Anna",2006) event("UNIT_SPELLCAST_SUCCEEDED","player","guid",2006)', RES)
run("higher rank of rebirth", CASTS + 'begin("Anna",20739)', RES)
run("instant rebirth", CASTS + 'land("Anna",20484)', RES)
run("cast again after an interrupt", CASTS + 'begin("Anna",2006) now=now+3 begin("Anna",2006) now=now+11 begin("Anna",2006) now=now+7 begin("Anna",2006)', RES + RES)
run("body without a name", CASTS + 'begin("",2006)', cc("Wiederbelebung läuft", "Resurrecting"))
run("mass resurrection", CASTS + 'begin("",212036)', cc("Wiederbelebung für alle", "Mass resurrection"))
run("resurrection not started", 'cast("Anna",2006)', [])
run("innervate on another", CASTS + 'land("Anna",29166)', cc("Anna: Anregen auf dir", "Innervate on you"))
run("innervate on myself", CASTS + 'mouseover="party1" land("Me",29166)', [])
run("innervate by mouseover, name hidden", CASTS + 'mouseover="party2" land(H,29166)', cc("Bo: Anregen auf dir", "Innervate on you"))
run("ordinary heal", CASTS + 'begin("Anna",1) land("Anna",1)', [])
run("hidden spell", CASTS + 'begin("Anna",H)', [])
run("casts switched off", CASTS + 'off("resurrect","innervate") begin("Anna",2006) land("Anna",29166)', [])
# ready
DONE = cc("Fertig getrunken", "Done drinking")
WAIT = cc("Brauche noch Mana", "Need more mana")
run("done drinking off by default", "drinking=true wait() wait(5) drinking=false wait() wait()", [])
run("done drinking", "HealerAlertsForeverDB.drinkDone=true drinking=true wait() wait(5) drinking=false wait() wait()", DONE)
run("only a sip", "HealerAlertsForeverDB.drinkDone=true drinking=true wait() drinking=false wait(1)", [])
run("drinking ended by a fight", "HealerAlertsForeverDB.drinkDone=true drinking=true wait() wait(9) combat=true drinking=false wait() combat=false wait()", [])
run("still low after drinking", "HealerAlertsForeverDB.drinkDone=true off('mana') drinking=true wait() wait(9) realmana=100 drinking=false wait()", [])
run("ready check with little mana", 'off("mana") realmana=200 event("READY_CHECK","x",30)', WAIT)
run("ready check repeated", 'off("mana") realmana=200 event("READY_CHECK","x",30) now=now+15 event("READY_CHECK","x",30) now=now+6 event("READY_CHECK","x",30)', WAIT + WAIT)
run("ready check while drinking", 'drinking=true event("READY_CHECK","x",30)', WAIT)
run("ready check with mana", 'event("READY_CHECK","x",30)', [])
# warning on the screen
run("glow and sound once per aggro", """combat=true threat=3 wait() wait(2) assert(sounds==1 and glow().shown) wait() assert(sounds==1)
for i=1,20 do if glow().shown then glow().scripts.OnUpdate(glow(),0.1) end end assert(not glow().shown)
threat=0 wait(0.1) threat=3 wait(0.1) wait(1.3) assert(sounds==1) threat=0 wait() threat=3 wait(5) wait(2) assert(sounds==2)""", [AGGRO])
run("warning while chat is locked", "locked=true combat=true threat=3 wait() wait(2) assert(sounds==1 and glow().shown)", [])
run("warning without the message", "off('aggro','aggroGlow') combat=true threat=3 wait() wait(2) assert(sounds==1 and not glow())", [])
run("no warning as tank", 'role="TANK" combat=true threat=3 wait() wait(2) assert(sounds==0 and not glow())', [])
run("no warning alone", "grouped=false combat=true threat=3 wait() wait(2) assert(sounds==0 and not glow())", [])
run("warning switched off", "off('aggroGlow','aggroSound') combat=true threat=3 wait() wait(2) assert(sounds==0 and not glow())", [AGGRO])
run("words stay with the aggro", "HealerAlertsForeverDB.aggroWords=true combat=true threat=3 wait() wait(2) assert(words().shown and words().text.text:find('Du hast Aggro!')) wait() assert(words().shown) threat=0 wait() assert(not words().shown)", [AGGRO])
run("words end when the group ends", "HealerAlertsForeverDB.aggroWords=true combat=true threat=3 wait() wait(2) grouped=false wait() words().scripts.OnUpdate(words(),1.1) assert(not words().shown)", [AGGRO])
run("words off by default", "combat=true threat=3 wait() wait(2) assert(not words())", [AGGRO])
run("no words as damage dealer", "HealerAlertsForeverDB.aggroWords=true role='DAMAGER' combat=true threat=3 wait() wait(2) assert(not words())", [])
ICON = lambda line, icon: line.replace(":nil:", ":nil:" + icon + " ")
run("skull with aggro", "combat=true threat=3 wait() wait(2)", [ICON(AGGRO, "{rt8}")], icons=True)
run("cross with line of sight", 'mouseover="party1" err(3)', [ICON(P1, "{rt7}")], icons=True)
run("own icon kept", "combat=true threat=3 wait() wait(2)", ["PARTY:nil:{rt1} Hilfe"], "HealerAlertsForeverDB={textAggro='{rt1} Hilfe'}", icons=True)
run("no icon for a resurrection", CASTS + 'begin("Anna",2006)', RES, icons=True)
run("icon in one language", "combat=true threat=3 wait() wait(2)", ["PARTY:nil:{rt8} Aggro auf mir"], "HealerAlertsForeverDB={language='de'}", icons=True)
run("icon dropped when too long", "combat=true threat=3 wait() wait(2)", ["PARTY:nil:" + "x" * 252], "HealerAlertsForeverDB={textAggro='" + "x" * 252 + "'}", tag="", icons=True)
LOG = """HealerAlertsForeverDB.debug=true local d=HealerAlertsForeverDB.debugLog
function has(p) local n=0 for _,l in ipairs(d) do if l:find(p,1,true) then n=n+1 end end return n end """
run("log names the enemy", LOG + 'combat=true threat=H target="npc" totme=true wait() wait(3) assert(has("target: Boar")==1)', [AGGRO])
run("log keeps what was ignored", LOG + 'combat=true threat=3 wait() threat=0 wait(0.4) assert(has("too short")==1)', [])
run("log is short", LOG + "for i=1,1400 do ns.Log(i) end assert(#d==1000 and d[1000]:find('1400')) SlashCmdList.HEALERALERTSFOREVER('debug') assert(#printed==16) SlashCmdList.HEALERALERTSFOREVER('debug clear') assert(#d==0)", [])
run("log off by default", "assert(HealerAlertsForeverDB.debug==false) combat=true threat=3 wait() wait(2) assert(#HealerAlertsForeverDB.debugLog==0)", [AGGRO])
run("log stays on where it was on", "assert(HealerAlertsForeverDB.debug==true)", [], "HealerAlertsForeverDB={settings=6,debug=true}")
run("log switched off", LOG + "off('debug') wipe(d) event('PLAYER_REGEN_DISABLED') event('ENCOUNTER_START',1,'Boss') combat=true threat=3 wait() wait(2) assert(#d==0)", [AGGRO])
run("log: locked chat once", LOG + "locked=true combat=true threat=3 wait() wait(2) wait() wait() assert(has('locks the chat')==1)", [])
run("log: sent text and its echo", LOG + "combat=true threat=3 wait() wait(2) local t=sent[1]:match('^PARTY:nil:(.*)') event('CHAT_MSG_PARTY',H) assert(has('showed up')==0) event('CHAT_MSG_PARTY',t) assert(has('Aggro sent to PARTY: '..t)==1 and has('showed up')==1)", [AGGRO])
run("log: why not", LOG + """mouseover="party1" err(5) assert(has("failed cast 1 of 3 on Anna")==1 and has("told about Anna")==0) err(5) assert(has("told about Anna")==1)
role="DAMAGER" combat=false wait() combat=true realmana=100 for i=1,50 do wait() end assert(has("Mana not sent: role is DAMAGER")==1)""", [P1])
run("log: pause", LOG + "wait() realmana=100 wait() realmana=900 wait() realmana=100 wait() assert(has('Mana not sent: same message')==1)", [MANA])
run("log: what the client shows", LOG + """event("PLAYER_REGEN_DISABLED") threat=H target="npc" combat=true wait() assert(has("fight begins")==1 and has("threat=hidden")==1 and has("enemy looks at=yes")==1 and has("mana=hidden")==1)
local n=#d for i=1,9 do wait(3) end assert(#d==n) event("UNIT_COMBAT","player",H) wait(3) assert(#d==n+1 and has("hits=hidden")==1)
event("ENCOUNTER_START",1,H) UnitIsUnit=function() return H end wait(3) assert(has("BOSS begins: name hidden")==1 and has("boss fight: role=HEALER")==1 and has("enemy looks at=hidden")==1)
event("ENCOUNTER_END",1,"Herod",1,5,1) assert(has("BOSS over: Herod, won")==1)""", [])
run("log: start", LOG + 'event("PLAYER_ENTERING_WORLD") assert(has("--- version")==1 and has("drinkDone")==1)', [])
run("log: nothing when alone", LOG + 'grouped=false event("PLAYER_REGEN_DISABLED") combat=true realmana=100 wait() wait(3) assert(#d==0)', [])
run("log: own mistakes", LOG + 'local got geterrorhandler=function() return function(e) got=e end end C_LossOfControl={GetActiveLossOfControlData=function() return {locType={}} end} ns.On("X",function() error("oops") end) event("X") assert(got:find("oops") and has("ERROR in X")==1)', [])
run("settings from the last version", "local d=HealerAlertsForeverDB assert(d.icons and not d.instancesOnly and d.drinkDone and d.sightPause==20 and d.settings==7)", [], "HealerAlertsForeverDB={settings=3,icons=false,instancesOnly=false,drinkDone=true,sightPause=15}")
# choice of sounds
ALL = "for _,n in ipairs{'SoftGong','SoftBell','SoftPulse'} do files[n..'.ogg']=true end "
run("chosen sound of the addon", ALL + "combat=true threat=3 HealerAlertsForeverDB.aggroSoundKey='addon:SoftBell' wait() wait(2) assert(#played==1 and played[1]=='SoftBell.ogg')", [AGGRO])
run("ping by default", ALL + "combat=true threat=3 wait() wait(2) assert(#played==1 and played[1]==233590)", [AGGRO])
run("client without ping sounds", ALL + "noping=true combat=true threat=3 wait() wait(2) assert(#played==1 and played[1]==8959)", [AGGRO])
for name in re.findall(r'"addon:" .*|{ "(Soft\w+)"', (ADDON / "Sounds.lua").read_text()):
    if name and not (ADDON / "Sounds" / f"{name}.ogg").is_file():
        raise SystemExit(f"FAILED sound file missing: {name}")
run("own mp3 file", "files['alarm.mp3']=true combat=true threat=3 HealerAlertsForeverDB.aggroSoundKey='own' wait() wait(2) assert(#played==1 and played[1]=='alarm.mp3')", [AGGRO])
run("missing file falls back", "HealerAlertsForeverDB.aggroSoundKey='own' assert(ns.PlayWarning()==false and played[1]==233590)", [])
run("sound of a removed addon", "HealerAlertsForeverDB.aggroSoundKey='shared:Gone' assert(ns.PlayWarning()==false and played[1]==233590)", [])
run("shared sounds", """files['bell.ogg']=true
LibStub=function() return {List=function() return {"Bell","None"} end,Fetch=function() return "x\\\\bell.ogg" end} end
ns.StepSound(-1) assert(HealerAlertsForeverDB.aggroSoundKey=="shared:Bell") assert(ns.PlayWarning() and played[1]=="bell.ogg")""", [])
run("stepping through all sounds", ALL + """files['alarm.ogg']=true SlashCmdList.HEALERALERTSFOREVER("") press("Warnung")
local _,_,n=ns.SoundName() assert(n==11,n) for i=1,n do press(">") end
assert(#played==11 and HealerAlertsForeverDB.aggroSoundKey=="ping:233590") press("<") assert(played[12]=="alarm.ogg") press("Anhören") assert(played[13]=="alarm.ogg")""", [])
# health
run("health warning of the game", "LowHealthFrame.shown=true wait() wait()", [HEALTH])
run("health readable", "hidden=false mana=900 health=30 wait()", [HEALTH])
run("health readable and fine", "hidden=false mana=900 health=50 LowHealthFrame.shown=true wait()", [])
run("no warning frame", "LowHealthFrame=nil wait() assert(ns.HealthSource()=='none')", [])
run("map open", "WorldMapFrame=CreateFrame('Map') LowHealthFrame.shown=true wait()", [])
run("hidden warning state", "LowHealthFrame.IsShown=function() return H end wait()", [])
run("dead: only the death message", 'dead=true threat=3 combat=true event("PLAYER_DEAD") wait() wait(2)', ["PARTY:nil:Heiler tot / Healer down"])
run("drinking", "HealerAlertsForeverDB.drink=true drinking=true wait() wait(60)", ["PARTY:nil:Trinke kurz / Drinking"])
# windows
run("mana window with hidden values", '''HealerAlertsForeverDB.manaWindow=true pct=H wait() local bars=0
for _,w in ipairs(widgets) do if w.kind=="StatusBar" and w.shown then bars=bars+1 assert(rawequal(w.value_,H)) end end assert(bars==3,bars)''', [])
run("mana window hidden when alone", '''HealerAlertsForeverDB.manaWindow=true wait() grouped=false wait()
for _,w in ipairs(widgets) do if w.kind=="StatusBar" then assert(not w.parent.shown) end end''', [])
run("mana window off by default", """wait() for _,w in ipairs(widgets) do assert(w.kind~="StatusBar") end""", [])
run("options", '''SlashCmdList.HEALERALERTSFOREVER("") press("Flüstern") press("Modern") press("Klassisch") press("Klassenfarbe") press("Nur Heiler") press("English") press("Nur eine Sprache")
assert(HealerAlertsForeverDB.sightChannel=="whisper" and HealerAlertsForeverDB.style=="class" and HealerAlertsForeverDB.windowWho=="healers")
for _,w in ipairs(widgets) do if w.kind=="Button" and rawget(w,"label") and w.label.text=="-" then for i=1,60 do w.scripts.OnClick(w) end end end
assert(HealerAlertsForeverDB.manaPercent==10 and HealerAlertsForeverDB.sightPause==5 and HealerAlertsForeverDB.windowScale==60)
for _,w in ipairs(widgets) do if w.kind=="EditBox" then local before=w.text w.scripts.OnEditFocusLost(w) assert(w.text==before) end end
assert(HealerAlertsForeverDB.textMana=="" and HealerAlertsForeverDB.textSight=="")
for _,w in ipairs(widgets) do if w.kind=="EditBox" and w.text=="Low mana" then w.text="OOM soon" w.scripts.OnEditFocusLost(w) end end
assert(HealerAlertsForeverDB.textMana=="OOM soon") press("x") assert(ns.preview==false)''', [])
run("status", 'SlashCmdList.HEALERALERTSFOREVER("status") assert(#printed==7)', [])
run("no secrets api", "issecretvalue=nil hidden=false mana=900 wait()", [])
run("style follows the client", 'assert(ns.AutoStyle()=="classic") build=120007 assert(ns.AutoStyle()=="modern")', [])

# languages
SIGHTS = 'mouseover="party1" err(3)'
def spoken(name, client, expected, saved=""):
    run("language: " + name, SIGHTS, ["PARTY:nil:Anna: " + expected], f'client="{client}" ' + saved)
spoken("French client", "frFR", "hors de vue / Out of line of sight")
spoken("English client says it once", "enUS", "Out of line of sight")
spoken("British client", "enGB", "Out of line of sight")
spoken("Mexican client uses Spanish", "esMX", "fuera de la línea de visión / Out of line of sight")
spoken("Russian client", "ruRU", "вне поля зрения / Out of line of sight")
spoken("Korean client", "koKR", "시야 밖입니다 / Out of line of sight")
spoken("unknown client", "xxXX", "Out of line of sight")
spoken("other second language", "deDE", "außer Sicht / вне поля зрения", 'HealerAlertsForeverDB={settings=7,icons=false,language2="ruRU"}')
spoken("other first language", "deDE", "hors de vue / Out of line of sight", 'HealerAlertsForeverDB={settings=7,icons=false,language="frFR"}')
spoken("only one", "deDE", "außer Sicht", 'HealerAlertsForeverDB={settings=7,icons=false,language2="none"}')
spoken("same one twice", "deDE", "außer Sicht", 'HealerAlertsForeverDB={settings=7,icons=false,language2="deDE"}')
spoken("old choice both", "deDE", SIGHT, 'HealerAlertsForeverDB={settings=6,icons=false,language="both"}')
spoken("old choice English", "deDE", "Out of line of sight", 'HealerAlertsForeverDB={settings=6,icons=false,language="en"}')
spoken("own text stays", "frFR", "komm her", 'HealerAlertsForeverDB={settings=6,icons=false,language="both",textSight="{name}: komm her"}')
run("too long for two languages", "ns.TEXTS.enUS.Sight='{name}: '..string.rep('x',240) " + SIGHTS, ["PARTY:nil:Anna: außer Sicht"])
run("language lists", """local db=HealerAlertsForeverDB SlashCmdList.HEALERALERTSFOREVER("") assert(db.language=="auto" and db.language2=="enUS")
press("English  v") press("Russian",2) assert(db.language2=="ruRU" and db.language=="auto") press("Russian  v") press("Nur eine Sprache") assert(db.language2=="none")
press("Automatisch (Deutsch)  v") press("Italiano") assert(db.language=="itIT") press("Meldungen")""", [])

codes = [c for c in re.findall(r'{ "(\w{4})", "', (ADDON / "Locale.lua").read_text())]
assert len(codes) == 10
sources = "".join((ADDON / f).read_text() for f in FILES)
used = set(re.findall(r'\bL\(("(?:[^"\\]|\\.)*")\)', sources))
assert len(used) > 90
lua = start()
texts, words = lua.globals().ns.TEXTS, lua.globals().ns.WORDS
used = {lua.eval(u) for u in used}
for code in codes:
    assert set(texts[code]) == set(texts.enUS), code
    for kind, text in texts[code].items():
        named = texts.enUS[kind].startswith("{name}: ")
        assert text.startswith("{name}: ") == named and "|" not in text and "!" not in text, (code, kind)
    if code != "enUS":
        assert set(words[code]) == used, (code, used ^ set(words[code]))
    count += 1
# Every pair fits into one chat line, with the longest name and icon.
for first in codes:
    for second in codes:
        lua.execute(f'ns.db.language="{first}" ns.db.language2="{second}"')
        for kind in ("Sight", "Resurrect", "Innervate", "Control"):
            text = lua.globals().ns.BuildText(kind, "Ж" * 12, None, "{rt7} ")
            assert len(("[Healer Alerts] " + text).encode()) <= 255, (first, second, text)
count += 1
print(count, "checks passed")

if "--html" in sys.argv:
    # The panels are drawn from the positions, sizes and colours the addon really sets.
    # --lang ruRU draws another language, --all every page, --list the open list of the second language.
    import html
    LANG = sys.argv[sys.argv.index("--lang") + 1] if "--lang" in sys.argv else "deDE"
    TABS = ("Messages", "More", "Line of sight", "Warning", "Mana window", "Look") if "--all" in sys.argv else ("Messages", "More")
    EXTRA = 'press("English  v")' if "--list" in sys.argv else ""
    def css(c, fallback="none"):
        c = list(c.values()) if c else None
        return "rgba(%d,%d,%d,%s)" % (c[0] * 255, c[1] * 255, c[2] * 255, c[3] if len(c) > 3 else 1) if c else fallback
    def draw(lua, tab, build, extra=""):
        lua.execute(f'build={build} SlashCmdList.HEALERALERTSFOREVER("") press("{tab}") {extra}')
        widgets = list(lua.globals().widgets.values())
        root = next(w for w in widgets if w.kind == "Frame" and w.w == 640)
        def node(w):
            if not w.shown: return ""
            points = list(w.points.values()); style = ""
            if len(points) == 2:
                (_, x, y), (_, x2, y2) = (list(p.values()) for p in points)
                style = f"left:{x}px;top:{-y}px;right:{-x2}px;bottom:{y2}px;"
            elif points:
                where, x, y = points[0].values()
                style = "inset:0;display:grid;place-items:center;" if where == "CENTER" else f"left:{x}px;top:{-y}px;"
            if w is root: style = ""
            if w.w: style += f"width:{w.w}px;"
            if w.h: style += f"height:{w.h}px;"
            kind = "root" if w is root else w.kind
            if w.bg: style += f"background:{css(w.bg)};border-color:{css(w.edge)};"
            if w.kind == "Text": style += f"color:{css(w.color)};text-align:{(w.justify or 'left').lower()};"
            if w.kind == "Texture" and not str(w.texture).endswith("Check"): style += f"background:{css(w.color)};"
            words = html.escape(str(w.text)) if w.text and w.kind in ("Text", "EditBox") else ""
            if w.kind == "Texture" and str(w.texture).endswith("Check"): words = "\u2714"
            inner = "".join(node(c) for c in widgets if c.parent is not None and same(c.parent, w))
            return f'<div class="{kind} {w.font or ""}" style="{style}">{words}{inner}</div>'
        same = lua.eval("rawequal")
        return node(root)
    page = """<meta charset=utf-8><style>body{margin:0;padding:24px;background:#2b3a2a;display:grid;grid-template-columns:640px 640px;gap:24px;width:1304px;font:14px "Liberation Sans",Arial}
    div{position:absolute;box-sizing:border-box;border:0 solid}.root{position:relative;border-width:1px}.Button,.EditBox{border-width:1px;border-radius:var(--r)}
    .Text{white-space:nowrap}.Text[style*="width:"]{white-space:normal}.EditBox{padding:3px 8px;overflow:hidden;white-space:nowrap;color:#fff}
    .GameFontHighlightSmall{font-size:12px}.GameFontNormalLarge{font-size:19px}.classic{--r:4px;font-family:"Liberation Serif",serif}.classic .root{border:7px ridge #8a7a55;border-radius:8px;background:#14110d!important;border-color:#8a7a55!important}.modern{--r:0}.wrap{position:relative}.Texture{color:#ffd100;font-size:20px;line-height:22px;text-align:center}</style>"""
    for name, build in (("classic", 16001), ("modern", 120007)):
        for tab in TABS:
            client = start(f'client="{LANG}" ')
            page += f'<div class="wrap {name}">{draw(client, client.globals().ns.L(tab), build, EXTRA)}</div>'
    pathlib.Path(sys.argv[sys.argv.index("--html") + 1]).write_text(page)

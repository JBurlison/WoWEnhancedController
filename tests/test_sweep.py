"""Forever hardware-click contract fixtures; gamepad events are simulated."""
import unittest
import test_radial as fixture


class SweepTests(unittest.TestCase):
    def setUp(self):
        self.env = fixture.RadialTests()
        self.env.load_addon(settings_model=True)
        self.run_lua('''
            R=W.Radial; f=R.frame; b=R.dispatch
            function edge(command,down) b:GetScript("OnClick")(b,command,down) end
            function point(x,y) HOST.pad.sticks={{x=0,y=0,len=0},{x=x,y=y,len=math.sqrt(x*x+y*y)}} end
            function macro(mode) local m=_G["WoWEnhancedControllerWheel"..mode];m:GetScript("OnClick")(m,"LeftButton",false) end
        ''')

    def run_lua(self, source):
        self.env.run_lua(source)

    def test_solo_target_from_binding_or_macro_immediately_selects_self(self):
        self.run_lua('''
            for i=1,4 do HOST.units["party"..i]=nil end
            R:Rebuild()
            HOST.settings.WEC_RADIAL_behavior:SetValue("target")
            W.RadialData.Init()
            assert(W.db.radial.behavior=="target")
            HOST.combat=true
            edge("Toggle",true)
            assert(#HOST.actions==0 and not f:IsShown())
            edge("Toggle",false);edge("Toggle",false)
            assert(#HOST.actions==1 and HOST.actions[1].kind=="target" and UnitName("target")=="You")
            assert(not f:IsShown() and not next(f.binds))
            macro("Classic");assert(f:GetAttribute("stage")=="spells")
            macro("Target");assert(not f:IsShown() and #HOST.actions==2 and HOST.actions[2].unit=="player")
            macro("Toggle");assert(#HOST.actions==3 and not f:IsShown())
            f:RunAttribute("op-invalidate");macro("Target");assert(#HOST.actions==3)
            HOST.combat=false;R:Rebuild()
            R:Open();assert(f:IsShown() and f:GetAttribute("selected")==1)
            HOST.WheelPress("Confirm");assert(#HOST.actions==4 and not f:IsShown())
            W.db.radial.enabled=false;R:SyncOwnership();macro("Target");assert(#HOST.actions==4)
        ''')

    def test_party_target_stick_release_selects_once_and_closes(self):
        self.run_lua('''
            HOST.combat=true;HOST.WheelPress("Target")
            assert(f:GetAttribute("stage")=="root" and f:GetAttribute("count")==5)
            assert(not R.sweepSurface:IsShown() and R.selectLabel:GetText()=="Target")
            HOST.StickEdge("PADRSTICKRIGHT",true,1,0)
            assert(#HOST.actions==0 and UnitName("target")=="Stoneguard")
            HOST.StickEdge("PADRSTICKRIGHT",false,0,0)
            edge("PADRSTICKRIGHT",false)
            assert(#HOST.actions==1 and HOST.actions[1].kind=="target" and HOST.actions[1].unit=="party2")
            assert(UnitName("target")=="Thorne" and not f:IsShown() and not next(f.binds))
            macro("Target");HOST.WheelPress("Back");assert(#HOST.actions==1 and not f:IsShown())
            macro("Target");HOST.units.party1=nil;HOST.WheelPress("LeftButton",2)
            assert(#HOST.actions==1 and f:IsShown())
            f:RunAttribute("op-invalidate");edge("Confirm",false)
            assert(#HOST.actions==1 and W.db.radial.behavior=="sweep")
        ''')

    def test_raid_target_keeps_group_selection_and_back_then_targets_member(self):
        self.run_lua('''
            HOST.Raid()
            for i=6,10 do HOST.units["raid"..i]=nil end
            R:Rebuild();HOST.combat=true;macro("Target")
            assert(f:GetAttribute("stage")=="root" and R.selectLabel:GetText()=="Select")
            HOST.WheelPress("LeftButton",2);assert(f:GetAttribute("stage")=="root")
            HOST.WheelPress("LeftButton",3)
            assert(#HOST.actions==0 and f:GetAttribute("stage")=="members" and f:GetAttribute("count")==5)
            HOST.WheelPress("BackDpad");assert(f:GetAttribute("stage")=="root" and #HOST.actions==0)
            HOST.WheelPress("LeftButton",3)
            HOST.WheelPress("LeftButton",4)
            assert(#HOST.actions==1 and HOST.actions[1].kind=="target" and HOST.actions[1].unit=="raid14")
            assert(UnitName("target")=="Member14" and not f:IsShown())
        ''')

    def test_movement_during_trigger_hold_and_camera_handoff(self):
        self.run_lua('''
            assert(not f:IsGamePadStickEnabled() and not f:GetScript("OnGamepadStick"))
            HOST.combat=true;macro("Sweep")
            point(.95,.31);HOST.pad.sticks[1]={x=0,y=1,len=1}
            assert(HOST.Axis("Movement",0,1) and not HOST.Axis("Camera",.95,.31))
            edge("ConfirmTrigger",true);point(0,1);HOST.pad.sticks[1]={x=-1,y=0,len=1}
            assert(HOST.Axis("Movement",-1,0) and not HOST.Axis("Camera",0,1))
            edge("ConfirmTrigger",false);assert(#HOST.actions==1 and HOST.actions[1].unit=="party1")
            macro("Sweep");assert(HOST.Axis("Camera",0,1) and HOST.Axis("Movement",-1,0))
            HOST.combat=false;W.db.radial.enabled=false;R:SyncOwnership();assert(HOST.Axis("Camera",0,1))
            W.db.radial.enabled=true;R:SyncOwnership();assert(HOST.Axis("Camera",0,1))
        ''')

    def test_default_held_cast_once_and_independent_macro_openers(self):
        self.run_lua('''
            assert(W.db.radial.behavior=="sweep")
            HOST.combat=true;HOST.WheelPress("Toggle")
            assert(f:GetAttribute("dual") and R.sweepSurface:IsShown())
            point(.95,.31);edge("ConfirmTrigger",true)
            assert(f:GetAttribute("member")==2 and #HOST.actions==0)
            edge("ConfirmDpad",false);edge("KeyConfirmTrigger",false)
            assert(f:GetAttribute("sweep-button")=="ConfirmTrigger" and #HOST.actions==0)
            point(0,1);edge("ConfirmTrigger",false);edge("ConfirmTrigger",false)
            assert(#HOST.actions==1 and HOST.actions[1].unit=="party1" and HOST.actions[1].spell=="Flash Heal")
            assert(UnitName("target")=="Stoneguard" and f:GetAttribute("stage")=="root")
            macro("Classic");assert(f:IsShown() and f:GetAttribute("mode")=="classic" and not R.sweepSurface:IsShown())
            macro("Sweep");assert(f:IsShown() and f:GetAttribute("dual"))
            macro("Sweep");assert(not f:IsShown())
            HOST.combat=false;HOST.settings.WEC_RADIAL_behavior:SetValue("classic")
            macro("Toggle");assert(f:GetAttribute("mode")=="classic")
            macro("Sweep");assert(f:GetAttribute("dual") and W.db.radial.behavior=="classic")
        ''')

    def test_solo_top_spell_highlights_and_casts_without_stick_button_events(self):
        self.run_lua('''
            for i=1,4 do HOST.units["party"..i]=nil end
            R:Rebuild();macro("Sweep")
            assert(f:GetAttribute("stage")=="spells" and f:GetAttribute("member")==1)
            assert(not R.sweepLayer.inner:IsShown() and not R.sweepLayer.members[1]:IsShown())
            assert(R.backLabel:GetText()=="Close" and #HOST.actions==0)
            for attempt=1,2 do
                point(0,1);edge("ConfirmTrigger",true);R:Paint()
                assert(R.highlight:IsShown() and R.title:GetText()=="Flash Heal","top highlight on hold")
                if attempt==2 then
                    point(.71,.71);R:Paint()
                    assert(R.highlight:IsShown() and R.title:GetText()~="Flash Heal")
                    point(0,-1);R:Paint();assert(not R.highlight:IsShown(),"empty slot")
                    point(-.02,.99);R:Paint()
                    assert(R.highlight:IsShown() and R.title:GetText()=="Flash Heal","return to top")
                end
                assert(#HOST.actions==attempt-1,"aiming must not cast")
                edge("ConfirmTrigger",false);edge("ConfirmTrigger",false)
                assert(#HOST.actions==attempt and HOST.actions[attempt].spell=="Flash Heal")
                assert(HOST.actions[attempt].unit=="player" and UnitName("target")=="Stoneguard")
                assert(f:GetAttribute("stage")=="spells" and f:GetAttribute("member")==1)
            end
            edge("ConfirmTrigger",true);HOST.WheelPress("BackDpad");edge("ConfirmTrigger",false)
            assert(not f:IsShown() and #HOST.actions==2)
        ''')

    def test_solo_classic_and_group_transitions(self):
        self.run_lua('''
            local ally=HOST.units.party1
            for i=1,4 do HOST.units["party"..i]=nil end
            R:Rebuild();HOST.combat=true;macro("Classic")
            assert(f:GetAttribute("stage")=="spells" and #HOST.actions==0)
            HOST.WheelPress("LeftButton",1)
            assert(#HOST.actions==1 and HOST.actions[1].unit=="player" and UnitName("target")=="Stoneguard")
            HOST.WheelPress("Back");assert(not f:IsShown() and not next(f.binds))
            HOST.combat=false

            -- A party can exist before the other units appear in the snapshot.
            HOST.grouped=true;R:Rebuild();macro("Classic")
            assert(f:GetAttribute("stage")=="root" and not f:GetAttribute("member"))
            HOST.units.party1=ally;R:Rebuild();macro("Sweep")
            assert(f:GetAttribute("stage")=="root" and R.sweepLayer.members[2]:IsShown())
            HOST.Raid();macro("Classic");assert(f:GetAttribute("stage")=="root" and f:GetAttribute("count")==8)
            HOST.raid=false;HOST.grouped=false;HOST.units.party1=nil;R:Rebuild()
            HOST.settings.WEC_RADIAL_afterAction:SetValue("close")
            macro("Classic");HOST.WheelPress("LeftButton",1)
            assert(not f:IsShown() and #HOST.actions==2 and HOST.actions[2].unit=="player")
        ''')

    def test_stale_neutral_and_empty_releases(self):
        self.run_lua('''
            macro("Sweep")
            for _,cancel in ipairs({"neutral","empty","back","switch","roster","device"}) do
                if not f:IsShown() then R:Rebuild();macro("Sweep") end
                point(0,1);edge("ConfirmTrigger",true);point(.7,.7)
                if cancel=="neutral" then point(0,0)
                elseif cancel=="empty" then point(0,-1)
                elseif cancel=="back" then HOST.WheelPress("Back")
                elseif cancel=="switch" then macro("Classic")
                elseif cancel=="roster" then f:RunAttribute("op-invalidate")
                else HOST.combat=true; R:InputChanged(); HOST.combat=false end
                edge("ConfirmTrigger",false);assert(#HOST.actions==0,cancel)
                R:Close()
            end
        ''')

    def test_mouse_drag_keyboard_scopes_and_raid_pages(self):
        self.run_lua('''
            local D=W.RadialData;D.AddPage();D.Save(4,{kind="spell",value="139",label="Renew",page=-1,slot=3})
            HOST.Raid();macro("Sweep");assert(not f:GetAttribute("dual"))
            HOST.WheelPress("LeftButton",2);assert(f:GetAttribute("dual"))
            local surface=R.sweepSurface
            function surface:GetMousePosition()return self.mx,self.my end
            surface.mx,surface.my=.7,.56
            local click=surface:GetScript("OnClick");click(surface,"LeftButton",true)
            assert(f:GetAttribute("member")==7)
            HOST.WheelPress("PagePrevious");surface.mx,surface.my=.9,.5;click(surface,"LeftButton",false)
            assert(#HOST.actions==1 and HOST.actions[1].unit=="raid7" and f:GetAttribute("group")==2)
            R:Close()
            local B=W.ControlBindings;assert(B.Assign("wheel",B.wheel[1],"key","F8"))
            assert(B.Assign("text",{"symbols"},"key","F8"))
            assert(W.Input.reverse.F8=="symbols")
            assert(not B.Assign("wheel",B.wheel[2],"key","F8"))
            HOST.raid=false;R:Rebuild();macro("Sweep");assert(f.binds.F8[2]=="KeyConfirmTrigger")
            point(.95,.31);edge("KeyConfirmTrigger",true);point(0,1);edge("ConfirmTrigger",false)
            assert(#HOST.actions==1);edge("KeyConfirmTrigger",false)
            assert(#HOST.actions==2 and HOST.actions[2].unit=="party1")
            R:Close();assert(not next(f.binds))
            local k=W.Keyboard;k:Open(HOST.Field("ChatFrame1EditBox",""));W.Input:Acquire(true)
            assert(W.KeyboardBindings.owner.binds.F8 and not W.KeyboardBindings.owner.binds["ALT-F8"])
        ''')

    def test_fresh_mouse_drag_recovers_after_lost_release(self):
        self.run_lua('''
            macro("Sweep")
            local surface=R.sweepSurface
            function surface:GetMousePosition()return self.mx,self.my end
            local click=surface:GetScript("OnClick")
            surface.mx,surface.my=.69,.56;click(surface,"LeftButton",true)
            assert(f:GetAttribute("member")==2)
            surface.mx,surface.my=.5,.71;click(surface,"LeftButton",true)
            assert(#HOST.actions==0 and f:GetAttribute("member")==1)
            surface.my=.89;click(surface,"LeftButton",false)
            assert(#HOST.actions==1 and HOST.actions[1].unit=="player")
        ''')

    def test_keyboard_capture_accepts_modifier_then_base_key(self):
        self.run_lua('''
            local O=W.Options;O.OpenBindings();local editor=O.bindingEditor
            local row
            for _,entry in ipairs(editor.rows) do
                if entry.scope=="wheel" and entry.data and entry.data[1]=="ConfirmTrigger" then row=entry;break end
            end
            row.cells[1].action();assert(O.bindingCapture)
            IsControlKeyDown=function()return true end
            local down,up=editor:GetScript("OnKeyDown"),editor:GetScript("OnKeyUp")
            down(editor,"LCTRL");down(editor,"F8");up(editor,"F8");up(editor,"LCTRL")
            assert(not O.bindingCapture and not editor.keyHeld)
            assert(W.ControlBindings.Get("wheel",row.data,"key")=="CTRL-F8")
        ''')

    def test_global_columns_preserve_other_keys_and_scope(self):
        self.run_lua('''
            local B=W.ControlBindings;local row=B.general[2];local keys={F9=row[1],PAD5=row[1],F1="TOGGLEHELP"}
            assert(not B.IsPad("NUMPAD1") and not B.IsPad("CTRL-NUMPAD4") and B.IsPad("ALT-PAD1"))
            C_KeyBindings={GetBindingContextForAction=function() return 9 end}
            function GetBindingKey(id,_,ctx) assert(ctx==9);local t={};for k,v in pairs(keys) do if v==id then t[#t+1]=k end end;return unpack(t) end
            function GetBindingAction(key)return keys[key] or "" end
            function SetBinding(key,action,ctx) assert(ctx==9);if key=="F12" then return false end;keys[key]=action;return true end
            function GetCurrentBindingSet()return 2 end
            function SaveBindings(n)assert(n==2) end
            assert(B.Get("general",row,"key")=="F9" and B.Get("general",row,"pad")=="PAD5")
            assert(not B.Assign("general",row,"key","F1") and keys.F1=="TOGGLEHELP")
            assert(not B.Assign("general",row,"key","F12") and keys.F9==row[1])
            assert(B.Assign("general",row,"key","F10") and not keys.F9 and keys.F10==row[1] and keys.PAD5==row[1])
            assert(B.Assign("general",row,"pad","") and not keys.PAD5 and keys.F10==row[1])
            assert(B.ResetGeneral() and not keys.F10 and keys.F1=="TOGGLEHELP" and W.db.radial.defaultR3)
        ''')

    def test_sweep_highlight_scales_with_ring_diameter_and_resets_in_classic(self):
        self.run_lua('''
            local pos = {}
            local origSetPoint = R.highlight.SetPoint
            function R.highlight:SetPoint(point, x, y)
                pos.point, pos.x, pos.y = point, x, y
                return origSetPoint(self, point, x, y)
            end
            local function near(a, b) return math.abs(a - b) < 1e-6 end
            for i=1,4 do HOST.units["party"..i]=nil end
            R:Rebuild(); macro("Sweep")
            point(0, 1); R:Paint()
            local dualDiameter = W.db.radial.size * 1.16
            assert(R.highlight:IsShown() and near(R.ring:GetWidth(), dualDiameter))
            assert(near(R.highlight:GetWidth(), dualDiameter * 169 / 540))
            assert(near(R.highlight:GetHeight(), dualDiameter * 165 / 540))
            assert(near(pos.x, 0) and near(pos.y, dualDiameter * 150 / 540))

            -- Switching back to Classic resets both ring and highlight to 1.0x.
            macro("Classic"); R.hover = 1; R:Paint()
            local classicDiameter = W.db.radial.size
            assert(R.highlight:IsShown() and near(R.ring:GetWidth(), classicDiameter))
            assert(near(R.highlight:GetWidth(), classicDiameter * 169 / 540))
            assert(near(R.highlight:GetHeight(), classicDiameter * 165 / 540))
            assert(near(pos.x, 0) and near(pos.y, classicDiameter * 150 / 540))
        ''')

"""Bank/mail contextual controller shortcut and inline prompt contracts.

Native transfers are recorded, not emulated; client permissions need WoW.
"""
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET
import test_radial as fixture

ROOT = Path(__file__).resolve().parents[1]


class QuickMoveTests(unittest.TestCase):
    def setUp(self):
        self.env = fixture.RadialTests()
        self.env.load_addon(settings_model=True)
        binding = next(b for b in ET.parse(ROOT / 'WoWEnhancedController/Bindings.xml').getroot()
                       if b.attrib['name'] == 'WEC_QUICK_MOVE')
        self.assertEqual(binding.attrib['runOnUp'], 'true')
        self.env.lua.globals().QuickMoveBinding = self.env.lua.execute(
            'return function(keystate)\n' + binding.text + '\nend')
        self.run_lua('''
            Constants=Constants or {};Constants.InventoryConstants={NumBagSlots=4,NumReagentBagSlots=1}
            Enum.BankType={Character=0,Account=2}
            BankFrame=CreateFrame("Frame","BankFrame",UIParent);BankFrame:Hide()
            MailFrame=CreateFrame("Frame","MailFrame",UIParent);MailFrame:Hide()
            SendMailFrame=CreateFrame("Frame","SendMailFrame",MailFrame);SendMailFrame:Hide()
            OpenMailFrame=CreateFrame("Frame","OpenMailFrame",MailFrame);OpenMailFrame:Hide()
            SendMailNameEditBox=HOST.Field("SendMailNameEditBox","",false,SendMailFrame)
            InboxFrame={openMailID=1};HOST.bankType=0;HOST.canBank=true
            function BankFrame:GetActiveBankType()return HOST.bankType end
            C_Bank={CanUseBank=function(t)return HOST.canBank end}
            HOST.moves={};HOST.mailSwitches=0;HOST.inbox={};HOST.outgoing={};HOST.items={}
            HOST.items[0]={[1]={hyperlink="|Hitem:2589|h[Linen]|h",stackCount=10,iconFileID=123,guid="linen-1"}}
            HOST.items[6]={[1]={hyperlink="|Hitem:2592|h[Wool]|h",stackCount=5,iconFileID=124,guid="wool-1"}}
            C_Container={GetContainerItemInfo=function(b,s)return HOST.items[b]and HOST.items[b][s]end,
                UseContainerItem=function(...)HOST.moves[#HOST.moves+1]={...}end}
            ItemLocation={CreateFromBagAndSlot=function(_,b,s)return {bag=b,slot=s}end}
            C_Item={GetItemGUID=function(loc)local i=C_Container.GetContainerItemInfo(loc.bag,loc.slot);return i and i.guid end}
            Item={CreateFromItemGUID=function(_,guid)return {guid=guid}end}
            GetCursorInfo=function()return HOST.cursor end
            SpellIsTargeting=function()return HOST.targeting end
            SmartNavigation={
                GetCurrentButton=function()return HOST.selected end,
                SelectButton=function(self,button)HOST.selected=button end,
            }
            GetMouseFoci=function()return HOST.mouse and {HOST.mouse}or {}end
            GetBindingKey=function(action)
                if action=="WEC_QUICK_MOVE" then return HOST.moveKey,HOST.moveKey2 end
            end
            function HOST.MoveEvent(event)W.QuickMove.driver:GetScript("OnEvent")(W.QuickMove.driver,event)end
            function HOST.MoveTick()W.QuickMove.driver:GetScript("OnUpdate")(W.QuickMove.driver,.11)end
            function HOST.ShortcutEdge(key,down)
                local q=W.QuickMove
                local binding=q.inputOwner and q.inputOwner.binds and q.inputOwner.binds[key]
                if not binding then return false end
                local button=_G[binding[1]]
                button:GetScript("OnClick")(button,binding[2],down)
                return true
            end
            function HOST.ShortcutPress(key)
                key=key or W.QuickMove.boundKey or "PAD3"
                HOST.ShortcutEdge(key,true);HOST.ShortcutEdge(key,false)
            end
            function HOST.MovePress()QuickMoveBinding("down");QuickMoveBinding("up")end
            HOST.bagButton=CreateFrame("ItemButton",nil,UIParent)
            HOST.bagButton.buttonContext="ButtonContext_ContainerFrameItemButton"
            function HOST.bagButton:GetBagID()return 0 end
            function HOST.bagButton:GetID()return 1 end
            HOST.bankButton=CreateFrame("ItemButton",nil,BankFrame)
            function HOST.bankButton:GetBankTabID()return 6 end
            function HOST.bankButton:GetContainerSlotID()return 1 end
            HOST.inboxButton=CreateFrame("ItemButton",nil,OpenMailFrame)
            function HOST.inboxButton:GetID()return 1 end
            OpenMailFrame.OpenMailAttachments={HOST.inboxButton}
            HOST.sendButton=CreateFrame("Button",nil,SendMailFrame)
            function HOST.sendButton:GetID()return 1 end
            SendMailFrame.SendMailAttachments={HOST.sendButton}
            function MailFrameTab_OnClick(_,id)
                assert(id==2);HOST.mailSwitches=HOST.mailSwitches+1
                OpenMailFrame:Hide();SendMailFrame:Show()
                SendMailNameEditBox:SetFocus()
            end
            function GetInboxItemLink(m,s)return HOST.inbox.link end
            function GetInboxItem(m,s)return "Attachment",5,125,HOST.inbox.count end
            function GetInboxHeaderInfo(m)return nil,nil,"Sender","Subject",0,HOST.inbox.cod or 0 end
            function GetSendMailItemLink(s)return HOST.outgoing.link end
            function GetSendMailItem(s)return "Outgoing",5,126,HOST.outgoing.count end
            function ClickSendMailItemButton(slot,remove)HOST.removed={slot,remove}end
            function OpenMailAttachment_OnClick(button,slot)
                if HOST.inbox.cod then HOST.codPrompt=true else HOST.taken={InboxFrame.openMailID,slot}end
            end
            function StaticPopup_Show(name,a,b,data)HOST.popup={name=name,data=data}end
            function BankUtil_IsAccountBankDepositRefundable(loc)return HOST.refundable end
            function SendMail()error("Quick move must not send mail")end
            function DeleteInboxItem()error("Quick move must not delete mail")end
            function HOST.OpenBank()
                MailFrame:Hide();BankFrame:Show();HOST.MoveEvent("BANKFRAME_OPENED")
                HOST.selected=HOST.bagButton;HOST.MoveTick()
            end
            function HOST.OpenMail()
                BankFrame:Hide();MailFrame:Show();HOST.MoveEvent("MAIL_SHOW")
                HOST.selected=HOST.bagButton;HOST.MoveTick()
            end
            -- Track anchors on the prompt frame so tests verify slot attachment.
            local setPoint=W.QuickMove.prompt.SetPoint
            function W.QuickMove.prompt:SetPoint(point,rel,relPoint,x,y)
                self.anchor={point,rel,relPoint,x,y}
                return setPoint(self,point,rel,relPoint,x,y)
            end
        ''')

    def run_lua(self, code):
        self.env.run_lua(code)

    def test_contextual_controller_shortcut_moves_between_bank_and_bags_with_inline_prompt(self):
        self.run_lua('''
            assert(W.QuickMove.button==nil and W.QuickMove.prompt and W.QuickMove.prompt:IsObjectType("Frame"))
            HOST.OpenBank()
            local p=W.QuickMove.prompt
            assert(p:IsShown() and p.text:GetText()==W.L["To bank"])
            assert(p.anchor[1]=="TOP" and p.anchor[2]==HOST.bagButton and p.anchor[3]=="BOTTOM")
            assert(p.icon:IsShown() and p.icon.atlas==W.Input:TokenIcon("PAD3"))
            assert(W.QuickMove.boundKey=="PAD3" and W.QuickMove.inputOwner.binds.PAD3)
            HOST.ShortcutPress("PAD3")
            assert(#HOST.moves==1 and HOST.moves[1][1]==0 and HOST.moves[1][2]==1)
            assert(HOST.moves[1][4]==Enum.BankType.Character and HOST.moves[1][5]==false)
            assert(not p:IsShown() and not W.QuickMove.boundKey and not next(W.QuickMove.inputOwner.binds))
            HOST.bankType=Enum.BankType.Account;HOST.MoveTick();HOST.ShortcutPress("PAD3")
            assert(HOST.moves[2][4]==Enum.BankType.Account)
            HOST.selected=HOST.bankButton;HOST.MoveTick()
            assert(p:IsShown() and p.text:GetText()==W.L["To bags"])
            assert(p.anchor[2]==HOST.bankButton)
            HOST.ShortcutPress("PAD3")
            assert(#HOST.moves==3 and HOST.moves[3][1]==6 and HOST.moves[3][4]==nil)
        ''')

    def test_mail_attaches_from_bags_but_keeps_native_controls_on_mail_slots(self):
        self.run_lua('''
            HOST.OpenMail();assert(not SendMailFrame:IsShown())
            local p=W.QuickMove.prompt
            assert(p:IsShown() and p.text:GetText()==W.L["To mail"] and W.QuickMove.boundKey=="PAD3")
            HOST.ShortcutPress("PAD3")
            assert(#HOST.moves==1 and HOST.mailSwitches==1 and SendMailFrame:IsShown())
            assert(not SendMailNameEditBox:HasFocus())
            -- Mail attachment slots must NOT steal PAD3 (native Send / Reply).
            HOST.outgoing={link="|Hitem:2589|h[Linen]|h",count=10}
            HOST.selected=HOST.sendButton;HOST.MoveTick()
            assert(not p:IsShown() and not W.QuickMove.boundKey and not next(W.QuickMove.inputOwner.binds))
            assert(not HOST.ShortcutEdge("PAD3",true) and HOST.removed==nil)
            OpenMailFrame:Show();HOST.inbox={link="|Hitem:5|h[Inbox]|h",count=2}
            HOST.selected=HOST.inboxButton;HOST.MoveTick()
            assert(not p:IsShown() and not W.QuickMove.boundKey)
            assert(not HOST.ShortcutEdge("PAD3",true) and HOST.taken==nil)
        ''')

    def test_mouse_mode_hides_prompt_while_manual_keyboard_binding_still_works(self):
        self.run_lua('''
            HOST.OpenBank();assert(W.QuickMove.prompt:IsShown() and W.QuickMove.boundKey=="PAD3")
            HOST.mode=0;HOST.mouse=HOST.bagButton
            HOST.MoveEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
            assert(not W.QuickMove.prompt:IsShown() and not W.QuickMove.boundKey and not next(W.QuickMove.inputOwner.binds))
            HOST.MovePress();assert(#HOST.moves==1)
            HOST.OpenMail();HOST.mode=0;OpenMailFrame:Show()
            HOST.inbox={link="|Hitem:5|h[Inbox]|h",count=2};HOST.mouse=HOST.inboxButton
            HOST.MovePress();assert(HOST.taken[1]==1 and HOST.taken[2]==1)
            HOST.taken=nil;HOST.inbox.cod=100;HOST.MovePress();assert(HOST.codPrompt and HOST.taken==nil)
            OpenMailFrame:Hide();SendMailFrame:Show()
            HOST.outgoing={link="|Hitem:2589|h[Linen]|h",count=10};HOST.mouse=HOST.sendButton
            HOST.MovePress();assert(HOST.removed[1]==1 and HOST.removed[2]==true)
        ''')

    def test_native_refundable_account_bank_confirmation_is_retained(self):
        self.run_lua('''
            HOST.OpenBank();HOST.bankType=2;HOST.refundable=true;HOST.MoveTick();HOST.ShortcutPress("PAD3")
            assert(#HOST.moves==0 and HOST.popup.name=="ACCOUNT_BANK_DEPOSIT_NO_REFUND_CONFIRM")
            assert(HOST.popup.data.itemToDeposit.guid=="linen-1")
        ''')

    def test_recycled_identical_item_changed_stack_tab_focus_and_preheld_key_reject_release(self):
        self.run_lua('''
            -- Pre-held button when moving onto an item must not fire on release.
            HOST.keys.PAD3=true;HOST.OpenBank()
            assert(W.QuickMove.waitForUp=="PAD3")
            HOST.keys.PAD3=false;HOST.ShortcutEdge("PAD3",false);assert(#HOST.moves==0)
            -- Orphan release without press does nothing.
            HOST.ShortcutEdge("PAD3",false);assert(#HOST.moves==0)
            -- Recycled item GUID replacement rejects release.
            HOST.ShortcutEdge("PAD3",true);HOST.items[0][1].guid="identical-replacement";HOST.ShortcutEdge("PAD3",false)
            assert(#HOST.moves==0)
            -- Stack count change rejects release.
            HOST.MoveTick();HOST.ShortcutEdge("PAD3",true);HOST.items[0][1].stackCount=9;HOST.ShortcutEdge("PAD3",false)
            assert(#HOST.moves==0)
            -- Active bank tab change rejects release.
            HOST.MoveTick();HOST.ShortcutEdge("PAD3",true);HOST.bankType=2;HOST.ShortcutEdge("PAD3",false)
            assert(#HOST.moves==0)
            -- Sliding focus to another item while held rejects release.
            HOST.MoveTick();HOST.ShortcutEdge("PAD3",true);HOST.selected=HOST.bankButton;HOST.ShortcutEdge("PAD3",false)
            assert(#HOST.moves==0)
            -- Overlapping / repeated down events still move at most once.
            HOST.MoveTick();HOST.ShortcutEdge("PAD3",true);HOST.ShortcutEdge("PAD3",true)
            HOST.ShortcutEdge("PAD3",false);HOST.ShortcutEdge("PAD3",false)
            assert(#HOST.moves==1)
        ''')

    def test_close_inventory_update_disconnect_mode_change_and_combat_cancel_and_clear_bindings(self):
        self.run_lua('''
            for _,event in ipairs({"BANKFRAME_CLOSED","BAG_UPDATE_DELAYED","GAME_PAD_DISCONNECTED","INPUT_DEVICE_INTERFACE_TRANSITION"})do
                HOST.OpenBank();HOST.ShortcutEdge("PAD3",true);HOST.MoveEvent(event);HOST.ShortcutEdge("PAD3",false)
                assert(#HOST.moves==0)
            end
            HOST.OpenBank();HOST.ShortcutEdge("PAD3",true);HOST.mode=0;HOST.ShortcutEdge("PAD3",false);assert(#HOST.moves==0)
            assert(not W.QuickMove.boundKey and not next(W.QuickMove.inputOwner.binds))
            HOST.mode=1;HOST.OpenBank()
            local owner=W.QuickMove.inputOwner
            HOST.combat=true
            local body=owner:GetAttribute("_onstate-quickmove-combat")
            local callback=assert(loadstring("return function(self,newstate) "..body.." end"))()
            callback(owner,"blocked")
            assert(not W.QuickMove.boundKey and not W.QuickMove.prompt:IsShown() and not next(owner.binds))
            HOST.combat=false
        ''')

    def test_combat_cursor_spell_targeting_locked_windows_and_disabled_do_not_use_item(self):
        self.run_lua('''
            HOST.OpenBank()
            for _,key in ipairs({"combat","cursor","targeting"})do
                HOST[key]=true;HOST.MoveTick();HOST.ShortcutPress("PAD3")
                assert(not W.QuickMove.prompt:IsShown() and not W.QuickMove.boundKey and #HOST.moves==0);HOST[key]=nil
            end
            HOST.items[0][1].isLocked=true;HOST.MoveTick();HOST.ShortcutPress("PAD3");assert(#HOST.moves==0)
            HOST.items[0][1].isLocked=false;HOST.canBank=false;HOST.MoveTick();HOST.ShortcutPress("PAD3");assert(#HOST.moves==0)
            HOST.canBank=true;W.db.quickMove=false;HOST.MoveTick();HOST.ShortcutPress("PAD3");assert(#HOST.moves==0)
            W.db.quickMove=true;MailFrame:Show();HOST.MoveEvent("MAIL_SHOW");HOST.MoveTick();HOST.ShortcutPress("PAD3");assert(#HOST.moves==0)
            MailFrame:Hide();HOST.MoveTick();HOST.ShortcutEdge("PAD3",true);HOST.combat=true;HOST.ShortcutEdge("PAD3",false)
            assert(#HOST.moves==0)
            HOST.combat=false;BankFrame:Hide();HOST.MoveTick();HOST.ShortcutPress("PAD3");assert(#HOST.moves==0)
            HOST.OpenBank();W.Launcher:Open("launcher");HOST.MoveTick()
            assert(not W.QuickMove.prompt:IsShown() and not W.QuickMove.boundKey)
            W.Launcher:Close()
        ''')

    def test_mail_send_lock_empty_slots_and_unrelated_buttons_release_shortcut(self):
        self.run_lua('''
            HOST.OpenMail();HOST.MoveEvent("MAIL_LOCK_SEND_ITEMS");HOST.MoveTick();HOST.ShortcutPress("PAD3");assert(#HOST.moves==0)
            HOST.MoveEvent("MAIL_UNLOCK_SEND_ITEMS");HOST.MoveTick();HOST.ShortcutPress("PAD3");assert(#HOST.moves==1)
            HOST.selected=HOST.bagButton;HOST.items[0][1]=nil;HOST.MoveTick()
            assert(not W.QuickMove.prompt:IsShown() and not W.QuickMove.boundKey)
            HOST.OpenBank();HOST.selected=CreateFrame("Button",nil,UIParent);HOST.MoveTick()
            assert(not W.QuickMove.prompt:IsShown() and not W.QuickMove.boundKey)
        ''')

    def test_binding_editor_remapping_unbinding_reset_styles_and_persistence(self):
        self.run_lua('''
            local B=W.ControlBindings
            local row=B.general[#B.general]
            assert(row[1]=="WEC_QUICK_MOVE")
            local native={K="WEC_QUICK_MOVE",PAD5="WEC_QUICK_MOVE"}
            function GetBindingKey(action)
                if action=="WEC_QUICK_MOVE" then
                    if HOST.moveKey or HOST.moveKey2 then return HOST.moveKey,HOST.moveKey2 end
                    local t={};for k,v in pairs(native) do if v==action then t[#t+1]=k end end;table.sort(t);return unpack(t)
                end
            end
            function SetBinding(key,action) native[key]=action; return true end
            function GetCurrentBindingSet() return 2 end
            function SaveBindings(n) assert(n==2) end
            assert(W.db.quickMove and W.db.quickMoveButton=="PAD3" and HOST.settings.WEC_quickMove)
            -- Legacy native gamepad binding is surfaced until remapped, then cleared without touching keyboard slot.
            assert(B.Get("general",row,"pad")=="PAD5" and B.Get("general",row,"key")=="K")
            assert(B.Assign("general",row,"pad","PAD3"))
            assert(native.PAD5==nil and native.K=="WEC_QUICK_MOVE" and B.Get("general",row,"pad")=="PAD3")
            -- PlayStation style renders Square icon matching the user's screenshot.
            W.db.style="PlayStation";W.Input:Refresh();HOST.OpenBank()
            assert(W.QuickMove.prompt.icon.atlas=="gamepad-ps-buttonsquare-normal")
            -- Remapping in Controller Bindings updates contextual shortcut and prompt without native global conflicts.
            local ok,err=B.Assign("general",row,"pad","PADDUP")
            assert(not ok and err==W.L["D-pad directions are reserved for navigation."])
            assert(B.Assign("general",row,"pad","PADLSTICK"))
            assert(W.db.quickMoveButton=="PADLSTICK" and B.Get("general",row,"pad")=="PADLSTICK")
            HOST.MoveTick()
            assert(W.QuickMove.boundKey=="PADLSTICK" and W.QuickMove.prompt.icon.atlas==W.Input:TokenIcon("PADLSTICK"))
            HOST.ShortcutPress("PADLSTICK");assert(#HOST.moves==1)
            -- Unbinding hides the prompt and leaves no override bound.
            assert(B.Assign("general",row,"pad",""))
            HOST.MoveTick()
            assert(not W.QuickMove.prompt:IsShown() and not W.QuickMove.boundKey)
            -- Resetting restores PAD3 and clears native bindings.
            assert(B.ResetGeneral() and W.db.quickMoveButton=="PAD3" and native.K==nil)
            HOST.MoveTick();assert(W.QuickMove.boundKey=="PAD3" and W.QuickMove.prompt:IsShown())
            -- Explicit native pad key on WEC_QUICK_MOVE overrides default; keyboard key leaves PAD3 active in controller mode.
            HOST.moveKey="K";HOST.MoveTick();assert(W.QuickMove.boundKey=="PAD3")
            HOST.moveKey2="PAD4";HOST.MoveTick()
            assert(W.QuickMove.boundKey=="PAD4" and W.QuickMove.prompt.icon.atlas==W.Input:TokenIcon("PAD4"))
            HOST.moveKey,HOST.moveKey2=nil,nil
            -- Settings disable & SavedVariables normalization.
            HOST.settings.WEC_quickMove:SetValue(false);HOST.MoveTick()
            assert(not W.QuickMove.prompt:IsShown() and not W.QuickMove.boundKey)
            W.InitDB();assert(W.db.quickMove==false and W.db.quickMoveButton=="PAD3")
            W.db.quickMove="invalid";W.db.quickMoveButton="PADDUP";W.InitDB()
            assert(W.db.quickMove==true and W.db.quickMoveButton=="PAD3")
            W.db.quickMoveButton="";W.InitDB();assert(W.db.quickMoveButton=="")
        ''')

    def test_smart_navigation_select_button_hook_tracks_instantly_and_reasserts_override(self):
        self.run_lua('''
            local bindCalls=0
            local origBind=SetOverrideBindingClick
            SetOverrideBindingClick=function(owner,priority,key,name,btn)
                if owner==W.QuickMove.inputOwner then bindCalls=bindCalls+1 end
                return origBind(owner,priority,key,name,btn)
            end
            function hooksecurefunc(tbl,method,hook)
                local orig=tbl[method]
                tbl[method]=function(...) local a,b,c=orig(...); hook(...); return a,b,c end
            end
            HOST.OpenBank()
            assert(W.QuickMove.hookedNav)
            local before=bindCalls
            -- Moving via SmartNavigation:SelectButton updates anchor and re-asserts override immediately without waiting for OnUpdate.
            SmartNavigation:SelectButton(HOST.bankButton)
            assert(W.QuickMove.prompt:IsShown() and W.QuickMove.prompt.anchor[2]==HOST.bankButton)
            assert(W.QuickMove.prompt.text:GetText()==W.L["To bags"] and bindCalls>before)
            -- Selecting an unrelated button hides prompt and clears override immediately.
            SmartNavigation:SelectButton(CreateFrame("Button",nil,UIParent))
            assert(not W.QuickMove.prompt:IsShown() and not W.QuickMove.boundKey)
        ''')


if __name__ == '__main__':
    unittest.main()

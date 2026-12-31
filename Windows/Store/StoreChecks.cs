#if DESKPOND_STORE
using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;

partial class Deskpond {
    void CheckStoreUpdates() {
        Require(storeBuild&&!CanInstall&&File.Exists(View.Asset("../DeskpondStore.dll")),"Store build blocks ZIP installs");
        Menu();
        Require(tray.ContextMenuStrip.Items.Cast<System.Windows.Forms.ToolStripItem>().Any(i=>i.Text=="Check for updates"),"Store tray update button");
        bool Run(bool ok,int result)=>RunStoreUpdate(()=>ok,install=>Task.FromResult(result)).GetAwaiter().GetResult();
        Task<int> Unexpected(bool install)=>throw new Exception("Unexpected Store request");
        bool NoRequest(bool ok)=>RunStoreUpdate(()=>ok,Unexpected).GetAwaiter().GetResult();
        page=4;
        Capture(home,"StoreSettings");
        Require(!Run(true,1)&&!storeReady&&!storeBusy,"Store no update");
        Require(!Run(true,-1)&&!storeReady&&!storeBusy,"Store check error");
        Require(!Run(false,0)&&storeReady&&StoreButton=="Update now","Store offer");
        Capture(home,"StoreOffer");
        Require(!NoRequest(false)&&storeReady,"Store cancel");
        r=new Encounter(s,0,0);
        game.Center();
        Require(!NoRequest(true)&&storeReady,"Store defers during catch");
        game.Shell.Hide();
        string original=Save.FileName;
        Save.FileName=Path.Combine(Environment.CurrentDirectory,"test.txt","save.xml");
        try { Require(!NoRequest(true)&&storeReady&&storeStatus.Contains("save"),"Store save failure stops update"); }
        finally { Save.FileName=original; }
        Require(!Run(true,-1)&&!installing&&!storeReady&&!storeBusy,"Store install failure allows retry");
        Require(!Run(false,0)&&storeReady,"Store recheck");
        int coins=s.Coins;
        s.Coins=321;
        var accepted=RunStoreUpdate(()=>true,install=>{
            Require(install&&installing&&Save.Load().Coins==321,"Store saves before installing");
            Require(!NoRequest(true),"Store blocks duplicate requests");
            Surface();
            ShowRipple(true);
            Require(!spot.IsVisible&&home.IsVisible,"Store defers manual and scheduled ripples during install");
            Start(0);
            Require(!game.IsVisible,"Store blocks new casts during install");
            return Task.FromResult(0);
        }).GetAwaiter().GetResult();
        Require(accepted,"Store exits only after accepted install");
        s.Coins=coins;
        storeReady=false;
        page=0;
    }
}
#endif

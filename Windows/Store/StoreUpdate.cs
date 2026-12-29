#if DESKPOND_STORE
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows;

partial class Deskpond {
    [DllImport("DeskpondStore.dll", ExactSpelling=true)]
    [DefaultDllImportSearchPaths(DllImportSearchPath.AssemblyDirectory | DllImportSearchPath.System32)]
    static extern int DeskpondUpdate(bool install);

    bool storeBusy,storeReady;
    string storeStatus="Updates managed by Microsoft Store";
    string StoreButton=>installing?"Updating…":storeBusy?"Checking…":storeReady?"Update now":"Check for updates";

    async void StoreClick() {
        if(game.IsVisible||storeBusy) return;
        if(!home.IsVisible||page!=4) Open(4);
        bool Confirm()=>MessageBox.Show(home.Shell,
            "Save progress and update Deskpond now? Microsoft Store may close the game. Reopen it from Start after the update.",
            "Deskpond",MessageBoxButton.OKCancel,MessageBoxImage.Information,MessageBoxResult.Cancel)==MessageBoxResult.OK;
        if(await RunStoreUpdate(Confirm,install=>Task.Run(()=>DeskpondUpdate(install)))) Exit();
    }

    async Task<bool> RunStoreUpdate(Func<bool> confirm,Func<bool,Task<int>> request) {
        if(storeBusy||game.IsVisible) return false;
        storeBusy=true;
        try {
            if(storeReady) {
                if(!confirm()||game.IsVisible) return false;
                try { s.Write(); }
                catch(Exception e) when(e is IOException || e is UnauthorizedAccessException || e is InvalidOperationException) {
                    storeStatus="Could not save progress. Update stopped.";
                    return false;
                }
                installing=true;
            }
            storeStatus=installing?"Progress saved. Waiting for Microsoft Store…":"Contacting Microsoft Store…";
            home.InvalidateVisual();
            int result=await request(installing);
            if(result<0) throw new COMException("Store update failed",result);
            if(installing) return true;
            storeReady=result==0;
            storeStatus=storeReady?"A Microsoft Store update is available.":"You’re up to date.";
        } catch(Exception e) when(e is COMException || e is DllNotFoundException ||
            e is BadImageFormatException || e is EntryPointNotFoundException) {
            storeReady=false;
            storeStatus="Couldn’t update. Retry or check Microsoft Store Library.";
        } finally {
            storeBusy=installing=false;
            home.InvalidateVisual();
        }
        return false;
    }
}
#endif

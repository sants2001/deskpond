using System;
using System.Diagnostics;
using System.IO;
using System.Net.Http;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Threading;
using System.Runtime.InteropServices;

partial class Deskpond {
    public class BuildInfo { public string version {get;set;} }
    public class Feed { public BuildInfo windows {get;set;} }
    public class Preferences {
        public bool Disabled;
        public long NextCheck, Snooze;
        public string Latest;
    }
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode)]
    static extern int GetCurrentPackageFullName(ref uint length,IntPtr buffer);
    static bool Packaged() {
        uint length=0;
        return GetCurrentPackageFullName(ref length,IntPtr.Zero)!=15700 ||
            File.Exists(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"MicrosoftGame.config"));
    }
    readonly bool storeBuild=Packaged();
    readonly DispatcherTimer updateClock=new DispatcherTimer{Interval=TimeSpan.FromHours(1)};
    readonly HttpClient client=new HttpClient(new HttpClientHandler{UseCookies=false,AllowAutoRedirect=false}){
        Timeout=TimeSpan.FromSeconds(14),MaxResponseContentBufferSize=16384
    };
    readonly JavaScriptSerializer json=new JavaScriptSerializer{MaxJsonLength=16384};
    static string SettingsFile=>Path.Combine(Path.GetDirectoryName(Save.FileName),"updates.json");
    Preferences settings=new Preferences();
    bool updating,requested;
    string available;

    static string Newer(string next,string installed) {
        if(next==null||!Regex.IsMatch(next,@"\A[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}\z")) throw new FormatException();
        return new Version(next)>new Version(installed)?next:null;
    }
    void StartUpdates() {
        if(storeBuild || testing) return;
        try {
            if(File.Exists(SettingsFile)) settings=json.Deserialize<Preferences>(File.ReadAllText(SettingsFile))??new Preferences();
        } catch(Exception e) when(e is IOException || e is ArgumentException || e is InvalidOperationException || e is UnauthorizedAccessException) {
            settings.Disabled=true;
        }
        updateClock.Tick+=(a,b)=>CheckUpdates();
        updateClock.Start();
        Application.Current.Dispatcher.InvokeAsync(()=>CheckUpdates());
    }
    void WriteSettings() {
        try {
            Directory.CreateDirectory(Path.GetDirectoryName(SettingsFile));
            File.WriteAllText(SettingsFile,json.Serialize(settings));
        } catch(Exception e) when(e is IOException || e is UnauthorizedAccessException) {
            updateClock.Stop();
        }
    }
    void Later() {
        settings.Snooze=DateTime.UtcNow.AddDays(1).Ticks;
        available=null;WriteSettings();home.InvalidateVisual();
    }
    void Download() {
        if(available==null) return;
        string url="https://github.com/sants2001/deskpond/releases/download/v"+available+"/Deskpond-"+available+"-Windows-x64-preview.zip";
        try {
            Process.Start(new ProcessStartInfo(url){UseShellExecute=true});
            Later();
        } catch(System.ComponentModel.Win32Exception) { MessageBox.Show("Open deskpond.vercel.app to download the Windows ZIP.","Deskpond"); }
    }
    void ToggleChecks() {
        settings.Disabled=!settings.Disabled;
        WriteSettings();
        if(settings.Disabled){available=null;home.InvalidateVisual();}
        else CheckUpdates();
    }
    async void CheckUpdates(bool manual=false) {
        var now=DateTime.UtcNow;
        if(testing||storeBuild||(!manual&&(settings.Disabled||settings.Snooze>now.Ticks))) return;
        requested|=manual;
        if(updating) return;
        updating=true;
        try {
            if(manual || settings.NextCheck<=now.Ticks || settings.NextCheck>now.AddDays(1).Ticks) {
                var body=await client.GetStringAsync("https://deskpond.vercel.app/api/releases");
                string next=json.Deserialize<Feed>(body)?.windows?.version;
                Newer(next,Save.Version);
                settings.Latest=next;settings.NextCheck=now.AddDays(1).Ticks;
                WriteSettings();
            }
            if(!requested&&(settings.Disabled||settings.Snooze>DateTime.UtcNow.Ticks)) return;
            available=Newer(settings.Latest,Save.Version);
            home.InvalidateVisual();
            if(requested) {
                if(available!=null) Open();
                else MessageBox.Show("Deskpond "+Save.Version+" is up to date.","Deskpond");
            }
        } catch(Exception e) when(e is HttpRequestException || e is System.OperationCanceledException ||
            e is FormatException || e is ArgumentException || e is InvalidOperationException) {
            if(requested) MessageBox.Show("Couldn’t check for updates. Try again later.","Deskpond");
        } finally { updating=false;requested=false; }
    }
}

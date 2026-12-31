using System;
using System.Reflection;
using System.Text;
using System.Threading.Tasks;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.Wpf;
using System.Globalization;
using System.IO;
using System.Windows;
using System.Windows.Media;
using static View;

partial class Deskpond {
    static readonly string[] BossNames={"Kraken","Megalodon","Leviathan"};
    static readonly int[] BossColors={0xff538a,0xff9a24,0x48ffbf};
    int boss=-1;

    string JournalPage(int tide) {
        string html;
        using(var stream=typeof(Deskpond).Assembly.GetManifestResourceStream("BossJournal.html"))
        using(var reader=new StreamReader(stream)) html=reader.ReadToEnd();
        var rows=new string[3];
        for(int i=0;i<3;i++) {
            var row=new long[5];
            for(int n=0;n<5;n++) row[n]=n<s.Wins(i)?s.BossTimes[i*5+n]:-1;
            rows[i]="["+string.Join(",",row)+"]";
        }
        string Image(string name)=>"data:image/png;base64,"+Convert.ToBase64String(File.ReadAllBytes(Asset(name+".png")));
        return html.Replace("JOURNAL_PROGRESS","["+string.Join(",",rows)+"]")
            .Replace("JOURNAL_TIDE",tide.ToString()).Replace("PORTRAIT_PNG",Image("BossPortraits"))
            .Replace("ATLAS_PNG",Image("BossSwim")).Replace("WATER_PNG",Image("Waters"));
    }
    async void OpenJournal() {
        if(FocusBoss()||installing||game.IsVisible) return;
        try {await ShowBoss(tab,true);}
        catch(Exception ex) {
            MessageBox.Show(ex is WebView2RuntimeNotFoundException?
                "Install Microsoft Edge WebView2 Runtime to view the boss journal.":
                "The boss journal couldn’t load. Your saved wins are safe.","Deskpond");
        }
    }
    string BossPage(int tide) {
        string html;
        using(var stream=typeof(Deskpond).Assembly.GetManifestResourceStream("BossTides.html"))
        using(var reader=new StreamReader(stream)) html=reader.ReadToEnd();
        var options="native&amp;boss="+tide+"&amp;volume="+(s.Silent(false)?0:.45*s.Gain(false)).ToString(CultureInfo.InvariantCulture)+
            "&amp;music="+(s.Silent(true)?0:.21*s.Gain(true)).ToString(CultureInfo.InvariantCulture)+"&amp;windows";
        for(int i=0;i<3;i++) options+="&amp;wins"+i+"="+s.Wins(i);
        html=html.Replace("data-options=\"\"","data-options=\""+options+"\"");
        html=html.Replace("'BossEffects.wav'","'BossEffects.mp3'");
        foreach(var file in new[]{"DockCat.png","TidePiers.png","TideBeasts.png","TideDungeons.png","BossEffects.mp3","Kraken.mp3","Megalodon.mp3","BossTheme.mp3"}) {
            var mime=file.EndsWith(".png")?"image/png":file.EndsWith(".mp3")?"audio/mpeg":"audio/wav";
            byte[] bytes;
            if(file.EndsWith(".mp3")) {
                using(var resource=typeof(Deskpond).Assembly.GetManifestResourceStream(file))
                using(var buffer=new MemoryStream()) {resource.CopyTo(buffer);bytes=buffer.ToArray();}
            } else bytes=File.ReadAllBytes(Asset(file=="DockCat.png"?LookFile(s.AnglerLook):file));
            html=html.Replace("'"+file+"'","'data:"+mime+";base64,"+Convert.ToBase64String(bytes)+"'");
        }
        return html;
    }

    BossWindow bossWindow;
    bool FocusBoss() {
        if(bossWindow==null) return false;
        if(bossWindow.WindowState==WindowState.Minimized) bossWindow.WindowState=WindowState.Normal;
        bossWindow.Activate();
        return true;
    }
    async void OfferBoss(int tide) {
        if(testing||FocusBoss()||installing||game.IsVisible) return;
        try {await ShowBoss(tide);}
        catch(Exception ex) {
            MessageBox.Show(ex is WebView2RuntimeNotFoundException?
                "Install Microsoft Edge WebView2 Runtime to play boss fights in Deskpond.":
                "The boss scene couldn’t load. Your saved wins are safe. Try the next boss ripple.",BossNames[tide]);
        }
    }
    async void OpenDaily() {
        if(FocusBoss()||installing||game.IsVisible) return;
        try {await ShowBoss(0,true,true);}
        catch(Exception) {MessageBox.Show("Open the leaderboard with the Microsoft Edge WebView2 Runtime installed.","Deskpond");}
    }
    async Task<BossWindow> ShowBoss(int tide,bool journal=false,bool daily=false) {
        spot.Shell.Hide();
        boss=-1;
        var window=new BossWindow(daily?"Leaderboard":journal?"Boss journal":BossNames[tide],journal,InterfaceScale);
        if(daily) window.DailyMessage=DailyCommand;
        bossWindow=window;
        bool credited=false;
        window.Closed+=(a,b)=>{
            bossWindow=null;
            if(journal&&home.IsVisible) home.Shell.Activate();
            Schedule();
            Audio();
        };
        Audio();
        window.Show();
        try {
            string dailyPage=null;
            if(daily) using(var reader=new StreamReader(typeof(Deskpond).Assembly.GetManifestResourceStream("Daily.html"))) dailyPage=reader.ReadToEnd();
            await window.LoadFight(daily?dailyPage:journal?JournalPage(tide):BossPage(tide),count=>{
                if(journal||window!=bossWindow||credited) return;
                try {credited=s.RecordBoss(tide,count);}
                catch(Exception ex) when(ex is IOException||ex is UnauthorizedAccessException||ex is InvalidOperationException) {
                    MessageBox.Show(window,"Couldn’t save this win. Check free space and save folder permissions.","Deskpond");
                }
            });
            return window;
        } catch {
            window.Finish();
            throw;
        }
    }

    // Resolve only the two packaged SDK assemblies.
    static Assembly BossLibrary(object sender,ResolveEventArgs args) {
        string name=new AssemblyName(args.Name).Name;
        if(name!="Microsoft.Web.WebView2.Core"&&name!="Microsoft.Web.WebView2.Wpf") return null;
        using(var stream=typeof(Deskpond).Assembly.GetManifestResourceStream(name+".dll"))
        using(var data=new MemoryStream()) {
            stream.CopyTo(data);
            return Assembly.Load(data.ToArray());
        }
    }

    sealed class BossWindow : Window {
        const string Scene="https://boss.deskpond.invalid/";
        internal readonly WebView2 Browser=new WebView2();
        static bool loaderReady;
        bool ready,finished;
        readonly TaskCompletionSource<bool> navigation=new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);

        internal Action<string> DailyMessage;
        internal readonly bool Journal;
        internal BossWindow(string label,bool journal,double scale) {
            Journal=journal;
            var area=SystemParameters.WorkArea;
            Title="Deskpond · "+label;
            Width=Math.Min((journal?1010:844)*scale,area.Width);
            Height=Math.Min((journal?752:922)*scale,area.Height);
            MinWidth=Math.Min(656,Width);
            MinHeight=Math.Min(640,Height);
            WindowStartupLocation=WindowStartupLocation.CenterScreen;
            Background=B(Ink);
            var panel=new System.Windows.Controls.Grid();
            panel.Children.Add(new System.Windows.Controls.TextBlock{Text="Approaching "+label+"…",Foreground=B(Gold),
                FontSize=20,HorizontalAlignment=HorizontalAlignment.Center,VerticalAlignment=VerticalAlignment.Center});
            Browser.DefaultBackgroundColor=System.Drawing.Color.FromArgb(7,23,47);
            panel.Children.Add(Browser);
            Content=panel;
            Closing+=(a,b)=>{
                if(journal||finished||!ready) return;
                b.Cancel=true;
                ConfirmExit();
            };
            Closed+=(a,b)=>{
                finished=true;
                navigation.TrySetResult(false);
                Browser.Dispose();
            };
        }
        async void ConfirmExit() {
            try {
                var ok=await Browser.ExecuteScriptAsync("typeof requestExit==='function' && (requestExit(),true)");
                if(ok!="true") _ = Dispatcher.BeginInvoke(new Action(Finish));
            } catch(Exception ex) when(ex is InvalidOperationException||ex is System.Runtime.InteropServices.COMException) {
                _ = Dispatcher.BeginInvoke(new Action(Finish));
            }
        }
        internal void Finish() {
            if(finished) return;
            finished=true;
            Close();
        }
        static void PrepareLoader(string root) {
            if(loaderReady) return;
            const string name="WebView2Loader.dll";
            byte[] library;
            using(var src=typeof(Deskpond).Assembly.GetManifestResourceStream(name))
            using(var data=new MemoryStream()) {src.CopyTo(data);library=data.ToArray();}
            string folder=Path.Combine(root,"Runtime",HashBytes(library));
            Directory.CreateDirectory(folder);
            string path=Path.Combine(folder,name);
            if(!File.Exists(path)) File.WriteAllBytes(path,library);
            using(var check=File.Open(path,FileMode.Open,FileAccess.Read,FileShare.Read)) {
                if(HashBytes(File.ReadAllBytes(path))!=HashBytes(library)) throw new InvalidDataException("Invalid WebView2 loader.");
                CoreWebView2Environment.SetLoaderDllFolderPath(folder);
                CoreWebView2Environment.GetAvailableBrowserVersionString();
                loaderReady=true;
            }
        }
        internal async Task LoadFight(string page,Action<int> win) {
            string root=Path.GetDirectoryName(Save.FileName);
            PrepareLoader(root);
            var env=await CoreWebView2Environment.CreateAsync(null,Path.Combine(root,"BossView"));
            if(finished) return;
            try {await Browser.EnsureCoreWebView2Async(env);}
            catch(Exception) when(finished) {return;}
            if(finished) return;
            var core=Browser.CoreWebView2;
            core.Settings.AreHostObjectsAllowed=false;
            core.Settings.AreDefaultContextMenusEnabled=false;
            core.Settings.AreBrowserAcceleratorKeysEnabled=false;
            core.Settings.AreDevToolsEnabled=false;
            core.Settings.IsStatusBarEnabled=false;
            core.Settings.IsZoomControlEnabled=false;
            core.NewWindowRequested+=(a,b)=>b.Handled=true;
            core.PermissionRequested+=(a,b)=>b.State=CoreWebView2PermissionState.Deny;
            core.NavigationStarting+=(a,b)=>b.Cancel=ready||b.Uri!=Scene;
            core.AddWebResourceRequestedFilter("*",CoreWebView2WebResourceContext.All);
            var bytes=Encoding.UTF8.GetBytes(page);
            core.WebResourceRequested+=(a,b)=>{
                bool scene=b.Request.Uri==Scene&&b.ResourceContext==CoreWebView2WebResourceContext.Document;
                b.Response=scene?env.CreateWebResourceResponse(new MemoryStream(bytes,false),200,"OK",
                    "Content-Type: text/html; charset=utf-8\r\nCache-Control: no-store\r\nContent-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:; media-src data:"):
                    env.CreateWebResourceResponse(null,403,"Forbidden","");
            };
            core.WebMessageReceived+=(a,b)=>{
                if(finished||!ready||b.Source!=Scene) return;
                var message=b.WebMessageAsJson;
                if(message=="\"leave\"") _ = Dispatcher.BeginInvoke(new Action(Finish));
                else if(DailyMessage!=null&&message.StartsWith("{")) DailyMessage(message);
                else if(!Journal&&message.Length==7&&message.StartsWith("\"win:",StringComparison.Ordinal)&&
                    message[5]>='1'&&message[5]<='5'&&message[6]=='"') win(message[5]-'0');
            };
            core.ProcessFailed+=(a,b)=>{
                if(b.ProcessFailedKind==CoreWebView2ProcessFailedKind.RenderProcessExited||
                    b.ProcessFailedKind==CoreWebView2ProcessFailedKind.BrowserProcessExited)
                    _ = Dispatcher.BeginInvoke(new Action(Finish));
            };
            core.NavigationCompleted+=(a,b)=>{
                if(ready||finished) return;
                if(!b.IsSuccess) navigation.TrySetException(new IOException("Boss scene failed: "+b.WebErrorStatus));
                else {
                    ready=true;
                    Browser.Focus();
                    navigation.TrySetResult(true);
                }
            };
            core.Navigate(Scene);
            await navigation.Task;
        }
    }

    void BossRipple() {
        var accent=BossColors[boss];
        for(int i=0;i<3;i++) {
            double u=(now/2.2+i/3.0)%1;
            spot.D.PushOpacity(Math.Min(1,3*(1-u)));
            spot.D.DrawEllipse(null,new Pen(B(accent),2),new Point(74,36),8+u*62,3+u*24);
            spot.D.Pop();
        }
        string[] crown={"......#......",".....#*#.....",".#..#*+*#..#.","#*##*+++*##*#","#+*+++*+++*+#",".#***+++***#.",".#+++++++++#.","..#########.."};
        int top=16+(int)(Math.Sin(now*3)*2);
        for(int i=0;i<crown.Length;i++)for(int j=0;j<crown[i].Length;j++) {
            char k=crown[i][j];
            if(k!='.')spot.D.DrawRectangle(B(k=='#'?Ink:k=='*'?accent:0xffedac),null,new Rect(61+2*j,top+2*i,2,2));
        }
    }
}

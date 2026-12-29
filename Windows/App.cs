using System;
using System.Windows;
using System.Windows.Threading;
using System.Windows.Media;
using System.Linq;
using System.Collections.Generic;
using System.Diagnostics;
using System.Threading;
using System.IO;
using Forms=System.Windows.Forms;
using static View;
using static System.Math;

partial class Deskpond {
    Save s;
    View home=new View(456,530),spot=new View(148,74,false),game=new View(408,210),tank=new View(560,258,false);
    Forms.NotifyIcon tray;
    DispatcherTimer clock=new DispatcherTimer();
    Stopwatch watch=Stopwatch.StartNew();
    double now, next, expires;
    Encounter r;
    Queue<int> bag=new Queue<int>();
    int lastMode=-1,earned;
    bool ended,testing;
    static readonly string[] GameThemes={"Rings","Chase","Bubbles","Dial"};
    static readonly string[] TideThemes={"Morning","Afternoon","Night"};
    static string TideTheme(int hour)=>TideThemes[Encounter.Pool(hour)];
    MediaPlayer outgoing;
    double fadeStart;
    int musicHour=-1;
    readonly Dictionary<string,MediaPlayer> themes=new Dictionary<string,MediaPlayer>();
    MediaPlayer music,fx=new MediaPlayer(),wind=new MediaPlayer();
    bool winding;
    int FloatColor=>new[]{0xff5949,Mint,Gold}[s.Float-3];
    [STAThread]
    static int Main(string[] args) {
        if(args.Length==2&&args[0]=="--finish-update"&&int.TryParse(args[1],out var pid)&&!Packaged()) return FinishUpdate(pid);
        bool test=args.Contains("--test");
        using(var single=new Mutex(true,"Local\\Deskpond"+(test?".Test":""),out bool first)) {
            if(!first) return 0;
            try {
                var app=new Application{ShutdownMode=ShutdownMode.OnExplicitShutdown};
                if(test) Save.FileName=Path.Combine(Environment.CurrentDirectory,"test-data","save.xml");
                var desk=new Deskpond(test);
                if(test) {desk.Check();desk.Exit();return 0;}
                app.Run();
                return 0;
            } catch(Exception ex) {
                if(test) File.WriteAllText("test.txt",ex.ToString());
                else MessageBox.Show(ex.Message,"Deskpond");
                return 1;
            }
        }
    }
    Deskpond(bool test) {
        testing=test; s=test?new Save():Save.Load();
        foreach(var v in new[]{corner,home,game}) RenderOptions.SetBitmapScalingMode(v,BitmapScalingMode.NearestNeighbor);
        corner.Paint=DrawCorner;
        home.Paint=DrawHome; spot.Paint=Ripple; game.Paint=Battle; tank.Paint=Aquarium;
        home.Dismiss=DismissHome; game.Dismiss=Close; spot.Dismiss=Close;
        tank.Dismiss=()=>Interact(false);
        tank.IsVisibleChanged+=(sender,e)=>Audio();
        home.Move=DragVolume;
        home.LostMouseCapture+=(sender,e)=>FinishVolume();
        game.Down=Tap;
        game.Move=p=>{if(r.Mode==1) r.Lure=p;};
        game.Up=p=>r.Held=false;
        game.LostMouseCapture+=(a,b)=>{if(r!=null) r.Held=false;};
        spot.Down=p=>Start(RandomGame());
        TankEvents();
        if(!test) {
            wind.Open(new Uri(Asset("reel.wav")));
            wind.MediaEnded+=(a,b)=>{wind.Position=TimeSpan.Zero;if(winding) wind.Play();};
        }
        tray=new Forms.NotifyIcon{Text="Deskpond",Icon=System.Drawing.Icon.ExtractAssociatedIcon(Forms.Application.ExecutablePath),
            ContextMenuStrip=new Forms.ContextMenuStrip(),Visible=true};
        tray.MouseClick+=(a,e)=>{if(e.Button==Forms.MouseButtons.Left) Open();};
        tray.ContextMenuStrip.Opening+=(a,e)=>{Menu(); e.Cancel=false;};
        Menu();
        clock.Tick+=(a,b)=>Tick();
        Open();
        if(!test) {if(!storeBuild) CleanUpdate();clock.Start();StartUpdates();}
    }
    void Exit() {
        clock.Stop();updateClock.Stop();client.Dispose();tray.Visible=false;tray.Dispose();
        foreach(var song in themes.Values) song.Close();
        wind.Close();fx.Close();
        foreach(var v in new[]{home,spot,game,tank}) v.Dismiss=null;
        Application.Current.Shutdown();
    }
    void Menu() {
        var m=tray.ContextMenuStrip.Items;
        m.Clear();
        void Add(string title,Action action)=>m.Add(title,null,(a,b)=>action());
        Add("Open Deskpond",()=>Open());
        Add("Show a ripple",Surface);
        var practice=new Forms.ToolStripMenuItem("Practice");
        for(int i=0;i<4;i++) {
            int mode=i;
            practice.DropDownItems.Add(Encounter.Games[i],null,(a,b)=>Start(mode,0));
        }
        m.Add(practice);
        Add("Choose Fish",()=>Open(1));
        Add(tank.IsVisible?"Hide Aquarium":"Show Aquarium",ToggleTank);
        var musicTitle=s.Silent(true)?"Aquarium Music (muted)":"Aquarium Music";
        m.Add(new Forms.ToolStripMenuItem(musicTitle,null,(a,b)=>ToggleAquariumMusic()){Checked=s.AquariumMusic});
        if(tank.IsVisible) {
            Add(interactive?"Click Through Aquarium":"Interact with Aquarium",()=>Interact(!interactive));
            var size=new Forms.ToolStripMenuItem("Aquarium Size");
            foreach(int w in new[]{280,360,560,840,1120}) size.DropDownItems.Add(w+" px",null,(a,b)=>ResizeTank(w));
            m.Add(size);
            Add("Arrange Decorations",()=>{Interact(true);arrange=true;});
        }
        Add(s.Paused?"Resume ripples":"Pause ripples",Pause);
#if DESKPOND_STORE
        m.Add(new Forms.ToolStripSeparator());
        m.Add(StoreButton,null,(a,b)=>StoreClick()).Enabled=!game.IsVisible && !storeBusy;
#else
        if(!storeBuild) {
            m.Add(new Forms.ToolStripSeparator());
            if(available!=null) Add("Update to Deskpond "+available+"…",InstallUpdate);
            else Add("Check for Updates…",()=>CheckUpdates(true));
            m.Add(new Forms.ToolStripMenuItem("Check Automatically",null,(a,b)=>ToggleChecks()){Checked=!settings.Disabled});
        }
#endif
        Add("Quit Deskpond",Exit);
    }
    void Pause() {s.Paused=!s.Paused;spot.Shell.Hide();s.Write(); Schedule();}
    void Sound(string name) {
        if(s.Silent(false)||testing) return;
        fx.Open(new Uri(Asset(name+".wav")));fx.Play();
    }
    void ToggleAquariumMusic() {
        s.AquariumMusic=!s.AquariumMusic;
        s.Write();
        Audio();
    }
    string Theme(int hour=-1) {
        if(s.Silent(true)) return null;
        string tide=TideTheme(hour<0?DateTime.Now.Hour:hour);
        if(!home.IsVisible&&!game.IsVisible) return tank.IsVisible&&s.AquariumMusic?tide:null;
        if(game.IsVisible&&!ended) return GameThemes[r.Mode];
        return tide;
    }
    void AdvanceMusic(double time) {
        if(outgoing==null) return;
        double mix=Min(1,(time-fadeStart)/2),gain=.19*s.Gain(true);
        outgoing.Volume=gain*(1-mix);
        music.Volume=gain*mix;
        if(mix>=1) {outgoing.Pause();outgoing=null;}
    }
    void Audio() {
        if(testing) return;
        musicHour=DateTime.Now.Hour;
        var name=Theme(musicHour);
        MediaPlayer song=null;
        if(name!=null&&!themes.TryGetValue(name,out song)) {
            song=new MediaPlayer();
            song.Open(new Uri(Asset(name+".m4a")));
            song.MediaEnded+=(a,b)=>{song.Position=TimeSpan.Zero;if(music==song) song.Play();};
            themes[name]=song;
        }
        wind.Volume=.16*s.Gain(false);
        fx.Volume=.44*s.Gain(false);
        if(music!=song) {
            outgoing?.Pause();
            outgoing=null;
            if(song!=null&&music!=null&&TideThemes.Contains(name)&&TideThemes.Any(t=>themes.TryGetValue(t,out var p)&&p==music)) {
                outgoing=music;
                fadeStart=now;
                song.Volume=0;
            } else music?.Pause();
            music=song;
            music?.Play();
        }
        if(music!=null&&outgoing==null) music.Volume=.19*s.Gain(true);
        if(!game.IsVisible||s.Silent(false)) {wind.Stop();winding=false;}
        if((!home.IsVisible&&!game.IsVisible)||s.Silent(false)) fx.Stop();
    }
    void Schedule() {
        int intro=s.FirstRippleDelay(DateTime.Now);
        next=now+(intro>0?intro:s.Delay(Encounter.Rng.NextDouble()));
    }
    void DismissHome() {
        if(page==0&&(s.NeedsFirstRipple||spot.IsVisible)) {
            home.Shell.Hide();
            Audio();
        } else Close();
    }
    void Close() {
        if(corner.IsVisible) corner.Shell.Hide();
        cornerCycle=null;
        home.Shell.Hide();spot.Shell.Hide();game.Shell.Hide();
        Audio();Schedule();
    }
    void Open(int index=0) {
        Close();page=index;tab=0;row=0;detail=-1;
        home.Center();Audio();
    }
    void Surface() {
        Close();
        ShowRipple();
    }
    void ShowRipple() {
#if DESKPOND_STORE
        if(installing) return;
#endif
        var a=SystemParameters.WorkArea;
        var mouse=Forms.Control.MousePosition;
        var dpi=VisualTreeHelper.GetDpi(home);
        for(int i=0;i<48;i++) {
            double x=a.Left+Encounter.Rng.NextDouble()*Max(0,a.Width-148);
            double y=a.Top+Encounter.Rng.NextDouble()*Max(0,a.Height-74);
            var rect=new Rect(x-16,y-16,180,106);
            if(rect.Contains(new Point(mouse.X/dpi.DpiScaleX,mouse.Y/dpi.DpiScaleY))) continue;
            if(home.IsVisible&&rect.IntersectsWith(new Rect(home.Shell.Left,home.Shell.Top,home.Shell.Width,home.Shell.Height))) continue;
            if(tank.IsVisible&&rect.IntersectsWith(new Rect(tank.Shell.Left,tank.Shell.Top,tank.Shell.Width,tank.Shell.Height))) continue;
            spot.Show(x,y);
            if(s.NeedsFirstRipple) {
                s.FirstRippleShown=true;
                s.Write();
                Schedule();
            }
            expires=now+25; return;
        }
        Schedule();
    }
    int RandomGame() {
        if(bag.Count==0) {
            do {bag=new Queue<int>(Enumerable.Range(0,4).OrderBy(i=>Encounter.Rng.Next()));} while(bag.Peek()==lastMode);
        }
        return lastMode=bag.Dequeue();
    }
    void Start(int mode,int tier=-1) {
#if DESKPOND_STORE
        if(installing) return;
#endif
        bool bySpot=spot.IsVisible;
        Close();frame=null;r=new Encounter(s,mode,tier);ended=false;
        if(bySpot) game.Show(spot.Shell.Left-130,spot.Shell.Top-68); else game.Center();
        var area=SystemParameters.WorkArea;
        if(game.Shell.Left+game.Shell.Width>area.Right-224&&game.Shell.Top<area.Top+104)
            game.Show(game.Shell.Left,area.Top+112);
        cornerStart=watch.Elapsed.TotalSeconds;
        corner.ClickThrough(true);
        corner.Shell.Opacity=.4;
        corner.Show(area.Right-224,area.Top+16);
        Audio();Sound("cast");
    }
    Encounter frame;
    void Tap(Point p) {
        if(ended||r.Pause>0) return;
        bool showing=frame!=null&&frame.Attempt==r.Attempt&&frame.Pause==0&&frame.Started==r.Started;
        if((r.Mode==0||r.Mode==3)&&!showing) return;
        if(r.Mode!=1&&showing) r.Age=frame.Age;
        r.Tap(p);game.InvalidateVisual();
        if(r.Pause>0) Sound(r.Message.StartsWith("Miss")?"miss":r.Mode==2?"pop":"hook");
    }
    void Tick() {
        double t=watch.Elapsed.TotalSeconds,dt=Min(.1,t-now);now=t;
        if(music!=null&&musicHour!=DateTime.Now.Hour) Audio();
        AdvanceMusic(t);
        int delay=game.IsVisible&&!ended?16:tank.IsVisible||spot.IsVisible?40:350;
        if(corner.IsVisible) {
            double age=now-cornerResult;
            if(ended&&age>=1.5) corner.Shell.Hide();
            else {
                delay=Min(delay,33);
                corner.Shell.Opacity=ended?Min(1,3*(1.5-age)):Min(1,.4+5*(now-cornerStart));
                corner.InvalidateVisual();
            }
        }
        if(home.IsVisible&&page==0) {delay=Min(delay,100);home.InvalidateVisual();}
        if(clock.Interval.TotalMilliseconds!=delay) clock.Interval=TimeSpan.FromMilliseconds(delay);
        if(tank.IsVisible) {Swim(dt);tank.InvalidateVisual();}
        if(game.IsVisible&&!ended) {
            if(r.Tick(dt)) {
                ended=true; earned=s.Finish(r);s.Write();Audio();
                cornerResult=now;
                cornerCycle=r.Score>=r.Goal?new SwimCycle(r.Id):null;
                Sound(r.Score>=r.Goal?"catch":"miss");
            }
            bool pull=!ended&&r.Mode==1&&r.OnFish&&!s.Silent(false)&&!testing;
            if(pull!=winding) {winding=pull;if(pull)wind.Play();else wind.Pause();}
            game.InvalidateVisual();
        } else if(spot.IsVisible) {
            if(now>=expires) spot.Shell.Hide(); else spot.InvalidateVisual();
        } else if(now>=next&&!game.IsVisible) {
            if(home.IsVisible&&!(page==0&&s.NeedsFirstRipple)) return;
            if(!s.Allowed(DateTime.Now)) Schedule();
            else if(home.IsVisible) ShowRipple();
            else Surface();
        }
    }
    void Ripple() {
        var v=spot;
        v.D.DrawEllipse(new SolidColorBrush(Color.FromArgb(86,9,92,142)),null,new Point(74,40),66,24);
        for(int i=0;i<3;i++) {
            double u=(now*.5+i/3.0)%1;
            v.D.PushOpacity(1-u);
            v.D.DrawEllipse(null,new Pen(B(0xb9ffff),2),new Point(74,40),20+50*u,6+20*u);
            v.D.Pop();
        }
        v.Bobber(74,33+3*Sin(now*4),FloatColor);
    }
}

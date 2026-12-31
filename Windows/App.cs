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
        AppDomain.CurrentDomain.AssemblyResolve+=BossLibrary;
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
        InitRadio();
        ApplySize(test?100:s.WindowPercent);
        if(s.Book.Count==0 && s.Lineup.Count==0) s.SetStock(true);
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
        spot.Down=p=>{
            if(boss>=0) { OfferBoss(boss);return; }
            Start(RandomGame());
        };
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
        tray.Text="Deskpond";
        if(!test&&s.RadioOn) {home.Shell.Hide();ShowRadio();}
        if(!test&&!storeBuild) CleanUpdate();
        if(!test) {clock.Start();StartUpdates();StartDaily();}
    }
    void Exit() {
        bossWindow?.Finish();
        radio.Dismiss=null;
        clock.Stop();updateClock.Stop();client.Dispose();tray.Visible=false;tray.Dispose();
        foreach(var song in themes.Values) song.Close();
        wind.Close();fx.Close();
        foreach(var v in new[]{home,spot,game,tank}) v.Dismiss=null;
        Application.Current.Shutdown();
    }
    static readonly int[] WindowSizes={0,100,125,150,175,200,225,250};
    static double ScaleFor(Rect area,int percent) {
        double fit=Min((area.Width-24)/456,(area.Height-24)/530);
        double auto=area.Height>=1800?2:area.Height>=1200?1.5:area.Height>=900?1.25:1;
        return Min(fit,percent==0?auto:percent/100.0);
    }
    double InterfaceScale=>ScaleFor(SystemParameters.WorkArea,s.WindowPercent);
    void ApplySize(int percent,Rect? previewArea=null) {
        s.WindowPercent=percent;
        double scale=previewArea.HasValue?ScaleFor(previewArea.Value,percent):InterfaceScale;
        foreach(var v in new[]{home,spot,game,corner,radio}) {
            var w=v.Shell;
            double x=w.Left+(w.Width-v.W*scale)/2,y=w.Top+(w.Height-v.H*scale)/2;
            w.Width=v.W*scale;w.Height=v.H*scale;
            if(w.IsVisible) v.Show(x,y);
        }
    }
    void ChooseSize(int percent) {
        ApplySize(percent);
        s.Write();
    }
    void Menu() {
        var m=tray.ContextMenuStrip.Items;
        m.Clear();
        void Add(string title,Action action)=>m.Add(title,null,(a,b)=>action());
        if(bossWindow!=null) {Add(bossWindow.Journal?"Return to journal":"Return to boss",()=>FocusBoss());return;}
        Add("Open Deskpond",()=>Open());
        Add("Tackle Shop",()=>Open(2));Add("Best Scores",()=>Open(3));
        var sizes=new Forms.ToolStripMenuItem("Window size");
        foreach(int percent in WindowSizes) {
            var choice=new Forms.ToolStripMenuItem(percent==0?"Automatic":percent+"%",null,(sender,args)=>ChooseSize(percent));
            choice.Checked=s.WindowPercent==percent;
            sizes.DropDownItems.Add(choice);
        }
        m.Add(sizes);
        Add("Show a ripple",Surface);
        var practice=new Forms.ToolStripMenuItem("Practice");
        for(int i=0;i<4;i++) {
            int mode=i;
            practice.DropDownItems.Add(Encounter.Games[i],null,(a,b)=>Start(mode,0));
        }
        m.Add(practice);
        Add(s.RadioOn?"Hide Ripple FM":"Show Ripple FM",ToggleRadio);
        Add("Choose Fish",()=>Open(7));
        Add(tank.IsVisible?"Hide Aquarium":"Show Aquarium",ToggleTank);
        var musicTitle=s.Silent(true)?"Aquarium Music (muted)":"Aquarium Music";
        m.Add(new Forms.ToolStripMenuItem(musicTitle,null,(a,b)=>ToggleAquariumMusic()){Checked=s.AquariumMusic});
        if(tank.IsVisible) {
            Add(interactive?"Click Through Aquarium":"Interact with Aquarium",()=>Interact(!interactive));
            var size=new Forms.ToolStripMenuItem("Aquarium Size");
            foreach(int w in new[]{280,360,560,840,1120}) size.DropDownItems.Add(w+" px",null,(a,b)=>ResizeTank(w));
            m.Add(size);
            TankMenu(m);
            Add("Arrange Decorations",()=>{Interact(true);arrange=true;});
        }
        if(spot.IsVisible) Add("Cast now",CastSpot);
        Add(s.Paused?"Resume ripples":"Pause ripples",Pause);
#if DESKPOND_STORE
        m.Add(new Forms.ToolStripSeparator());
        m.Add(StoreButton,null,(a,b)=>StoreClick()).Enabled=CanRestart && !storeBusy;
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

        if(game.IsVisible&&!ended) return GameThemes[r.Mode];
        if(bossWindow!=null&&!bossWindow.Journal) return null;
        if(s.RadioOn) return s.RadioPaused?null:"Radio"+Stations[Station];
        if(!home.IsVisible&&!game.IsVisible) return tank.IsVisible&&s.AquariumMusic?tide:null;
        return tide;
    }
    double fadeFrom,fadeTo;
    static bool Ambient(string name)=>TideThemes.Contains(name)||name.StartsWith("Radio",StringComparison.Ordinal);
    void AdvanceMusic(double time) {
        if(outgoing==null) return;
        double mix=Min(1,(time-fadeStart)/2);
        outgoing.Volume=fadeFrom*(1-mix);
        music.Volume=fadeTo*mix;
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
            if(song!=null&&music!=null&&Ambient(name)&&themes.Any(pair=>pair.Value==music&&Ambient(pair.Key))) {
                outgoing=music;
                fadeFrom=music.Volume;
                fadeStart=now;
                song.Volume=0;
            } else music?.Pause();
            music=song;
            music?.Play();
        }
        fadeTo=name!=null&&name.StartsWith("Radio",StringComparison.Ordinal)?s.Level(true)/100.0:.19*s.Gain(true);
        if(music!=null&&outgoing==null) music.Volume=fadeTo;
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
        radioPreview=false;
        cornerCycle=null;catchCue=false;
        home.Shell.Hide();spot.Shell.Hide();game.Shell.Hide();
        Audio();Schedule();
    }
    void Open(int index=0) {
        if(FocusBoss()) return;
        Close();page=index;tab=0;row=0;detail=-1;
        if(page==0) arrived=now;
        if(page==10) frameChoice=Max(0,Min(3,s.LakeFrame));
        home.Center();Audio();
    }
    void Surface() {
        if(installing||FocusBoss()) return;
        Close();
        ShowRipple();
    }
    void ShowRipple(bool scheduled=false) {
        if(installing||FocusBoss()) return;
        var a=SystemParameters.WorkArea;
        var mouse=Forms.Control.MousePosition;
        var dpi=VisualTreeHelper.GetDpi(home);
        for(int i=0;i<48;i++) {
            double x=a.Left+Encounter.Rng.NextDouble()*Max(0,a.Width-spot.Shell.Width);
            double y=a.Top+Encounter.Rng.NextDouble()*Max(0,a.Height-spot.Shell.Height);
            var rect=new Rect(x-16,y-16,spot.Shell.Width+32,spot.Shell.Height+32);
            if(rect.Contains(new Point(mouse.X/dpi.DpiScaleX,mouse.Y/dpi.DpiScaleY))) continue;
            if(home.IsVisible&&rect.IntersectsWith(new Rect(home.Shell.Left,home.Shell.Top,home.Shell.Width,home.Shell.Height))) continue;
            if(tank.IsVisible&&rect.IntersectsWith(new Rect(tank.Shell.Left,tank.Shell.Top,tank.Shell.Width,tank.Shell.Height))) continue;
            if(radio.IsVisible&&rect.IntersectsWith(new Rect(radio.Shell.Left,radio.Shell.Top,radio.Shell.Width,radio.Shell.Height))) continue;
            boss=-1;
            if(scheduled&&!s.NeedsFirstRipple&&!testing) {
                if(s.OrdinaryRipples>=75||Encounter.Rng.Next(50)==0) {boss=Encounter.Pool(DateTime.Now.Hour);s.OrdinaryRipples=0;}
                else s.OrdinaryRipples++;
                s.Write();
            }
            spot.Show(x,y);
            if(s.NeedsFirstRipple) {
                s.FirstRippleShown=true;
                s.Write();
                Schedule();
            }
            expires=now+(25); return;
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
        if(installing||FocusBoss()) return;
        bool bySpot=spot.IsVisible;
        Close();frame=null;r=new Encounter(s,mode,tier);ended=false;
        if(arrange) Interact(false);
        if(bySpot) game.Show(spot.Shell.Left+(spot.Shell.Width-game.Shell.Width)/2,spot.Shell.Top+(spot.Shell.Height-game.Shell.Height)/2); else game.Center();
        var area=SystemParameters.WorkArea;
        if(game.Shell.Left+game.Shell.Width>area.Right-corner.Shell.Width-16&&game.Shell.Top<area.Top+corner.Shell.Height+16)
            game.Show(game.Shell.Left,area.Top+corner.Shell.Height+24);
        SyncCorner();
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
    bool catchCue;
    void Tick() {
        double t=watch.Elapsed.TotalSeconds,dt=Min(.1,t-now);now=t;
        if(music!=null&&musicHour!=DateTime.Now.Hour) Audio();
        AdvanceMusic(t);
        int delay=game.IsVisible&&!ended?16:tank.IsVisible||spot.IsVisible?40:350;
        SyncCorner();
        if(catchCue&&now-cornerResult>=LiftDelay+.42) {
            catchCue=false;Sound(r.Score>=r.Goal?"catch":"miss");
        }
        if(corner.IsVisible) delay=Min(delay,33);
        if(game.IsVisible&&ended&&now-cornerResult<FinishAt)game.InvalidateVisual();
        if(radio.IsVisible) {delay=Min(delay,radioPreview?33:100);radio.InvalidateVisual();}
        if(home.IsVisible&&(page==0||page==2||page==10)) {delay=Min(delay,100);home.InvalidateVisual();}
        if(clock.Interval.TotalMilliseconds!=delay) clock.Interval=TimeSpan.FromMilliseconds(delay);
        if(tank.IsVisible) {Swim(dt);tank.InvalidateVisual();}
        if(game.IsVisible&&!ended) {
            if(r.Tick(dt)) {
                ended=true; earned=s.Finish(r);s.Write();Flush();Audio();
                cornerResult=now;catchCue=true;
                cornerCycle=r.Score>=r.Goal?new Swimmer(r.Id,0).Cycle:null;
                if(!r.Practice && earned>0 && s.Automatic) tankPage=Array.IndexOf(s.Collected(),r.Id)/6;
            }
            bool pull=!ended&&r.Mode==1&&r.OnFish&&!s.Silent(false)&&!testing;
            if(pull!=winding) {winding=pull;if(pull)wind.Play();else wind.Pause();}
            game.InvalidateVisual();
        } else if(spot.IsVisible) {
            if(now>=expires) spot.Shell.Hide(); else spot.InvalidateVisual();
        } else if(now>=next&&!game.IsVisible) {
            if(bossWindow!=null) return;
            if(home.IsVisible&&!(page==0&&s.NeedsFirstRipple)) return;
            if(!s.Allowed(DateTime.Now)) Schedule();
            else {
                if(!home.IsVisible) Close();
                ShowRipple(true);
            }
        }
    }
    void Ripple() {
        var v=spot;
        v.SurfaceRipple(now);
        if(boss>=0) BossRipple();
    }
}

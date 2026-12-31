using System;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Media.Imaging;
using System.Windows.Media;
using System.Windows.Threading;
using static View;

partial class Deskpond {
    static void Require(bool ok,string name) {
        if(!ok) throw new InvalidOperationException(name);
        File.AppendAllText("test.txt",name+" passed\n");
    }
    void CheckInstaller() {
        var test=new SignedUpdate{version="1.13.1",size=12409222,sha256="abacf76f956b9e3506c41b86d33921954f3131391dddfb46897ef3f3469e81c9",
            signature="az683U9VpRm4qeEjEaIac0vShEc8J+NqrD4urbrbl243IoxjdIw+O82MsNbnTHnn4x+PywQkyQM4dPMAYcRYnw=="};
        test.Verify();
        try { test.ValidateArchive(new byte[1]);throw new Exception("Truncated file accepted"); } catch(InvalidDataException) {}
        test.version="1.13.2";
        try { test.Verify();throw new Exception("Wrong version accepted"); } catch(System.Security.Cryptography.CryptographicException) {}
        Require(System.Diagnostics.FileVersionInfo.GetVersionInfo(typeof(Save).Assembly.Location).ProductName=="Deskpond","Approved release, tamper checks and product identity");
        var root=Path.Combine(Path.GetTempPath(),Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(Path.Combine(root,"Assets"));
        try {
            using(var ms=new MemoryStream()) {
                using(var zip=new System.IO.Compression.ZipArchive(ms,System.IO.Compression.ZipArchiveMode.Create,true))
                    zip.CreateEntry("../other.txt");
                try { UpdateFiles(ms.ToArray(),root);throw new Exception("Bad path accepted"); } catch(InvalidDataException) {}
            }
            var exe=Path.Combine(root,"Deskpond.exe");
            File.WriteAllText(exe,"old");
            foreach(bool fail in new[]{true,false}) {
                var stage=Path.Combine(root,Guid.NewGuid().ToString("N"));
                Directory.CreateDirectory(stage);
                File.WriteAllText(Path.Combine(stage,"Deskpond.exe"),"new");
                File.WriteAllText(Path.Combine(stage,"NOTICE"),"new");
                try { SwitchFiles(root,stage,new[]{"Deskpond.exe","NOTICE"},()=>{if(fail) throw new IOException();}); }
                catch(IOException) when(fail) {}
                Require(File.ReadAllText(exe)==(fail?"old":"new") && File.Exists(Path.Combine(root,"NOTICE"))!=fail,fail?"Update rollback":"Update replacement");
            }
        } finally {Directory.Delete(root,true);}
    }
    void Capture(View v,string name,bool virtualScreen=false) {
        v.InvalidateVisual();v.Shell.UpdateLayout();
        v.Dispatcher.Invoke(()=>{},DispatcherPriority.ApplicationIdle);
        double w=virtualScreen?v.Shell.Width:v.ActualWidth,h=virtualScreen?v.Shell.Height:v.ActualHeight;
        var image=new RenderTargetBitmap((int)Math.Ceiling(w),(int)Math.Ceiling(h),96,96,PixelFormats.Pbgra32);
        if(virtualScreen) {
            var scene=new DrawingVisual();
            using(var dc=scene.RenderOpen())v.DrawAt(dc,w,h);
            image.Render(scene);
        } else image.Render(v);
        var pixels=new byte[image.PixelWidth*image.PixelHeight*4];
        image.CopyPixels(pixels,image.PixelWidth*4,0);
        if(pixels.Distinct().Count()<20) throw new InvalidOperationException(name+" blank");
        var png=new PngBitmapEncoder();
        png.Frames.Add(BitmapFrame.Create(image));
        using(var stream=File.Create(name+".png")) png.Save(stream);
    }
    static void TimingChecks() {
        for(int tier=0;tier<5;tier++) foreach(int rod in new[]{0,8}) {
            var bubbles=new Encounter(new Save{Rod=rod},2,tier){Started=true};
            double perfect=rod==8?.48:.38;
            bubbles.Age=perfect+.02;
            if(bubbles.PopValue>=100) throw new Exception("Late bubble");
            for(int i=0;i<5;i++) {
                bubbles.Age=perfect;
                bubbles.Tap(bubbles.Target);
                bubbles.Tick(.35);
            }
            if(bubbles.Score!=500) throw new Exception("Perfect bubbles");
        }
        foreach(int mode in new[]{0,3}) foreach(int rod in new[]{0,1,2,6}) for(int tier=0;tier<5;tier++) for(int current=0;current<3;current++) {
            var round=new Encounter(new Save{Rod=rod},mode,tier){Current=current,Size=1};
            for(int spin=0;spin<5;spin++) {
                double width=round.TimingWindow,beat=round.Beat,line=round.TimingPerfect;
                if(2*line*beat/34<1.0/60) throw new Exception("Timing too fast for 60 Hz");
                var errors=new[]{line-.001,line+.001,round.TimingGreat-.001,round.TimingGreat+.001,width-.001,width+.001};
                var points=new[]{100,85,85,55,55,0};
                var labels=new[]{"Perfect","Great","Great","Okay","Okay","Miss"};
                for(int i=0;i<errors.Length;i++) foreach(int sign in new[]{-1,1}) {
                    var tap=round.Snapshot();
                    tap.Age=beat*(1-sign*errors[i]/34);
                    tap.Tap(tap.Target);
                    tap.Tap(tap.Target);
                    if(!tap.Message.StartsWith(labels[i])||tap.Score!=round.Score+points[i]||tap.RingRadius!=round.RingRadius||tap.TimingWindow!=width||tap.Beat!=beat) throw new Exception("Timing tap");
                    tap.Tick(.6);
                    if(points[i]==0) {
                        if(tap.Misses!=1||tap.RingRadius!=round.RingRadius||tap.TimingWindow!=width||tap.Beat!=beat) throw new Exception("Timing miss");
                    } else if(spin<4) {
                        if(tap.TimingWindow>=width||tap.TimingPerfect>=line||tap.Beat>=beat) throw new Exception("Timing progression");
                        if(mode==0&&tap.RingRadius>=round.RingRadius) throw new Exception("Ring radius");
                    }
                }
                round.Age=beat;round.Tap(round.Target);round.Tick(.6);
            }
            if(round.Score!=500) throw new Exception("Timing perfect round");
        }
    }
    void Check() {
        for(int tide=0;tide<3;tide++) {
            var html=BossPage(tide);
            if(!html.Contains("native&amp;boss="+tide+"&amp;")||!html.Contains("data:image/png;base64,")||html.Contains("'cast.wav'")||
                html.Contains("'BossEffects.wav'")||!html.Contains("const hearts=3")||
                !html.Contains("chrome.webview")||html.Contains("&amp;wardrobe=")||!html.Contains("data:audio/mpeg;base64,")||html.Contains(".mp3'"))
                throw new InvalidDataException("Incomplete offline boss preview");
        }
        TimingChecks();
        File.WriteAllText("test.txt","Deskpond Windows x64\n");
        var mix=new Save();
        Require(mix.Gain(true)==1&&mix.Gain(false)==1&&VolumePercent(0)==0&&VolumePercent(199)==50&&VolumePercent(500)==100,"Volume defaults and slider limits");
        mix.SetVolume(true,24);mix.SetVolume(false,92);mix.ToggleMute(false);
        Require(mix.Silent(false)&&mix.Level(false)==92&&mix.Gain(true)==.4,"Independent music and effects");
        mix.ToggleMute(false);mix.SetVolume(true,0);
        Require(!mix.Silent(false)&&mix.Level(false)==92&&mix.Silent(true),"Unmute and zero volume");
        Require(!s.NoMusic&&TideThemes.All(name=>File.Exists(Asset(name+".m4a"))),"Three lake themes");
        Require(GameThemes.SequenceEqual(new[]{"Rings","Chase","Bubbles","Dial"})&&
            GameThemes.All(name=>File.Exists(Asset(name+".m4a"))),"Four minigame themes");
        Require(Environment.Is64BitProcess&&tray.Visible&&home.IsVisible,"Startup and tray");
        Require(Enumerable.Range(0,Catalog.Fish.Length).All(i=>Sprite(i).PixelWidth==204)&&Catalog.Fish.Length>=106,"Species portraits");
        Require(Enumerable.Range(0,1000).GroupBy(Encounter.Rarity).Select(g=>g.Count()).SequenceEqual(new[]{520,280,140,50,10}),"Rarity distribution");
        Require(Encounter.Pool(4)==2&&Encounter.Pool(5)==0&&Encounter.Pool(12)==1&&Encounter.Pool(18)==2,"Pool edges");
        Require(Enumerable.Range(0,4).Select(i=>RandomGame()).Distinct().Count()==4,"Game mix");
        Require(s.Pace==1&&Save.Rates.Length==3,"Default frequency and available speeds");
        var ranges=new[]{(300,900),(900,1800),(1800,3600)};
        for(int i=0;i<ranges.Length;i++) {
            s.Pace=i;
            var (low,high)=ranges[i];
            Require(s.Delay(0)==low&&s.Delay(.5)==(low+high)/2.0&&s.Delay(1)==high,"Ripple timing "+i);
        }
        s.Pace=1;
        Require(Newer("1.14.0","1.13.0")=="1.14.0" && Newer("1.9.0","1.13.0")==null && Newer("1.13.0","1.13.0")==null,"Update comparison");
        foreach(var invalid in new[]{"1.14","2.0.0-beta","1.0.0/other","1.2.3.4"}) {
            try { Newer(invalid,Save.Version);throw new Exception("Invalid release accepted"); } catch(FormatException) {}
        }
        available=json.Deserialize<Feed>("{\"windows\":{\"version\":\"1.14.3\"}}").windows.version;
#if DESKPOND_INSTALLER
        Require(storeBuild && Packaged(), "Installer keeps ZIP updates disabled");
#endif
        CheckInstaller();
#if DESKPOND_STORE
        CheckStoreUpdates();
#endif
        Capture(home,"Update");
        available=null;
        Capture(home,"Lake");
        double savedTime=now;
        for(int i=0;i<3;i++) {
            now=savedTime+2*i;
            GreetCat();GreetCat();now+=.55;
            Require(DockPose()==7+16*i,"Dock greeting "+i);
            Capture(home,"DockGreeting"+i);
        }
        now=savedTime;helloStart=-2;
        var weekday=new DateTime(2026,12,28,10,0,0);
        Require(s.FirstRippleDelay(weekday)==8&&next==8,"First ripple starts in eight seconds");
        Require(new Save{Paused=true}.FirstRippleDelay(weekday)==0&&new Save{Quiet=true}.FirstRippleDelay(weekday)==0,"No fast ripple when paused or quiet");
        DismissHome();
        Require(!home.IsVisible&&next==8,"Closing Lake keeps the first countdown");
        Open();
        next=0;
        Tick();
        Require(spot.IsVisible&&home.IsVisible&&s.FirstRippleShown&&next-now>=900,"First ripple alongside the Lake, then normal pace");
        Require(Save.Load().FirstRippleShown&&!Save.Load().NeedsFirstRipple,"First ripple shown once across launches");
        Capture(home,"FirstCast");
        DismissHome();
        Require(spot.IsVisible&&!home.IsVisible,"Closing Lake keeps first ripple");
        Open();
        Surface();Capture(spot,"Ripple");
        Require(next-now>=900,"Manual ripple uses normal delay afterward");
        Require(spot.IsVisible&&!home.IsVisible,"Desktop ripple");
        Require(Theme()==null,"Silent ripple");
        for(int m=0;m<4;m++) for(int g=0;g<5;g++) {
            Start(m,g);r.Phase=0;r.Age=m==1?0:r.Beat*.72;
            if(g==0) {
                Require(Theme()==GameThemes[m],"Music for "+Encounter.Games[m]);
                s.NoMusic=true;
                Require(Theme()==null,"Muted "+Encounter.Games[m]);
                s.NoMusic=false;
                Capture(game,"Play"+m);
                Require(corner.IsVisible&&!corner.Shell.ShowActivated,"Passive cat panel");
                Capture(corner,"Corner"+m);
            }
            if(m==1) {
                for(int i=0;i<101;i++){r.Tap(r.Target);if(r.Tick(.05)) break;}
            } else {
                if(m==2) r.Tap(r.Target);
                for(int i=0;i<5;i++) {
                    r.Age=m==2?.1:r.Beat;
                    r.Tap(r.Target);
                    r.Tick(.6);
                }
            }
            if(r.Score!=500||s.Finish(r)!=0) throw new Exception("Scoring "+m+" "+g+" "+r.Score);
        }
        Require(s.Book.Count==0&&s.Coins==0&&s.Best.Count(b=>b==500)==20,"All games and tiers, isolated practice scores");
        Start(0);r.Age=r.Beat;r.Attempt=4;r.Score=400;
        Capture(game,"Rings");Tap(r.Target);r.Pause=.001;now=-1;Tick();
        Require(ended&&s.Coins>0&&s.Book.Count==1,"Packaged catch, payout and journal");
        Require(Theme(12)=="Afternoon","Results music");
        Capture(game,"Reeling");
        Require(LiftAge(.4)==0 && LiftAge(RevealAt)>.8,"Live pier leads result");
        cornerResult=now-1.65;
        Capture(game,"Catch");
        cornerResult=now-1.52;
        Capture(corner,"CornerCatch");
        int prior=r.Score;
        r.Score=0;
        Capture(corner,"CornerEmpty");
        r.Score=prior;
        Require(emptySheet.PixelWidth==2080&&emptySheet.PixelHeight==792,"Empty hook sheet");
        SyncCorner();
        Require(corner.IsVisible,"Live pier holds the catch");
        cornerResult=now-FinishAt-.01;
        SyncCorner();
        Require(!corner.IsVisible,"Result panel fades out");
        s.Coins=50000;
        for(int i=0;i<23;i++) if(!s.Equip(i)) throw new Exception("Shop "+i);
        s.Decor=new System.Collections.Generic.List<int>{11,13,16};s.Scene=19;
        s.Automatic=false;
        s.Lineup=new System.Collections.Generic.List<int>{2,10,14,23,32};
        for(int i=0;i<5;i++) s.Book.Add(new Catch{Id=i,MM=100,Date=DateTime.Now});
        s.Write();var saved=Save.Load();
        Require(saved.Rod==10&&saved.Lineup.Count==5&&saved.Book.Count==6&&saved.Best[20]==500,"Save round trip");
        saved.Place(16).X=288;
        saved.Placed=true;saved.Left=91;saved.Top=142;saved.Width=520;
        saved.Rank=8;saved.Progress=1;saved.Quiet=true;
        saved.SetVolume(true,42);saved.SetVolume(false,71);saved.NoMusic=true;
        saved.Write();
        var legacy=File.ReadAllText(Save.FileName).Replace("<SavedWith>"+Save.Version+"</SavedWith>","");
        Require(!legacy.Contains("SavedWith"),"Pre-notifier fixture");
        File.WriteAllText(Save.FileName,legacy);
        var restored=Save.Load();
        Require(restored.Silent(true)&&restored.Level(true)==42&&restored.Level(false)==71,"Volume and mute settings survived upgrade");
        restored.Write();
        Require(File.ReadAllText(Save.FileName+".upgrade")==legacy && json.Serialize(restored)==json.Serialize(saved),"Full upgrade snapshot and field equality");
        var current=File.ReadAllText(Save.FileName);
        saved.Pace=3;
        saved.Write();
        var migrated=Save.Load();
        Require(migrated.Pace==1 && migrated.Coins==saved.Coins && migrated.Book.Count==saved.Book.Count,"Legacy ripple speed and progress");
        File.WriteAllText(Save.FileName,"broken");
        try {Save.Load();throw new Exception("Damaged data accepted");} catch(InvalidDataException) {}
        Require(File.ReadAllText(Save.FileName)=="broken" && File.ReadAllText(Save.FileName+".upgrade")==legacy,"Keep damaged file and upgrade backup");
        File.WriteAllText(Save.FileName,current);
        for(int i=1;i<=4;i++){Open(i);Capture(home,"Page"+i);}
        Open(2);tab=2;Capture(home,"Shop");
        Close();ToggleTank();ResizeTank(560);Interact(true);
        Require(Theme()==null,"Aquarium silent by default");
        ToggleAquariumMusic();
        Require(Enumerable.Range(0,24).All(h=>Theme(h)==(h<5||h>=18?"Night":h<12?"Morning":"Afternoon"))
            &&Save.Load().AquariumMusic,"Aquarium music by local hour and persistence");
        s.NoMusic=true;
        Require(Theme()==null,"Aquarium respects mute");
        s.NoMusic=false;
        Start(1,0);
        Require(Theme()=="Chase","Minigame takes priority");
        Close();
        Require(Theme(5)=="Morning","Lake returns to aquarium");
        ToggleTank();
        Require(Theme()==null,"Hidden aquarium is silent");
        ToggleTank();
        Require(Theme(18)=="Night","Reopening tank restores music");
        ToggleAquariumMusic();
        Require(Theme()==null,"Aquarium music off");
        Interact(true);
        for(int i=0;i<360;i++){now+=.04;Swim(.04);}
        Capture(tank,"Aquarium");
        s.Lineup=new System.Collections.Generic.List<int>{2,72,14,13,18,86};
        for(int i=0;i<120;i++){now+=.04;Swim(.04);}
        Require(school.All(f=>f.Cycle!=null&&f.Cycle.Frame(-.5).PixelWidth==(f.Cycle.Crisp?160:240)&&f.Cycle.Frame(0)==f.Cycle.Frame(2*Math.PI)),"Swim cycles and reverse gait");
        Require(school.Where(f=>f.Bed).All(f=>f.Y>=210)&&school.Single(f=>f.Sideways).Face==-1,"Crab orientation and floor contact");
        Capture(tank,"Swimmers");
        Interact(false);Capture(tank,"Glass");
        Require(tank.IsVisible&&!interactive,"Silent aquarium and click-through toggle");
        ToggleTank();Close();
        CheckParity();
    }
}

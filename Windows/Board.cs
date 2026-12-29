using System;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using static System.Math;
using static View;

partial class Deskpond {
    static class DockSprites {
        internal static readonly BitmapSource Lake=Load("Dock.png"), Cat=Load("DockCat.png");
        internal static readonly BitmapSource[] Water=new BitmapSource[60], Poses=new BitmapSource[50];
    }
    readonly View corner=new View(208,88,false);
    static class CornerArt {
        internal static readonly BitmapSource Sheet=Load("Corner.png");
        internal static readonly BitmapSource[] Frames=new BitmapSource[288];
    }
    double cornerStart,cornerResult;
    SwimCycle cornerCycle;
    void DrawCorner() {
        double age=Max(0,now-(ended?cornerResult:cornerStart));
        int index=ended?(r.Score>=r.Goal?36:66)+Min(29,(int)(age*20)):
            age<.8?(int)(age*20):16+(int)(age*5)%20;
        int k=96*Encounter.Pool(DateTime.Now.Hour)+index;
        var picture=CornerArt.Frames[k]??(CornerArt.Frames[k]=new CroppedBitmap(CornerArt.Sheet,new Int32Rect(k%12*208,k/12*88,208,88)));
        var d=corner.D;
        d.DrawImage(picture,new Rect(0,0,208,88));
        var pose=CornerFrames.Pose;
        d.PushTransform(new TranslateTransform(pose[index,0],pose[index,1]-4));
        d.PushTransform(new ScaleTransform(.5,.5));
        corner.Bobber(0,0,FloatColor);
        d.Pop();d.Pop();
        if(!ended||cornerCycle==null||r.Score<r.Goal) return;
        d.PushClip(new RectangleGeometry(new Rect(0,0,208,74)));
        d.PushTransform(new TranslateTransform(pose[index,2],pose[index,3]));
        d.PushTransform(new RotateTransform(pose[index,5]*.001*180/PI));
        double unit=pose[index,4]*.001;
        d.DrawImage(cornerCycle.Frame(age*4+5*(1-Exp(-4*age))),new Rect(-20*unit,-15*unit,40*unit,30*unit));
        d.Pop();d.Pop();d.Pop();
    }
    double helloStart=-2;
    int greeting=2;
    void GreetCat() {
        if(page!=0||available!=null||now-helloStart<.2) return;
        helloStart=now;
        greeting=(greeting+1)%3;
    }
    int DockPose() {
        double age=now-helloStart;
        if(age>=0&&age<1.6) return 2+16*greeting+(int)(age*10);
        return (int)(now*5)%23==22?1:0;
    }
    void DrawDock(View v,int pool) {
        var box=new Rect(16,61,424,170);
        double sx=box.Width/208,sy=box.Height/88;
        int frame=(int)(now*5)%20,i=20*pool+frame,k=DockPose();
        var lake=DockSprites.Water[i]??(DockSprites.Water[i]=new CroppedBitmap(DockSprites.Lake,new Int32Rect(i%5*208,i/5*88,208,88)));
        var cat=DockSprites.Poses[k]??(DockSprites.Poses[k]=new CroppedBitmap(DockSprites.Cat,new Int32Rect(k%10*80,k/10*56,80,56)));
        v.D.DrawImage(lake,box);
        v.D.DrawImage(cat,new Rect(box.X+16*sx,box.Y+8*sy,80*sx,56*sy));
        double t=frame/5.0;
        v.Bobber(box.X+(106+(int)(5*Sin(t*1.6)))*sx,box.Y+(73+(int)(1.6*Sin(t*4)))*sy,FloatColor);
        if(available==null) v.Hit(box.X+34*sx,box.Y+29*sy,34*sx,33*sy,GreetCat);
    }
    int page, tab, row, detail=-1;
    string[] pools={"Morning","Afternoon","Night"};
    string[] labels={"Lake","Journal","Tackle","Scores","Settings"};
    string Length(int mm)=>(mm/10.0).ToString("0.0")+" cm";
    void DrawHome() {
        var v=home;
        v.Box(0,0,456,530,Panel,16);
        v.Text("D E S K P O N D",20,13,21,Gold);
        v.Text(s.Coins+" coins",380,17,16,Gold,2);
        v.Button("×",402,11,36,34,DismissHome,Blue,21);
        for(int i=0;i<labels.Length;i++) {
            int id=i;
            v.Button(labels[i],14+86*i,474,82,39,()=>Open(id),page==i?Gold:Blue);
        }
        if(page==0) {
            v.D.PushClip(new RectangleGeometry(new Rect(16,61,424,170),14,14));
            int pool=Encounter.Pool(DateTime.Now.Hour);
            DrawDock(v,pool);
            v.D.Pop();
            if(available!=null) {
                v.Box(25,86,406,119,Ink,12,.97);
                v.Text("Deskpond "+available+" is available",228,96,18,Gold,1);
                v.Text("Your catches and gear stay on this PC.",228,124,13,White,1);
                v.Button("Update & Restart",42,153,181,37,InstallUpdate,Mint);
                v.Button("Remind me later",233,153,181,37,Later);
            }
            v.Text(pools[pool]+" pool",20,244,22);
            v.Text(s.Book.Select(c=>c.Id).Distinct().Count()+" / 105 found",435,250,15,Mint,2);
            if(s.Book.Count==0) {
                string hint=spot.IsVisible?"Click the ripple on your desktop!":
                    s.Paused?"Ripples paused":!s.Allowed(DateTime.Now)?"Quiet hours":
                    s.NeedsFirstRipple&&next-now<=8?"Your first ripple in "+Max(1,(int)Ceiling(next-now))+"s":"Click a ripple to hook a fish.";
                v.Text(hint,20,275,16);
                v.Text("Reopen from the bobber in your system tray.",20,296,14,Soft);
            } else {
                v.Text("Rank "+s.Rank+"    "+s.Mission,20,281,15,Soft);
            }
            v.Button(s.Paused?"Resume ripples":spot.IsVisible?"Cast now":s.Book.Count==0?"Show ripple now":"Show a ripple",
                16,321,205,46,()=>{if(s.Paused) Pause();else if(spot.IsVisible) Start(RandomGame());else Surface();},Mint,17);
            v.Button(tank.IsVisible?"Hide Aquarium":"Show Aquarium",231,321,209,46,()=>{ToggleTank();Close();});
            v.Text("PRACTICE",19,380,12,Mint);
            for(int i=0;i<4;i++) { int mode=i; v.Button(Encounter.Games[i],16+i*107,404,102,43,()=>Start(mode,0),Blue,13); }
        }
        if(page==1) Journal();
        if(page==2) Shop();
        if(page==3) Scores();
        if(page==4) Settings();
    }
    void Tabs(string[] names) {
        int w=426/names.Length;
        for(int i=0;i<names.Length;i++) {
            int n=i;
            home.Button(names[i],16+i*w,62,w-5,33,()=>{tab=n;row=0;detail=-1;},tab==i?Mint:Blue);
        }
    }
    void Pages(int count) {
        if(count<=1) return;
        home.Button("Previous",16,421,108,35,()=>row=(row+count-1)%count);
        home.Text((row+1)+" / "+count,228,429,14,Soft,1);
        home.Button("Next",332,421,108,35,()=>row=(row+1)%count);
    }
    void Journal() {
        var v=home;
        Tabs(pools);
        if(detail>=0) {
            var f=Catalog.Fish[detail];
            var history=s.Book.Where(c=>c.Id==detail).Reverse().ToList();
            v.Fish(detail,96,169,140);
            v.Text(f.Name,184,127,20);
            v.Text(Encounter.Tiers[detail%35/7]+"    "+Length(history.Max(c=>c.MM)),184,160,15,Mint);
            v.Button(s.Lineup.Contains(detail)?"Remove from tank":s.Lineup.Count>=6?"Tank full (6)":"Add to tank",184,192,244,34,()=>{
                if(!s.Lineup.Remove(detail)&&s.Lineup.Count<6) s.Lineup.Add(detail);
                s.Write();
            },Blue);
            v.Text(f.Fact,20,242,15,Soft,0,418);
            int n=0;
            foreach(var c in history.Skip(row*4).Take(4)) v.Text(c.Date.ToString("dd MMM yyyy   h:mm tt")+"      "+Length(c.MM),23,295+26*n++,15);
            v.Button("‹  Back",322,359,106,37,()=>{row=detail%35/5;detail=-1;});
            Pages((history.Count+3)/4);return;
        }
        for(int i=0;i<5;i++) {
            int id=tab*35+row*5+i, y=107+i*61,grade=id%35/7;
            var caught=s.Book.Where(c=>c.Id==id).ToList();
            v.Box(16,y,424,56,Ink);
            v.Fish(id,56,y+28,72,false,caught.Count==0);
            v.Text(caught.Count>0?Catalog.Fish[id].Name:"???",101,y+5,16);
            v.Text(Encounter.Tiers[grade],101,y+28,13,Grades[grade]);
            if(caught.Count>0) {
                v.Text((s.Lineup.Contains(id)?"In tank   ":"")+"×"+caught.Count,425,y+6,14,Mint,2);
                v.Text("Best "+Length(caught.Max(c=>c.MM)),425,y+28,13,Soft,2);
                v.Hit(16,y,424,56,()=>{detail=id;row=0;});
            }
        }
        Pages(7);
    }
    void Shop() {
        Tabs(new[]{"Rods","Floats","Decor","Scenes"});
        int[] ids=new[]{new[]{0,1,2,6,7,8,9,10},new[]{3,4,5},Enumerable.Range(11,8).ToArray(),new[]{19,20,21,22}}[tab];
        var v=home;
        int n=0;
        foreach(int id in ids.Skip(row*4).Take(4)) {
            int y=108+76*n++; var item=Catalog.Items[id];
            v.Box(16,y,424,70,Ink);
            if(tab==2) v.D.DrawImage(Ornament(id),new Rect(21,y+7,55,55));
            else if(tab==3) v.D.DrawImage(Scenery(id),new Rect(21,y+18,58,33));
            else if(tab==1) v.Bobber(51,y+36,new[]{0xff5949,Mint,Gold}[id-3]);
            else {v.Line(32,y+55,65,y+12,Gold,4);v.Dot(44,y+44,7,Mint,3);v.Line(65,y+12,66,y+45,Soft);}
            v.Text(item.Name,87,y+5,16,Gold);
            v.Text(item.Detail,87,y+28,12,Soft,0,226);
            string t=s.Equipped(id)?(tab==2?"Remove":"In use"):s.Has(id)?"Equip":item.Price+" coins";
            v.Button(t,324,y+17,105,36,()=>{if(s.Equip(id)) s.Write();},s.Has(id)?Blue:s.Coins>=item.Price?Mint:Panel);
        }
        Pages((ids.Length+3)/4);
        if(tab==2&&s.Decor.Count>0) v.Button("Arrange",169,420,118,37,()=>{Close();if(!tank.IsVisible)ToggleTank();Interact(true);arrange=true;},Mint);
    }
    void Scores() {
        Tabs(new[]{"Fishing","Practice"});
        for(int j=0;j<4;j++) {
            int y=119+j*84;
            home.Text(Encounter.Games[j],20,y,17);
            for(int k=0;k<5;k++) {
                int x=58+85*k;
                home.Text(Encounter.Tiers[k],x,y+27,12,Grades[k],1);
                home.Text(s.Best[tab*20+j*5+k].ToString(),x,y+46,16,White,1);
            }
        }
    }
    bool? slidingMusic;
    const int TrackLeft=110, TrackWidth=178;
    static int VolumePercent(double x)=>(int)Round(100*Max(0,Min(1,(x-TrackLeft)/TrackWidth)));
    void DragVolume(Point p) {
        if(!slidingMusic.HasValue) return;
        s.SetVolume(slidingMusic.Value,VolumePercent(p.X));
        Audio();
        home.InvalidateVisual();
    }
    void FinishVolume() {
        if(!slidingMusic.HasValue) return;
        bool music=slidingMusic.Value;
        slidingMusic=null;
        s.Write();
        if(!music) Sound("pop");
    }
    void VolumeRow(int y,bool music) {
        int level=s.Level(music);
        bool silent=s.Silent(music);
        int accent=silent?Soft:music?Mint:Gold;
        double fill=TrackWidth*level/100.0;
        home.Box(20,y,416,43,Ink);
        home.Text(music?"Music":"Effects",32,y+11,15);
        home.Box(TrackLeft,y+18,TrackWidth,8,Blue,4);
        home.Box(TrackLeft,y+18,fill,8,accent,4);
        home.Dot(TrackLeft+fill,y+22,9,accent);
        home.Dot(TrackLeft+fill,y+22,3,Ink);
        home.Text(level+"%",342,y+12,14,accent,2);
        home.Hit(TrackLeft-12,y,TrackWidth+24,43,()=>{
            if(!home.CaptureMouse()) return;
            slidingMusic=music;
            DragVolume(home.MouseAt);
        });
        home.Button(silent?"Unmute":"Mute",352,y+5,76,33,()=>{
            s.ToggleMute(music);
            s.Write();Audio();
            if(!music) Sound("pop");
        });
    }
    void Settings() {
        int y=72;
        void Option(string text,Action change) {
            home.Button(text,20,y,416,43,()=>{change();s.Write();Schedule();Audio();});
            y+=54;
        }
        Option("Ripple frequency    "+Save.Rates[s.Pace].Label,()=>s.Pace=(s.Pace+1)%Save.Rates.Length);
        Option(s.Paused?"Resume ripples":"Pause ripples",Pause);
        Option("Quiet weekdays 9 AM to 4 PM    "+(s.Quiet?"On":"Off"),()=>s.Quiet=!s.Quiet);
        VolumeRow(y,true);y+=54;
        VolumeRow(y,false);y+=54;
        Option("Aquarium glass    "+(s.NoGlass?"Off":"On"),()=>s.NoGlass=!s.NoGlass);
#if DESKPOND_STORE
        home.Button(StoreButton,20,y,242,43,StoreClick,storeBusy?Blue:Mint);
        home.Button("Quit Deskpond",272,y,164,43,Exit);
        home.Text(storeStatus,228,y+46,13,Soft,1);
#else
        Option("Quit Deskpond",Exit);
#endif
    }
}

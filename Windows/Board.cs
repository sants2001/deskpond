using System;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using static System.Math;
using static View;

partial class Deskpond {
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
        return (int)(now*5)%23==22?1:50+(int)(now*5)%10;
    }
    void DrawDock(View v,int pool) {
        var box=new Rect(16,61,424,170);
        double sx=box.Width/208,sy=box.Height/88;
        v.Lake(now,box,pool,s.Float,s.AnglerLook,s.PierLook,DockPose(),s);
        if(available==null) v.Hit(box.X+39*sx,box.Y+29*sy,38*sx,38*sy,GreetCat);
    }
    int page, tab, row, detail=-1;
    string[] pools={"Morning","Afternoon","Night"};
    string[] labels={"Lake","Journal","Tackle","Scores","Settings"};
    string Length(int mm)=>(mm/10.0).ToString("0.0")+" cm";
    const int Coffee=0x492c39, Pine=0x21564f, Sepia=0x79413b, Brass=0xc88158, Honey=0xffdfa4, Velvet=0x251d31, Walnut=0x51374c;
    void DisplayCase(int x,int y,int w,int h,int face,int rim) {
        home.Box(x,y,w,h,rim,6);
        home.Box(x+2,y+2,w-4,h-4,face,4);
    }
    void Jewel(int x,int y,int tint) {
        for(int i=-4;i<=4;i++) {
            int size=4-Abs(i);
            home.Box(x-size-1,y+i,2*size+3,1,Coffee,0);
            if(size>0) home.Box(x-size+1,y+i,2*size-1,1,tint,0);
        }
        home.Box(x-1,y-2,2,2,White,0);
    }
    static readonly string[][] Emblems={
        new[]{"....##....","...#..#...","..######..",".#rrrrrr#.","..#yyyy#..","..#ywwy#..","..#yyyy#..",".#rrrrrr#.","..######..","....rr...."},
        new[]{"...#..#...","..#p##p#..",".#wpwppp#.","#pppwrppp#",".#wryyrp#.",".#pryyrw#.","#ppprpppp#",".#wpp#wp#.","..###.##..",".........."},
        new[]{"...###....","..#yy#..b.",".#yy#..bwb","#yyy#...b.","#yyy#.....","#yyyy#...#","#yyyyy###b",".#yyyyyy#.","..#bybb#..","...####..."}
    };
    static readonly string[][] Icons={
        new[]{".....#....",".....#....","...####...","..#wrrr#..","..#rrrr#..",".b#wwww#b.","b..####..b","bb......bb","..bbbbbb.."},
        new[]{"...####...",".....#....","..######..",".#ywwwwy#.","#ywww#wwy#","#wwww#www#","#wwww###w#","#ywwwwwwy#",".#ywwwwy#.","..######.."},
        Emblems[2],
        new[]{"###########","#wwbbbbbbb#","#wbbbbbwwb#","#bbb#yybbb#","#bb#yry#by#","#bbb#yybbb#","#bbbbbbbwb#","#yygggggyy#","###########"},
        new[]{"....##....","...#rr#...","..#ryyr#..",".#rywwyr#.","#rrrrrrrr#",".#wwwwww#.",".#ww##ww#.",".#ww#yww#.",".#gg##gg#.","##########"},
        new[]{"...####...","..#yyyy#..",".#ywwwry#.","#ywwyyrry#","#ywywyrry#","#yyywyrry#","#yryyyrry#",".#yrrrry#.","..#yyyy#..","...####..."}
    };
    void Badge(int x,int y,string[] rows) {
        for(int r=0;r<rows.Length;r++) for(int i=0;i<rows[r].Length;i++) {
            char pixel=rows[r][i];
            if(pixel=='.') continue;
            int color=pixel=='w'?0xfff8dc:pixel=='y'?0xffce64:pixel=='r'?0xe06347:
                pixel=='b'?0x41bebf:pixel=='p'?0xff97b5:pixel=='g'?0x377355:Ink;
            home.D.DrawRectangle(B(color),null,new Rect(x-rows[r].Length+2*i,y-rows.Length+2*r,2,2));
        }
    }
    static readonly int[] Letters={
        30,17,17,17,17,17,30,31,16,16,30,16,16,31,
        15,16,16,14,1,1,30,17,18,20,24,20,18,17,
        30,17,17,30,16,16,16,14,17,17,17,17,17,14,
        17,25,25,21,19,19,17,30,17,17,17,17,17,30
    };
    void CabinHeader() {
        for(int i=0;i<Letters.Length;i++) for(int bit=0;bit<5;bit++) {
            if((Letters[i]&(16>>bit))==0)continue;
            int x=20+18*(i/7)+3*bit,y=16+3*(i%7);
            home.Box(x,y+3,3,3,0x9a503c,0);
            home.Box(x,y,3,3,i%7<4?0xfff2d4:Gold,0);
        }
        Badge(301,28,Icons[5]);
        home.Cell(s.Coins.ToString("N0"),316,15,68,18,Gold,2);
    }
    void OptionIcon(int x,int y,int kind)=>Badge(x,y,Icons[kind]);
    void Paper(int y,int h) {
        home.Box(16,y,424,h,0xb86b49,6);
        home.Box(18,y+2,420,h-5,0xffdfa4,5);
        home.Box(22,y+2,412,2,0xffefc1,0);
    }
    void OpenStyle(int section) {
        page=2;tab=section;detail=-1;row=0;lakeTrial=-1;
    }
    void StyleDoors(int y) {
        for(int i=0;i<2;i++) {
            int x=16+i*215,section=4+i;
            bool selected=page==2&&tab==section;
            home.Box(x,y+2,209,50,Ink,6);
            home.Box(x,y,209,50,selected?Gold:0xaa604c,6);
            home.Box(x+2,y+2,205,46,selected?0x245354:0x633641,5);
            home.Box(x+5,y+2,199,2,selected?0x74b79c:0xdb8a57,0);
            int shown=selected?StylePreview():i==0?s.AnglerLook:s.PierLook+7;
            if(i==0) home.MiniCat(shown,x+9,y+6);
            else home.MiniPier(shown-7,x+6,y+6,44,38);
            home.Text(i==0?"Wardrobe":"My lake",x+58,y+4,16,0xfff2d4);
            home.Text(Save.LakeNames[shown],x+58,y+25,13,selected?Mint:0xffc58a);
            if(!selected) {
                home.Text("›",x+190,y+8,21,Gold,1);
                home.Hit(x,y,209,50,()=>OpenStyle(section));
            }
        }
    }
    int frameChoice;
    double arrived;
    static readonly string[][] FrameArt={new string[]{},new string[]{"......g...","..w..gh...","..wp.gg..h","ppyypp.ggh",".pwwp.gg..","..gp.gg...","hhhgggg...","gggg......"},new string[]{"...pp..p..","..pwwpp...","p.pwwp...p",".ppyypp...","..pwwpp..p",".pppp..p..","....p.....","..p......."},new string[]{"....y....w","....y...ww","...ywy...w",".yywwwyy..","...ywy....","....y...y.","....y.....","w........."}};
    void LakeRim(int n) {
        var v=home;
        int rim=new[]{Brass,0x398777,0xbc4b72,0x7564bb}[n];
        int tip=new[]{Gold,0xace78c,0xffb0c7,0xb6b8ff}[n];
        v.Box(16,59,424,2,rim,0);v.Box(16,231,424,2,rim,0);
        foreach(int x in new[]{16,437}) {
            if(n>0)v.Box(x,61,3,170,rim,0);
            foreach(int y in new[]{61,228}) {
                int dx=x==16?1:-1,dy=y==61?1:-1;
                v.Box(dx==1?x:x-9,y,12,3,tip,0);
                v.Box(x,dy==1?y:y-8,3,11,tip,0);
                for(int r=0;r<FrameArt[n].Length;r++) {
                    string row=FrameArt[n][r];
                    for(int j=0;j<row.Length;j++) {
                        char a=row[j];if(a=='.')continue;
                        int shade=a=='p'?0xff91ae:a=='y'?0xffce62:a=='g'?0x37a279:a=='h'?0xaeee84:0xfff7e8;
                        v.Box(x+dx*(2+2*j),y+dy*(2+2*r),2,2,shade,0);
                    }
                }
                if(n>0)for(int j=0;j<3;j++)v.Box(x+dx*(24+5*j),y+dy*2,3,2,tip,0);
            }
        }
    }
    void Arrival(double age) {
        if(age<0||age>1.65)return;
        for(int i=0;i<8;i++){
            double u=(age-i%4*.14)/1.2;
            if(u<=0||u>=1) continue;
            double x=(i<4?31:425)+(i<4?1:-1)*(i%4)*10+3*Sin(6*u+i);
            double y=210-(45+6*i)*u;
            home.D.PushOpacity(.64*Sin(PI*u));
            home.Dot(x,y,2+i%3,White,1);
            home.Box(x-1,y-2,2,1,White,0);home.D.Pop();
        }
    }
    void FrameShop() {
        var v=home;
        v.D.PushClip(new RectangleGeometry(new Rect(16,61,424,170)));
        DrawDock(v,Encounter.Pool(DateTime.Now.Hour));v.D.Pop();
        LakeRim(frameChoice);
        StyleDoors(243);
        v.Text("Lake frames",18,302,17,Honey);
        v.Text("Preview",436,305,13,Soft,2);
        for(int i=0;i<4;i++){
            int n=i;
            v.Button(Save.FrameNames[i],16+107*i,332,103,34,()=>frameChoice=n,i==frameChoice?Gold:Walnut);
        }
        Paper(378,75);
        bool owned=s.HasFrame(frameChoice),usingFrame=s.LakeFrame==frameChoice;
        int cost=owned?0:Save.FramePrices[frameChoice];
        v.Text(Save.FrameNames[frameChoice],29,387,17,Coffee);
        v.Text(owned?"In your collection":cost+" coins · permanent",29,416,14,Sepia);
        bool allowed=!usingFrame&&s.Coins>=cost;
        v.Button(usingFrame?"Equipped":owned?"Equip":allowed?"Buy & equip":"Need "+(cost-s.Coins)+" more",
            273,397,152,36,()=>{if(allowed&&s.WearFrame(frameChoice)){s.Write();Sound("pop");}},allowed?Mint:Walnut);
    }
    void PracticeRoom() {
        var v=home;
        v.Text("Practice",18,62,20,Honey);
        v.Text("No coins or catches",436,68,14,Soft,2);
        string[] hints={"Match gold to the white line","Keep your catch inside the ring","Pop fast for more points","Tap on the white center line"};
        for(int i=0;i<4;i++){
            int mode=i,y=102+i*80;
            DisplayCase(16,y,424,72,0x633641,Brass);
            v.Fish(new[]{2,10,16,25}[i],63,y+36,72);
            v.Text(Encounter.Games[i],114,y+11,17,White);
            v.Cell(hints[i],114,y+39,280,14,Honey);
            v.Text("›",414,y+15,24,Gold,1);
            v.Hit(16,y,424,72,()=>Start(mode,0));
        }
        v.Text("Tap the tier in a game to change difficulty.",228,430,14,Soft,1);
    }
    void Cabin(int pool) {
        var v=home;
        Paper(244,100);
        bool active=!s.Paused&&s.Allowed(DateTime.Now);
        string status=s.Paused?"Paused":active?"Watching":"Quiet hours";
        Badge(37,262,Emblems[Palette]);
        v.Cell(LakeSpots[Max(0,Min(3,s.Cove))],54,249,181,17,Coffee);
        v.Cell(pools[pool]+" · "+status,237,252,190,14,active?Pine:0x924538,2);
        if(s.Book.Count==0) {
            string hint=spot.IsVisible?"Click the ripple on your desktop!":
                active&&s.NeedsFirstRipple&&next-now<=8?"Your first ripple in "+Max(1,(int)Ceiling(next-now))+"s":"Click a ripple to hook a fish.";
            v.Text(hint,28,279,15,Coffee);
            v.Text("Reopen from the bobber in your system tray.",28,305,14,Coffee);
        } else {
            v.Cell(s.Book.Select(c=>c.Id).Distinct().Count()+"/"+Catalog.Fish.Length+" found   ·   "+s.Book.Count+" caught",28,276,400,14,Sepia);
            v.Cell("Rank "+s.Rank,28,301,74,14,Pine);
            v.Cell(s.Mission,107,301,320,14,Coffee);
            v.Box(28,328,400,5,0xd4a26e,2);
            if(s.Progress>0) v.Box(28,328,400*s.Progress/s.Goal,5,Pine,2);
        }
        if(s.Paused||s.Book.Count==0||spot.IsVisible) {
            v.Button(s.Paused?"Resume ripples":spot.IsVisible?"Cast now":"Show ripple now",16,356,208,43,
                ()=>{if(s.Paused)Pause();else if(spot.IsVisible)CastSpot();else Surface();},Mint,16);
        } else v.Button("Aquarium",16,356,208,43,()=>Open(7),Mint,16);
        v.Button("Practice",232,356,208,43,()=>Open(9),Walnut,16);
        v.Button("Boss journal",16,411,137,40,OpenJournal,Walnut);
        v.Button(Save.Currents[s.ActiveCurrent]+" current",160,411,137,40,()=>Open(6),Walnut);
        v.Button("Customize",304,411,136,40,()=>Open(10),Gold);
    }
    void DrawHome() {
        var v=home;
        v.Palette=(page>=0&&page<=4||page==7||page==9||page==10)?Palette:0;
        v.Box(0,0,456,530,Panel,16);
        bool cabin=(page>=0&&page<=4||page==7||page==9||page==10);
        if(cabin) {
            v.Box(0,0,456,530,0x824347,16);
            v.Box(3,3,450,524,0x301f35,14);
            v.Box(16,2,424,2,0xeaa46b,0);
            v.Box(16,464,424,2,0x9b5951,0);
        }
        labels[0]="Home";
        CabinHeader();
        v.Button("×",402,11,36,34,DismissHome,cabin?0x51374c:Blue,21);
        for(int i=0;i<labels.Length;i++) {
            int id=i;
            v.Button(labels[i],14+86*i,474,82,39,()=>Open(id),page==i&&!(page==2&&(tab==4||tab==5))?Gold:cabin?0x51374c:Blue);
        }
        if(page==0) {
            v.D.PushClip(new RectangleGeometry(new Rect(16,61,424,170),14,14));
            int pool=Encounter.Pool(DateTime.Now.Hour);
            DrawDock(v,pool);
            v.D.Pop();
            LakeRim(Max(0,Min(3,s.LakeFrame)));
            if(available==null&&SystemParameters.ClientAreaAnimation) Arrival(now-arrived);
            if(available!=null) {
                v.Box(25,86,406,119,Ink,12,.97);
                v.Text("Deskpond "+available+" is available",228,96,18,Gold,1);
                v.Text("Your progress stays on this device",228,124,13,White,1);
                v.Button("Update & Restart",42,153,181,37,InstallUpdate,Mint);
                v.Button("Remind me later",233,153,181,37,Later);
            }
            Cabin(pool);
        }
        if(page==6) DrawCurrents();
        if(page==7) LineupPage();
        if(page==9) PracticeRoom();
        if(page==10) FrameShop();
        if(page==1) Collection();
        if(page==2) Tackle();
        if(page==3) Scores();
        if(page==4) Settings();
    }
    int TabWood {
        get {
            if(page>=1&&page<=3) return Walnut;
            return Blue;
        }
    }
    void Tabs(string[] names) {
        int w=426/names.Length;
        for(int i=0;i<names.Length;i++) {
            int n=i;
            home.Button(names[i],16+i*w,62,w-5,33,()=>{tab=n;row=0;detail=-1;},tab==i?Mint:TabWood);
        }
    }
    void Pages(int count) {
        if(count<=1) return;
        home.Button("Previous",16,421,108,35,()=>row=(row+count-1)%count,TabWood);
        home.Text((row+1)+" / "+count,228,429,14,Soft,1);
        home.Button("Next",332,421,108,35,()=>row=(row+1)%count,TabWood);
    }
    void Journal() {
        var v=home;
        Tabs(pools);
        var group=global::Fish.InPool(tab);
        if(detail>=0) {
            var f=Catalog.Fish[detail];
            var history=s.Book.Where(c=>c.Id==detail).Reverse().ToList();
            v.Fish(detail,96,169,140);
            v.Text(f.Name,184,127,20);
            v.Text(Encounter.Tiers[f.Tier]+"    "+Length(history.Max(c=>c.MM)),184,160,15,Mint);
            v.Button(s.Lineup.Contains(detail)?"Remove from tank":s.Lineup.Count>=6?"Tank full (6)":"Add to tank",184,192,244,34,()=>{
                if(!s.Lineup.Remove(detail)&&s.Lineup.Count<6) s.Lineup.Add(detail);
                s.Write();
            },Blue);
            v.Text(f.Fact,20,242,15,Soft,0,418);
            int n=0;
            foreach(var c in history.Skip(row*4).Take(4)) v.Text(c.Date.ToString("dd MMM yyyy   h:mm tt")+"      "+Length(c.MM),23,295+26*n++,15);
            v.Button("‹  Back",322,359,106,37,()=>{row=Array.IndexOf(group,detail)/5;detail=-1;});
            Pages((history.Count+3)/4);return;
        }
        for(int i=0;i<5 && row*5+i<group.Length;i++) {
            int id=group[row*5+i], y=107+i*61,grade=Catalog.Fish[id].Tier;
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
        Pages((group.Length+4)/5);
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
        Tabs(new[]{"Fishing","Practice","Records"});
        if(tab==2) {PersonalRecords();return;}
        DisplayCase(16,112,424,311,Velvet,Brass);
        for(int k=0;k<5;k++) home.Cell(Encounter.Tiers[k],111+65*k,131,64,12,Grades[k],1);
        for(int j=0;j<4;j++) {
            int y=161+j*64;
            home.Box(20,y,416,1,Walnut,0);
            home.Cell(Encounter.Games[j],25,y+22,84,14,Honey);
            for(int k=0;k<5;k++) {
                int best=s.Best[tab*20+j*5+k],x=111+65*k;
                home.Box(x+4,y+13,56,38,best==500?0x66452a:Walnut,5);
                home.Cell(best==0?"·":best.ToString(),x+4,y+20,56,17,best==500?Gold:White,1);
            }
        }
        home.Button("Leaderboard ›",120,428,216,34,OpenDaily,Gold,14);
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
        int wood=Walnut,track=Velvet;
        home.Text(music?"Music":"Effects",32,y+11,15);
        home.Box(TrackLeft,y+18,TrackWidth,8,track,4);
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
        },wood);
    }
    void Settings() {
        home.Text("Settings",20,56,21,Honey);
        home.Button("Window size  /  "+(s.WindowPercent==0?"Auto":s.WindowPercent+"%"),224,54,216,33,
            ()=>ChooseSize(WindowSizes[(Array.IndexOf(WindowSizes,s.WindowPercent)+1)%WindowSizes.Length]),Walnut);
        Paper(94,144);
        Paper(340,79);
        void Option(int icon,string title,string state,int y,Action change,bool last=false) {
            OptionIcon(44,y+15,icon);
            home.Text(title,69,y+6,15,Coffee);
            int w=state.Length>7?175:97;
            home.Button(state,425-w,y,w,31,()=>{change();s.Write();Schedule();Audio();},state=="Off"?Walnut:Mint,14);
            if(!last) home.Box(29,y+37,396,1,0xd79d66,0);
        }
        Option(0,"Surprise ripples",s.Paused?"Off":"On",102,Pause);
        Option(1,"Frequency",Save.Rates[s.Pace].Label,149,()=>s.Pace=(s.Pace+1)%Save.Rates.Length);
        Option(2,"Quiet weekdays, 9 AM to 4 PM",s.Quiet?"On":"Off",196,()=>s.Quiet=!s.Quiet,true);
        DisplayCase(16,244,424,90,0x25454a,Brass);
        home.Box(30,288,396,1,0x507072,0);
        VolumeRow(245,true);
        VolumeRow(289,false);
        Option(3,"Aquarium glass",s.NoGlass?"Off":"On",344,()=>s.NoGlass=!s.NoGlass);
        Option(4,"Open at login",AtLogin()?"On":"Off",382,ToggleLogin,true);
        home.Button("Theme  /  "+new[]{"Cabin","Sakura","Aurora"}[Palette],16,425,180,32,()=>{s.Dashboard=(Palette+1)%3;s.Write();},Walnut);
        home.Button("Ripple FM",202,425,119,32,ToggleRadio,s.RadioOn?Mint:Walnut);
        home.Button("Quit",327,425,113,32,Exit,Walnut);
    }
}

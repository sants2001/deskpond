using System;
using System.Linq;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using static System.Math;

public partial class Save {
    public int AnglerLook, PierLook, HiddenBosses, Exhibit;
    public int LakeFrame;
    public List<int> Frames=new List<int>();
    internal static readonly string[] FrameNames={"Classic","Lilies","Sakura","Starlight"};
    internal static readonly int[] FramePrices={0,120,220,320};
    internal bool HasFrame(int i)=>i==0||Frames.Contains(i)||LakeFrame==i;
    internal bool WearFrame(int i) {
        if(!HasFrame(i)) {
            if(Coins<FramePrices[i])return false;
            Coins-=FramePrices[i];
            Frames.Add(i);
        }
        LakeFrame=i;
        return true;
    }
    public bool StormLight,Inkbrush,SharkTooth;
    internal bool Resident(int i)=>HasLake(i+3)&&(HiddenBosses&(1<<i))==0;
    internal bool CanExhibit(int pool)=>pool>=0&&pool<3&&global::Fish.InPool(pool)
        .Where(id=>Catalog.Fish[id].Tier==0).All(id=>Book.Any(c=>c.Id==id));
    public List<int> LakePurchases=new List<int>();
    public string[] BossBadges=new string[3];
    public long[] BossTimes=new long[15];
    public int[] BossWins=new int[3];
    internal int Wins(int tide)=>HasLake(tide+3)?5:Max(0,Min(4,BossWins[tide]));
    internal bool RecordBoss(int tide,int count) {
        if(count>5||count!=Wins(tide)+1) return false;
        int before=BossWins[tide];
        int slot=tide*5+count-1;
        long prior=BossTimes[slot];
        BossTimes[slot]=DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        BossWins[tide]=count;
        if(count==5) LakePurchases.Add(tide+3);
        try {Write();}
        catch {
            BossTimes[slot]=prior;
            BossWins[tide]=before;
            if(count==5) LakePurchases.Remove(tide+3);
            throw;
        }
        return true;
    }
    internal static readonly string[] LakeNames={"Straw hat","Raincoat","Pajamas","Captain Ink","Shark hood","Tide crown","Goggles","Timber","Bamboo","Shrine","Moonstone"};
    internal static readonly int[] LakeCosts={0,90,140,0,0,0,180,0,120,220,320};
    internal static bool TrophyLook(int id)=>id>=3&&id<=5;
    internal bool HasLake(int id)=>id==0||id==7||LakePurchases.Contains(id);
    internal bool WearingLake(int id)=>id==(id<7?AnglerLook:PierLook+7);
    internal bool EquipLake(int id) {
        if(id<0||id>=LakeCosts.Length||WearingLake(id)) return false;
        if(!HasLake(id)) {
            if(TrophyLook(id)||Coins<LakeCosts[id]) return false;
            Coins-=LakeCosts[id];
            LakePurchases.Add(id);
        }
        if(id<7) AnglerLook=id;
        else PierLook=id-7;
        return true;
    }
    internal bool ClaimLook(int id,string badge) {
        if(!TrophyLook(id)||HasLake(id)||!Guid.TryParseExact(BossBadges[id-3],"N",out var token)||
            !string.Equals(token.ToString("N").Substring(0,10),badge,StringComparison.OrdinalIgnoreCase)) return false;
        LakePurchases.Add(id);
        return EquipLake(id);
    }
    public int Current,Theme;
    public DateTime? CatUnlockedAt;
    public bool Automatic,CollectedCat,ShowCat;
    public List<int> Outfits=new List<int>(),Dressed=new List<int>();
    public static readonly int[][] Odds={new[]{52,28,14,5,1},new[]{45,28,18,7,2},new[]{38,28,21,10,3}};
    public static readonly string[] Currents={"Calm","Brisk","Wild"};
    public static readonly int[] Gates={1,4,10},Totals={0,20,75};
    public bool Unlocked(int n)=>Rank>=Gates[n]||Book.Count>=Totals[n];
    public int ActiveCurrent=>Unlocked(Current)?Current:0;
    public int BaitId=-1;
    public DateTime BaitUntil;
    public int ActiveBait(DateTime utc)=>utc<BaitUntil && BaitId>=0 && BaitId<Catalog.Baits.Length?BaitId:-1;
    public bool BuyBait(int id,DateTime utc) {
        var b=Catalog.Baits[id];
        if(ActiveBait(utc)>=0||Coins<b.Price) return false;
        Coins-=b.Price;
        BaitId=id;
        BaitUntil=utc.AddHours(b.Hours);
        return true;
    }
    public string BaitTime(DateTime utc) {
        int minutes=(int)Ceiling(Max(0,(BaitUntil-utc).TotalMinutes));
        return minutes/60+"h "+(minutes%60).ToString("00")+"m";
    }
    public static int[] Chances(int current,int bait) {
        var a=Odds[current];
        if(bait<0) return a;
        var b=Catalog.Baits[bait];
        return new[]{a[0]-b.Rare-b.Epic-b.Legendary,a[1],a[2]+b.Rare,a[3]+b.Epic,a[4]+b.Legendary};
    }
    public static int RollTier(int current,int ticket,int bait=-1) {
        var weights=Chances(current,bait);
        for(int i=0;i<5;i++) if((ticket-=weights[i]*10)<0) return i;
        throw new ArgumentOutOfRangeException(nameof(ticket));
    }
    public int[] Collected()=>Book.Select(c=>c.Id).Distinct().OrderBy(id=>id).ToArray();
    public void Pick(int id) {
        if(Automatic) Lineup.Clear();
        if(!Lineup.Remove(id)&&Lineup.Count<6) Lineup.Add(id);
        SetStock(Lineup.Count==0);
    }
    public void SetStock(bool auto) {
        Automatic=auto;
        if(auto) Lineup=Collected().Take(6).ToList();
    }
    internal void RestoreOutfits() {
        foreach(var species in Book.GroupBy(c=>c.Id)) {
            int id=species.Key;
            if(!Outfits.Contains(id)&&species.Count()>=Catalog.CostumeGoals[Catalog.Fish[id].Tier])
                Outfits.Add(id);
        }
    }
    internal void Land(Encounter e,Func<int,int> roll=null) {
        if(roll==null) roll=Encounter.Rng.Next;
        e.NewOutfit=!Outfits.Contains(e.Id)&&Book.Count(c=>c.Id==e.Id)+1>=Catalog.CostumeGoals[Catalog.Fish[e.Id].Tier];
        e.NewCat=!CollectedCat&&roll(1000)==0;
        if(e.NewOutfit) {Outfits.Add(e.Id);Dressed.Add(e.Id);}
        var date=DateTime.Now;
        if(e.NewCat) {CollectedCat=ShowCat=true;CatUnlockedAt=date;}
        e.WeightMG=Mass(e.Id,e.MM,.86+.28*Encounter.Rng.NextDouble());
        Book.Add(new Catch{Id=e.Id,MM=e.MM,WeightMG=e.WeightMG,Date=date,Cove=Cove,Costume=e.NewOutfit});
        if(Automatic) SetStock(true);
    }
    internal static long Mass(int id,int mm,double condition)=>
        Max(1L,(long)Floor(PrivateArt.Grams[id]*1000d*Pow(mm/(double)Catalog.Fish[id].MaxMM,3)*condition+.5));
    internal class Entry {
        public int Id,Count,Length;
        public long MG;
    }
    internal Entry[] Records(DateTime? day,int sort) {
        return Book.Where(c=>day==null||c.Date.Date==day.Value.Date).GroupBy(c=>c.Id)
            .Select(g=>new Entry{Id=g.Key,Count=g.Count(),Length=g.Max(c=>c.MM),MG=g.Max(c=>c.WeightMG)})
            .OrderByDescending(r=>sort==0?r.Count:sort==1?r.Length:r.MG)
            .ThenBy(r=>Catalog.Fish[r.Id].Name,StringComparer.Ordinal).ToArray();
    }
}

partial class View {
    static class Sheets {
        internal static readonly BitmapSource Docks=Load("LakePiers.png");
        internal static readonly BitmapSource[] Decks=new BitmapSource[144],Looks=new BitmapSource[7],Poses=new BitmapSource[7*143];
        internal static readonly BitmapSource FloatSheet=Load("Floats.png");
        internal static readonly BitmapSource[] Floats=new BitmapSource[3];
        internal static readonly BitmapSource Gear=Load("Gear.png"),Ripple=Load("Ripple.png");
        internal static readonly BitmapSource[] Ripples=new BitmapSource[72],Tools=new BitmapSource[33];
        internal static readonly BitmapSource Wardrobe=Load("Wardrobe.png"), Cat=Load("Paddles.png");
        internal static readonly BitmapSource[] Outfits=new BitmapSource[Catalog.Fish.Length], Paddles=new BitmapSource[64], Water=new BitmapSource[60];
    }
    public static BitmapSource Outfit(int id)=>Sheets.Outfits[id]??(Sheets.Outfits[id]=
        id>=AtlasCount?ReefPortrait(id,true):new CroppedBitmap(Sheets.Wardrobe,new Int32Rect(id%7*204,id/7*132,204,132)));
    public void Portrait(int id,double x,double y,double w,bool dressed,bool hidden=false) {
        if(!dressed||hidden) Fish(id,x,y,w,false,hidden);
        else D.DrawImage(Outfit(id),new Rect(x-w/2,y-w*11/34,w,w*22/34));
    }
    public void SurfaceRipple(double t) {
        int i=(int)(Max(0,t)*72/6.6)%72;
        var img=Sheets.Ripples[i]??(Sheets.Ripples[i]=new CroppedBitmap(Sheets.Ripple,new Int32Rect(i%8*288,i/8*144,288,144)));
        D.DrawImage(img,new Rect(2,1,144,72));
    }
    public void GearIcon(int id,double t,Rect box) {
        int frame=(int)(Max(0,t)*2)%3,k=frame*11+id;
        var img=Sheets.Tools[k]??(Sheets.Tools[k]=new CroppedBitmap(Sheets.Gear,new Int32Rect(id*96,frame*96,96,96)));
        D.DrawImage(img,box);
    }
    public static BitmapSource FloatSprite(int id) => Sheets.Floats[id-3]??(Sheets.Floats[id-3]=new CroppedBitmap(Sheets.FloatSheet,new Int32Rect((id-3)*11,0,11,11)));
    public void LineFloat(Rect box,int frame,int id) {
        var points=PierArt.Floats;
        double sx=box.Width/208,sy=box.Height/88;
        D.DrawImage(FloatSprite(id),new Rect(box.X+(points[frame,0]-5)*sx,box.Y+(points[frame,1]-10)*sy,11*sx,11*sy));
    }
    internal static string LookFile(int look)=>look==0?"DockCat.png":"Angler"+look+".png";
    static BitmapSource DeckFrame(int pool,int beat,int pier) {
        int deck=(pier*3+pool)*12+beat%12;
        return Sheets.Decks[deck]??(Sheets.Decks[deck]=new CroppedBitmap(Sheets.Docks,new Int32Rect(deck%12*88,deck/12*88,88,88)));
    }
    static BitmapSource CatFrame(int look,int pose) {
        int key=look*143+pose;
        var sheet=Sheets.Looks[look]??(Sheets.Looks[look]=Load(LookFile(look)));
        return Sheets.Poses[key]??(Sheets.Poses[key]=new CroppedBitmap(sheet,new Int32Rect(pose%10*80,pose/10*56,80,56)));
    }
    internal void LakeLayers(Rect box,int pool,int beat,int pose,int look,int pier,int hop=0) {
        double x=box.Width/208,y=box.Height/88;
        D.DrawImage(DeckFrame(pool,beat,pier),new Rect(box.X,box.Y,88*x,88*y));
        D.DrawImage(CatFrame(look,pose),new Rect(box.X+22*x,box.Y+(12-hop)*y,80*x,56*y));
    }
    internal void MiniCat(int look,int x,int y) {
        D.DrawImage(CatFrame(look,0),new Rect(x-17,y-17,80,56));
    }
    internal void MiniPier(int pier,int x,int y,int w,int h) {
        D.PushClip(new RectangleGeometry(new Rect(x,y,w,h),3,3));
        Box(x,y,w,h,0x36476b,0);
        Box(x,y+h-16,w,16,0x285577,0);
        D.DrawImage(DeckFrame(Encounter.Pool(DateTime.Now.Hour),0,pier),new Rect(x,y+h-88,88,88));
        D.Pop();
    }
    static class Places {
        internal static readonly BitmapSource[] Back={Load("Coves0.png"),Load("Coves1.png"),Load("Coves2.png")};
        internal static readonly BitmapSource Pier=Load("Furnished.png"),Decor=Load("Furniture.png"),Boat=Load("Boats.png"),Weather=Load("Air.png");
        internal static readonly Dictionary<(BitmapSource,int),BitmapSource> Crops=new Dictionary<(BitmapSource,int),BitmapSource>();
    }
    internal void Frame(BitmapSource sheet,int k,int w,int h,Rect destination) {
        if(!Places.Crops.TryGetValue((sheet,k),out var frame)) {
            int cols=sheet.PixelWidth/w;
            frame=new CroppedBitmap(sheet,new Int32Rect(k%cols*w,k/cols*h,w,h));
            Places.Crops[(sheet,k)]=frame;
        }
        D.DrawImage(frame,destination);
    }
    public void Lake(double t,Rect box,int pool,int id,int look,int pier,int pose=-1,Save style=null) {
        int beat=(int)(Max(0,t)*5),i=beat%20;
        int cove=Max(0,Min(3,style?.Cove??0)),f=Max(0,Min(3,style?.Furniture??0)),boat=Max(0,Min(2,style?.Boat??0));
        int weather=style?.Weather??0;
        if(weather==0) {
            long block=DateTimeOffset.Now.ToUnixTimeSeconds()/1200;
            long n=(block*48271+block/7*251)%101;
            weather=n<7?3:n<23?2:n<36?4:n<58&&DateTime.Now.Month%12<3?5:n>=58&&n<84&&pool==2?6:1;
        }
        Frame(Places.Back[pool],cove*20+i,208,88,box);
        D.PushTransform(new MatrixTransform(box.Width/208,0,0,box.Height/88,box.X,box.Y));
        if(boat>0) Frame(Places.Boat,((boat-1)*3+pool)*12+beat%12,44,36,new Rect(126+Round(12*Cos(t*.11)),40+Round(Sin(t*1.6)),44,36));
        if(weather==3) Box(0,0,208,88,0x101535,0,t%13>1.35&&t%13<1.6?.12:.48);
        if(weather==4) Box(0,20,208,58,0xd6efff,0,.16);
        if(f==0) D.DrawImage(DeckFrame(pool,beat,pier),new Rect(0,0,88,88));
        else {
            Frame(Places.Pier,(pier*3+pool)*12+beat%12,88,88,new Rect(0,0,88,88));
            Frame(Places.Decor,((f-1)*3+pool)*12+beat%12,48,40,new Rect(8,30,48,40));
        }
        D.DrawImage(CatFrame(look,pose>=0?pose:beat%23==22?1:50+beat%10),new Rect(22,12,80,56));
        if(style?.Inkbrush==true&&style.HasLake(3)) {
            for(int j=0;j<4;j++) {
                int x=93+j*3,y=34+j*6;
                Box(x,y,1,1,0xea8cff,0);
                if(beat%4==j) {Box(x-1,y,3,1,0xb765ff,0);Box(x,y-1,1,3,0xffddff,0);}
            }
            for(int j=0;j<=17;j++) Box(70+Round(15*j/17.0),57-j,1,1,0xea8cff,0);
            for(int j=1;j<=6;j++) Box(85+j,40-Round(5*j/6.0),1,1,0xea8cff,0);
        }
        D.Pop();
        if(style?.SharkTooth==true&&style.HasLake(4)) {
            var rows=new[]{".......##..",".....##w#..","....#ws#...","...#wss#...","..#wssw#...",".#wwwssw#..","#rrrrrrrr#.",".#wwwwww#..","..######..."};
            int n=pool*20+i;
            D.PushTransform(new MatrixTransform(box.Width/208,0,0,box.Height/88,box.X,box.Y));
            for(int y=0;y<rows.Length;y++) for(int x=0;x<11;x++) {
                char c=rows[y][x];
                if(c!='.') Box(PierArt.Floats[n,0]-5+x,PierArt.Floats[n,1]-8+y,1,1,c=='#'?Ink:c=='s'?0x5e91ba:c=='r'?0xff6544:White,0);
            }
            D.Pop();
        } else LineFloat(box,pool*20+i,id);
        if(weather>=2&&weather<=6&&(pool==2||weather!=6)) Frame(Places.Weather,(weather-2)*24+(int)(Max(0,t)*8)%24,208,88,box);
    }
    static Point Pose(double t,out double face) {
        double a=t*.176-.59,dx=Cos(a);
        face=dx<0?-1:1;
        return new Point(280+224*Sin(a),20+1.25*Sin(t*1.45)+.45*Sin(t*5));
    }
    static class Pets {
        internal static readonly BitmapSource Atlas=Load("BossSwim.png");
    }
    static double Ease(double f) {f=Min(1,Max(0,f));return f*f*(3-2*f);}
    public void Resident(int boss,double t,int outfit,bool cat,Placement wreck=null) {
        double lap=t%10,beat=t/4.8,x,y,w,dir=1,angle=0,bank=0,opacity=.95;
        int first=boss*48;
        if(boss==0) {
            var rock=wreck??new Placement{X=104,Y=252,W=98};
            double loop=t%24,reach=Ease((loop-.4)/3.5)-Ease((loop-16)/4);
            double hide=wreck==null?0:(1-reach)*Min(1,rock.W/105);
            double kick=Ease((loop-12)/.32)-Ease((loop-12.32)/1.05);
            double sway=rock.X<280?1:-1;
            w=(110-52*hide)*1.30;
            x=Min(560-w/2,Max(w/2,rock.X+sway*(56+4*Sin(t*.39)-3*kick)*(1-hide)));
            y=Min(215,Max(54,rock.Y-rock.W*.34-59*(1-hide)-6*Cos(t*1.7)-8*kick));
            bank=.048*Sin(t*1.2);opacity-=.38*hide;
            double dt=loop-12;
            if(dt>0&&dt<2.4) for(int i=0;i<9;i++) {
                double spread=Ease(dt/.9),k=i*2.4;
                D.PushOpacity(.27*(1-Ease((dt-.4)/2)));
                Dot(x+(25*sway+20*Sin(k))*spread,y+10-11*dt+12*Cos(k)*spread,(8+i%4*4)*spread,0x31164e);
                D.Pop();
            }
        } else {
            bool shark=boss==1;
            angle=shark?t*PI/10+.62*(Ease((lap-2.2)/1.55)-lap/10)+.39:t*PI/15+.23;
            x=shark?((wreck?.X??100)<280?374:186)+107*Cos(angle):280+167*Cos(angle);
            y=shark?178+13*Sin(2*angle+.4)+4*Sin(t*1.8):80+6*Sin(t*.54)+3*Cos(t*1.22);
            w=shark?147:157;
            dir=(Sin(angle)>0?1:-1)*(.71+.29*Ease(Abs(Sin(angle))/(.35*(shark?PI/10-.062:PI/15))));
            bank=shark?-.17*Cos(2*angle+.4)*Sin(angle):-(.085*Cos(t*.54)-.07*Sin(t*1.22))*Sin(angle);
            beat=shark?.42*lap+(lap>=4?.8:0):t/3.25;
            if(shark&&lap>=2&&lap<4) {first=144;beat=(lap-2)/2;}
            if(shark) for(int i=0;i<16;i++) {
                double age=lap-2.22-i*.075;
                if(age<0||age>.78) continue;
                D.PushOpacity(1-age/.78);
                Dot(x+(53+age*71)*dir,y+8*Sin(i*3.6)-age*12,1.8+i%3*.46,0xc4ffff,.8);
                D.Pop();
            }
        }
        D.PushTransform(new TranslateTransform(x,y));
        D.PushTransform(new RotateTransform(bank*180/PI));
        D.PushOpacity(opacity);
        D.PushTransform(new ScaleTransform(dir,1-.44*(1-Abs(dir))));
        Frame(Pets.Atlas,first+(int)((beat-Floor(beat))*48),256,160,new Rect(-w/2,-w*.3125,w,w*.625));
        D.Pop();D.Pop();D.Pop();D.Pop();
        if(boss!=2) return;
        double cycle=t%30,spark=Ease((cycle-6)/.6)-Ease((cycle-7.25)/1.2);
        if(spark>0) {
            double sx=x-dir*34,sy=y-31;
            Box(sx-4*spark,sy,1+8*spark,1,White,0);Box(sx,sy-4*spark,1,1+8*spark,Mint,0);
        }
        if(cycle>=15&&cycle<19) {
            D.PushOpacity(Min(1,Min((cycle-15)*2,(19-cycle)*2)));
            for(int j=-2;j<=2;j++) Box(x+12*j,21+Abs(j)*3,12,6,0x656999,0);
            for(int j=0;j<12;j++) Box(x-27+5*j,32+((int)(t*27)+j*13)%16,1,3,0x93dbfa,0);
            if(cycle*1.3%1<.23) {Line(x+6,24,x-2,38,Mint);Line(x-2,38,x+4,38,Mint);Line(x+4,38,x-4,50,White);}
            D.Pop();
        }
        if(!cat) return;
        double blend=Ease((cycle-1)/2.7)-Ease((cycle-10.8)/2.1);
        double seat=6+1.7*Sin(beat*2*PI);
        var back=new Point(x+20*dir*Cos(bank)-seat*Sin(bank),y+20*dir*Sin(bank)+seat*Cos(bank));
        if(cycle>=3.7&&cycle<10.8) {
            D.PushTransform(new TranslateTransform(back.X,back.Y));
            D.PushTransform(new ScaleTransform(-Sign(dir)*.64,.64));
            D.DrawImage(CatFrame(outfit,cycle>=4&&cycle<5.4?2+(int)((cycle-4)*10):0),new Rect(-40,-56,80,56));
            D.Pop();D.Pop();
        } else {
            double cx=280+184*Cos(angle+.07),cy=27+3*Sin(t*.54+1.8)+2*Sin(t*5);
            Paddle(t,new Point(cx+(back.X-cx)*blend,cy+(back.Y-15-cy)*blend-8*Sin(blend*PI)),Sin(angle+.07)>0?-1:1);
        }
    }
    public void AnglerCat(double t) {
        var p=Pose(t,out double dir);
        Paddle(t,p,dir);
    }
    void Paddle(double t,Point p,double dir) {
        int i=(int)(Max(0,t)*80/PI)%64;
        var frame=Sheets.Paddles[i]??(Sheets.Paddles[i]=new CroppedBitmap(Sheets.Cat,new Int32Rect(i%8*64,i/8*48,64,48)));
        D.PushTransform(new TranslateTransform(p.X,p.Y));
        D.PushTransform(new ScaleTransform(dir*.74,.74));
        D.DrawImage(frame,new Rect(-32,-22,64,48));D.Pop();D.Pop();
        void Foam(int x,int y,int w,int color) => Box(Round(p.X)+(dir>0?x:-x-w),Round(p.Y)+3+y,w,1,color,0);
        int wave=(int)Round(Sin(5*t));
        Foam(6,0,14,0x80e5ec);
        Foam(12,-1,7,0xdefffd);
        Foam(18,-2,3,0x9cf6fa);
        Foam(2,1,9,0x62c2db);
        Foam(-12,wave,10,0x7ee2f3);
        Foam(-6,wave,5,0xc9ffff);
        for(int j=0;j<8;j++) {
            double u=(t*.84+j/8.0)%1;
            Foam((int)(-16-29*u),(j%2==0?1:-1)*(int)(1+5*u),(int)(10*(1-u))+1,j%2==0?0xb4f6ff:0x68cfd9);
        }
        foreach(double delay in new[]{0,.24,.57}) {
            double age=(t+3-delay)%3;
            if(age>=1.8) continue;
            var origin=Pose(t-age,out double f);
            double drift=224*.176*Cos((t-age)*.176-.59);
            double x=origin.X+18.7*f+13*f*(1-Exp(-5*age))+drift*(1-Exp(-1.25*age))/1.25+2*Sin(age*6);
            double y=origin.Y+1-14*age-17*age*age;
            D.PushOpacity(Min(1,(1.8-age)*2));Dot(x,y,1.45+1.4*age+(delay==0?.65:0),0xc4ffff,.85);
            Dot(x-1,y-1,.7,White);D.Pop();
        }
    }
}

using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Xml.Serialization;
using System.Windows;
using static System.Math;

class Fish {
    public string Name, Fact;
    public int MinMM, MaxMM, Pool, Tier;
    public static int[] InPool(int pool)=>Enumerable.Range(0,Catalog.Fish.Length)
        .Where(i=>Catalog.Fish[i].Pool==pool).OrderBy(i=>Catalog.Fish[i].Tier).ToArray();
    public Fish(string name,int low,int high,string fact,int pool,int tier) {
        Pool=pool; Tier=tier;
        Name=name; MinMM=low*10; MaxMM=high*10; Fact=fact;
    }
}
class Item {
    public string Name, Detail;
    public int Price;
    public Item(string name,int price,string detail) { Name=name; Price=price; Detail=detail; }
}
public class Catch {
    public long WeightMG;
    public int? Cove;
    public bool Costume;
    public int Id, MM;
    public DateTime Date;
}
public class Placement {
    public double X,Y,W;
}
public partial class Save {
    public List<string> Rewards=new List<string>();
    public int Coins, Rod, Float=3, Scene=19, Pace=1, Rank=1, Progress, Modes;
    public bool Quiet, Paused, NoGlass, NoMusic, NoSound, AquariumMusic;
    public bool FirstRippleShown;
    public bool NeedsFirstRipple=>!FirstRippleShown&&Book.Count==0;
    public int FirstRippleDelay(DateTime time)=>NeedsFirstRipple&&Allowed(time)?8:0;
    public int MusicVolume=60, EffectsVolume=60;
    public int Level(bool music)=>Max(0,Min(100,music?MusicVolume:EffectsVolume));
    public bool Silent(bool music)=>Level(music)==0||(music?NoMusic:NoSound);
    public double Gain(bool music)=>Silent(music)?0:Level(music)/60.0;
    public void SetVolume(bool music,int value) {
        value=Max(0,Min(100,value));
        if(music) {MusicVolume=value;NoMusic=false;}
        else {EffectsVolume=value;NoSound=false;}
    }
    public void ToggleMute(bool music) {
        if(Level(music)==0) SetVolume(music,60);
        else if(music) NoMusic=!NoMusic;
        else NoSound=!NoSound;
    }
    public int[] Best=new int[40];
    public List<Catch> Book=new List<Catch>();
    public List<int> Owned=new List<int>(), Lineup=new List<int>(), Decor=new List<int>();
    public Placement[] Layout=new Placement[32];
    public double Left, Top, Width=440;
    public bool Placed;
    public static string FileName=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Deskpond","save.xml");
    static XmlSerializer codec=new XmlSerializer(typeof(Save));
    public static string Version=>typeof(Save).Assembly.GetName().Version.ToString(3);
    public string SavedWith;
    public static Save Load() {
        if(!File.Exists(FileName)) {
            if(File.Exists(FileName+".bak") || File.Exists(FileName+".new") || File.Exists(FileName+".upgrade"))
                throw new InvalidDataException("The main save is missing. Your backup files are untouched. See deskpond.app/support#updates.");
            return new Save();
        }
        Save value;
        try {
            using(var stream=File.OpenRead(FileName)) value=(Save)codec.Deserialize(stream);
        } catch(InvalidOperationException e) {
            throw new InvalidDataException("Couldn’t read your save. Your files are untouched. See deskpond.app/support#updates.", e);
        }
        if(value==null || value.Best?.Length!=40 || value.Layout?.Length!=32 ||
            value.Book==null || value.Owned==null || value.Lineup==null || value.Decor==null)
            throw new InvalidDataException("Unsupported save. No data changed. See deskpond.app/support#updates.");
        value.RestoreOutfits();
        if(value.LakePurchases==null) value.LakePurchases=new List<int>();
        if(value.BossTimes?.Length!=15) value.BossTimes=new long[15];
        if(value.BossWins?.Length!=3) value.BossWins=new int[3];
        if(value.BossBadges?.Length!=3) value.BossBadges=new string[3];
        if(value.AnglerLook<0||value.AnglerLook>6||!value.HasLake(value.AnglerLook)) value.AnglerLook=0;
        if(value.PierLook<0||value.PierLook>3||!value.HasLake(7+value.PierLook)) value.PierLook=0;
        if(value.Pace<0||value.Pace>=Rates.Length) value.Pace=1;
        if(value.SavedWith!=Version) File.Copy(FileName,FileName+".upgrade",true);
        return value;
    }
    public void Write() {
        SavedWith=Version;
        Directory.CreateDirectory(Path.GetDirectoryName(FileName));
        using(var stream=File.Create(FileName+".new")) codec.Serialize(stream,this);
        if(File.Exists(FileName)) File.Replace(FileName+".new",FileName,FileName+".bak");
        else File.Move(FileName+".new",FileName);
    }
    public bool Has(int i)=>Catalog.Items[i].Price==0||Owned.Contains(i);
    public bool Equipped(int i)=>i==Rod||i==Float||i==Scene||Decor.Contains(i);
    public bool Equip(int i) {
        if(!Has(i)) {
            int cost=Catalog.Items[i].Price;
            if(Coins<cost) return false;
            Coins-=cost; Owned.Add(i);
        }
        if(i>=19) Scene=i;
        else if(i>=11) { if(!Decor.Remove(i)) Decor.Add(i); }
        else if(i>=3 && i<=5) Float=i;
        else Rod=i;
        return true;
    }
    public Placement Place(int i,int scene=-1) {
        int key=((scene<0?Scene:scene)-19)*8+i-11;
        if(Layout[key]==null) {
            int n=i-11;
            Layout[key]=new Placement{X=new[]{53,442,141,88,508,208,320,381}[n],Y=new[]{217,246,251,243,206,256,252,247}[n],W=new[]{96,68,54,57,88,94,65,92}[n]};
        }
        return Layout[key];
    }
    int Cycle=>Min(4,(Rank-1)/5);
    public int Goal=>new[]{4,2+Cycle,2+Cycle,1+Cycle,3+Cycle}[(Rank-1)%5];
    public string Mission=>((Rank-1)%5==0&&Progress>=2?"Win "+string.Join(" + ",Encounter.Games.Where((name,i)=>(Modes&(1<<i))==0)):new[]{"Win all four games","Land uncommon or better","Win without a miss","Score "+(350+20*Cycle)+"+","Catch upper-half sizes"}[(Rank-1)%5])+"   "+Progress+"/"+Goal;
    internal int Finish(Encounter r) {
        int slot=r.Mode*5+r.Tier+(r.Practice?20:0);
        r.NewBest=r.Score>Best[slot];r.Best=Max(Best[slot],r.Score);
        Best[slot]=Max(Best[slot],r.Score);
        if(r.Practice||r.Score<r.Goal) return 0;
        Land(r);
        if(Daily!=null&&!Daily.Leaving) Daily.Waiting.Add(new DailyCatch{
            id=Guid.NewGuid().ToString(),day=Book.Last().Date.ToUniversalTime().ToString("yyyy-MM-dd",System.Globalization.CultureInfo.InvariantCulture),
            sprite=r.Id,mm=r.MM,mg=Daily.Weights?(long?)r.WeightMG:null
        });
        int pay=(int)Floor(new[]{12,25,55,130,320}[r.Tier]*(.7+.95*r.Size)+.5);
        if(Rod==9) pay+=(pay*15+50)/100;
        r.BaseCoins=pay;
        pay+=(pay*(r.Score==500?100:r.Score/10)+50)/100;
        r.Bonus=pay-r.BaseCoins;
        int Stage=(Rank-1)%5;
        if(Stage==0) {
            int flag=1<<r.Mode;
            if((Modes&flag)==0) Progress++;
            Modes|=flag;
        } else if(new[]{false,r.Tier>=1,r.Mode==1?r.Score>=465:r.Misses==0,r.Score>=350+20*Cycle,r.Size>=.5}[Stage]) Progress++;
        if(Progress>=Goal) {r.RankPay=35+5*Min(Rank,25);pay+=r.RankPay; Rank++; Progress=Modes=0;}
        Coins+=pay;
        return pay;
    }
    public bool Allowed(DateTime t)=>!Paused&&!(Quiet&&t.DayOfWeek!=DayOfWeek.Saturday&&t.DayOfWeek!=DayOfWeek.Sunday&&t.Hour>=9&&t.Hour<16);
    public static readonly (string Label,int MinSeconds,int MaxSeconds)[] Rates={
        ("5 to 15 minutes",300,900),
        ("15 to 30 minutes",900,1800),
        ("30 to 60 minutes",1800,3600),
    };
    public double Delay(double u) {
        var rate=Rates[Pace];
        return rate.MinSeconds+(rate.MaxSeconds-rate.MinSeconds)*u;
    }
}
class Encounter {
    public static readonly Random Rng=new Random();
    public static readonly string[] Games={"Ring Timing","Fish Chase","Bubble Pop","Gold Dial"};
    public static readonly string[] Tiers={"Common","Uncommon","Rare","Epic","Legendary"};
    public static int Pool(int h)=>h>=5&&h<12?0:h>=12&&h<18?1:2;
    public static int Rarity(int n)=>n<520?0:n<800?1:n<940?2:n<990?3:4;
    public int Id, MM, Tier, Mode, Rod, Score, Attempt, Misses;
    public bool Practice, Started, Held;
    public double Age, Size, Pause, Phase=Rng.NextDouble()*2*PI, Tracked;
    public string Message;
    double bubbleX=204;
    public Point Lure=new Point(92,106);
    public int Current,BaseCoins,Bonus,RankPay,Best;
    public bool NewBest;
    public bool NewOutfit,NewCat;
    public long WeightMG;
    double Speed=>1+.05*Current;
    public int Goal {
        get {
            if(Mode==2&&Tier==4) return 400+15*Current;
            return new[]{250,325,365,395,425}[Tier]+15*Current;
        }
    }
    public Encounter(Save s,int mode,int tier=-1) {
        Practice=tier>=0; Mode=mode; Rod=s.Rod;
        Current=s.ActiveCurrent;
        Tier=Practice?tier:Save.RollTier(Current,Rng.Next(1000),s.ActiveBait(DateTime.UtcNow));
        var group=Fish.InPool(Pool(DateTime.Now.Hour)).Where(id=>Catalog.Fish[id].Tier==Tier).ToArray();
        var fresh=Rod==10?group.Where(id=>!s.Book.Any(c=>c.Id==id)).ToArray():group;
        var candidates=fresh.Length==0?group:fresh;
        Id=candidates[Rng.Next(candidates.Length)];
        var f=Catalog.Fish[Id];
        MM=Rng.Next(f.MinMM,f.MaxMM+1);
        Size=(MM-f.MinMM)/(double)(f.MaxMM-f.MinMM);
        Started=mode==0||mode==3;
    }
    int Assist=>Rod==1?1:Rod==2?2:0;
    int Foam=>Rod==8?4:Assist;
    int timingHits;
    public double TimingWindow=>(4.9+.6*Assist)*(1-.10*timingHits);
    public double TimingGreat=>TimingWindow*.52;
    public double TimingPerfect=>.70+.06*Assist-.025*timingHits;
    public const double RadiansPerOffset=PI/34;
    public double Beat {
        get {
            double duration=new[]{1.35,1.04,.94,.85,.78}[Tier]-Size*.055;
            duration/=1+.08*timingHits;
            return duration*(Rod==6?1.25:1)/Speed;
        }
    }
    public double RingRadius=>32-2.5*timingHits;
    public double Offset=>(1-Age/Beat)*34;
    public double Zone=>Phase+Attempt*2.4;
    public double Angle=>Zone-(Tier>=2&&Attempt%2==1?-1:1)*Offset*RadiansPerOffset;
    public double Radius=>Mode==1?new[]{44,35,32,30,28}[Tier]-1.5*Size+(Rod==7?14:4*Assist):new[]{31,25,22.5,20,18}[Tier]-Size+2*Assist;
    public double Life=>(new[]{1.40,1.15,1.02,.94,.86}[Tier]-.05*Size+.085*Foam)/Speed;
    public Point Target {
        get {
            if(Mode==0) return new Point(204+new[]{0,-1,.75,-.45,1}[Attempt%5]*(Tier==0?0:52+15*Tier)*(Phase<PI?1:-1),104);
            if(Mode==2) {
                double level=Tier+Size*.4, t=Age/Life;
                return new Point(bubbleX+(7+3*level)*Sin((4+.95*level)*t),130-51*t);
            }
            double a=Age*Speed*(new[]{1.12,1.46,1.56,1.63,1.70}[Tier]+.075*Size);
            double sweep=a+Phase+.16*Sin(a*2.3+Phase)+(Tier==0?0:(.09+.012*Tier)*Sin(3.2*a+Phase));
            return new Point(204+106*Sin(sweep)+24*Sin(a*1.75),106+29*Cos(a*1.55+Phase)+8*Sin(a*3.1));
        }
    }
    public Encounter Snapshot()=>(Encounter)MemberwiseClone();
    public bool OnFish=>Held&&(Target-Lure).Length<=Radius;
    double PerfectPop=>.38+.025*Foam;
    public int PopValue=>(int)RoundAway(100-70*Max(0,Min(1,(Age-PerfectPop)/(Life-PerfectPop))));
    static double RoundAway(double n)=>Floor(n+.5);
    void Award(int n,string label) {
        Message=(n==100?"Perfect":n==0?"Miss":label)+"   +"+n;
        Score+=n; if(n==0) Misses++;
        Pause=Mode==2?.34:.55;
    }
    public void Tap(Point p) {
        if(Pause>0) return;
        if(Mode==1) { Held=true; Lure=p; return; }
        if(Mode==2) {
            if(!Started) { Started=true; return; }
            Award((Target-p).Length<=Radius+5.5?PopValue:0,"Pop");
        } else {
            double distance=Abs(Offset);
            if(distance<=TimingPerfect) Award(100,"Perfect");
            else if(distance<=TimingGreat) Award(85,"Great");
            else if(distance<=TimingWindow) Award(55,"Okay");
            else Award(0,"Miss");
        }
    }
    public bool Tick(double dt) {
        if(Mode==1) {
            if(OnFish) { Started=true; Tracked+=Min(5-Age,dt); }
            if(Started) Age=Min(5,Age+dt);
            Score=(int)RoundAway(100*Tracked);
            return Age>=5;
        }
        if(Pause>0) {
            Pause=Max(0,Pause-dt);
            if(Pause==0) {
                Attempt++; Age=0;
                if(Mode==0||Mode==3) timingHits=Attempt-Misses;
                if(Mode==2) {
                    double prev=bubbleX;
                    do { bubbleX=Rng.Next(54,355); } while(Abs(prev-bubbleX)<94);
                }
            }
            return Attempt==5;
        }
        if(Started) Age+=dt;
        if(Mode==2&&Age>Life) Award(0,"Burst");
        if(Mode==0&&RingRadius+Offset<9) Age=0;
        if(Mode==3) Age%=2*Beat;
        return false;
    }
}

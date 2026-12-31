using System;
using System.Linq;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;
using Forms=System.Windows.Forms;
using static View;

partial class Deskpond {
    static readonly string[] LakeSpots={"Pine lake","Beacon bay","Blossom inlet","Midnight trench"};
    static int Week(DateTime date)=>(int)Math.Floor((new DateTimeOffset(date).ToUnixTimeSeconds()-345600)/604800d);
    int[] Expedition(int week)=>s.Book.Where(c=>Week(c.Date)==week).Select(c=>c.Id).Distinct().ToArray();
    static string ExpeditionTitle(int count)=>count>=10?"Expedition complete · "+count+" species":"Weekly expedition · "+count+"/10 species";
    byte[] Invite(bool displayOnly=false) {
        int week=Week(DateTime.Now);
        var fish=(s.Automatic?s.Collected().Skip(tankPage*6):s.Lineup.AsEnumerable()).Take(6).ToArray();
        var card=new {version=1,scene=s.Scene+21,fish,dressed=s.Dressed.Intersect(fish).ToArray(),
            residents=Enumerable.Range(0,3).Where(s.Resident).ToArray(),cat=s.ShowCat,
            decor=s.Decor.ToDictionary(i=>(i+9).ToString(),i=>{
                var original=s.Place(i);
                var p=new Placement{X=original.X,Y=original.Y,W=original.W};
                FitItem(p);
                return new {x=p.X,bottom=p.Y,size=p.W};
            }),exhibit=s.Exhibit,stormLight=s.StormLight,week=displayOnly?0:week,expedition=displayOnly?Array.Empty<int>():Expedition(week)};
        return Encoding.UTF8.GetBytes(new JavaScriptSerializer().Serialize(card));
    }

    Save ReadTank(byte[] data,out string title) {
        if(data.Length>32768) throw new InvalidDataException();
        var json=new JavaScriptSerializer{RecursionLimit=8,MaxJsonLength=32768};
        var map=(Dictionary<string,object>)json.DeserializeObject(new UTF8Encoding(false,true).GetString(data));
        if(map==null||(int)map["version"]!=1) throw new InvalidDataException();
        int[] Ids(string key,int limit) {
            var ids=((object[])map[key]).Cast<int>().ToArray();
            if(ids.Any(i=>i<0||i>=limit)||ids.Distinct().Count()!=ids.Length) throw new InvalidDataException();
            return ids;
        }
        var fish=Ids("fish",Catalog.Fish.Length);
        var dressed=Ids("dressed",Catalog.Fish.Length);
        var residents=Ids("residents",3);
        int scene=(int)map["scene"]-21,exhibit=(int)map["exhibit"];
        if(scene<19||scene>22||exhibit<0||exhibit>3||fish.Length>6||dressed.Except(fish).Any()) throw new InvalidDataException();
        var guest=new Save{Scene=scene,Lineup=fish.ToList(),Dressed=dressed.ToList(),Exhibit=exhibit,
            ShowCat=(bool)map["cat"],StormLight=(bool)map["stormLight"],HiddenBosses=7};
        foreach(int i in residents) {guest.LakePurchases.Add(i+3);guest.HiddenBosses^=1<<i;}
        if(guest.StormLight&&!guest.HasLake(5)) guest.LakePurchases.Add(5);
        foreach(var entry in (Dictionary<string,object>)map["decor"]) {
            if(!int.TryParse(entry.Key,out int key)||key<20||key>27||guest.Decor.Contains(key-9)) throw new InvalidDataException();
            int id=key-9;
            var item=(Dictionary<string,object>)entry.Value;
            double Number(object n) {
                if(!(n is int||n is decimal||n is double)) throw new InvalidDataException();
                return Convert.ToDouble(n);
            }
            var p=guest.Place(id);
            p.X=Number(item["x"]);p.Y=Number(item["bottom"]);p.W=Number(item["size"]);
            if(!(p.W>=32&&p.W<=152&&p.X>=4+p.W/2&&p.X<=556-p.W/2&&p.Y>=54+p.W&&p.Y<=256)) throw new InvalidDataException();
            guest.Decor.Add(id);
        }
        int week=Week(DateTime.Now);
        var other=Ids("expedition",Catalog.Fish.Length);
        title=ExpeditionTitle(Expedition(week).Union((int)map["week"]==week?other:Array.Empty<int>()).Count());
        return guest;
    }

    BitmapSource PhotoFrame(int width,int height,int scale,Action<View> paint) {
        var visual=new DrawingVisual();
        RenderOptions.SetBitmapScalingMode(visual,BitmapScalingMode.NearestNeighbor);
        using(var d=visual.RenderOpen()) {
            d.PushTransform(new ScaleTransform(scale,scale));
            var previous=tank.D;
            tank.D=d;
            try {paint(tank);} finally {tank.D=previous;d.Pop();}
        }
        var image=new RenderTargetBitmap(width*scale,height*scale,96,96,PixelFormats.Pbgra32);
        image.Render(visual);image.Freeze();
        return image;
    }

    BitmapSource LakeCard(bool year) {
        var date=DateTime.Now;
        int pool=Encounter.Pool(date.Hour);
        var lines=new List<string>();
        if(year) {
            var catches=s.Book.Where(c=>c.Date.Year==date.Year).ToArray();
            lines.Add("Deskpond  /  "+date.Year);
            lines.Add(catches.Select(c=>c.Date.Date).Distinct().Count()+" days fishing");
            lines.Add(catches.Length+" catches · "+catches.Select(c=>c.Id).Distinct().Count()+" species");
            var fav=catches.Where(c=>c.Cove>=0&&c.Cove<4).GroupBy(c=>c.Cove.Value).OrderByDescending(g=>g.Count()).FirstOrDefault();
            if(fav!=null) lines.Add("Favorite spot · "+LakeSpots[fav.Key]);
            if(catches.Length!=0) {
                var best=catches.OrderByDescending(c=>c.MM).First();
                var rare=Catalog.Fish[catches.OrderByDescending(c=>Catalog.Fish[c.Id].Tier).First().Id];
                lines.Add("Longest · "+Catalog.Fish[best.Id].Name+" · "+Length(best.MM));
                lines.Add("Rarest · "+rare.Name+" · "+new[]{"Common","Uncommon","Rare","Epic","Legendary"}[rare.Tier]);
            }
        } else {
            lines.Add("Greetings from "+LakeSpots[s.Cove]);
            lines.Add("A quiet "+pools[pool].ToLowerInvariant()+" on the pier");
        }
        int h=244+24*lines.Count;
        return PhotoFrame(448,h,3,v=>{
            v.Box(0,0,448,h,Ink,0);v.Box(3,3,442,h-6,Gold,3);v.Box(5,5,438,h-10,View.Panel,3);
            v.Lake(2.5,new Rect(16,16,416,176),pool,s.Float,s.AnglerLook,s.PierLook,0,s);
            for(int i=0;i<lines.Count;i++) v.Text(lines[i],224,202+24*i,i==0?18:14,i==0?Gold:White,1);
            v.Text("DESKPOND.APP",224,h-28,12,Mint,1);
        });
    }
    Func<double,BitmapSource> TankFrame(Save guest,int scale) {
        var fish=guest.Lineup.Select((id,i)=>new Swimmer(id,i,guest.Dressed.Contains(id))).ToList();
        var origins=fish.Select(f=>(f.X,f.Y,f.Beat)).ToArray();
        return t=>PhotoFrame(560,258,scale,v=>{
            v.Box(0,0,560,258,Ink,0);v.Background(guest.Scene,.12);
            for(int i=0;i<fish.Count;i++) {
                var f=fish[i];var o=origins[i];
                f.Beat=o.Beat+t*2;
                f.X=o.X+(f.Fixed?0:30*Math.Sin(t*1.227+i));
                f.Y=o.Y+(f.Bed?0:8*Math.Cos(t*1.227+i));
                if(!f.Fixed&&!f.Hover&&!f.Jelly) f.Face=Math.Sign(Math.Cos(t*1.227+i));
            }
            DrawTank(guest,fish,t,false,false,null);
        });
    }
    void VisitTank() {
        var dialog=new OpenFileDialog{Filter="Deskpond aquarium|*.json"};
        if(dialog.ShowDialog()!=true) return;
        Save guest;string title;
        try {
            using(var input=new BinaryReader(dialog.OpenFile())) guest=ReadTank(input.ReadBytes(32769),out title);
        } catch(Exception ex) when(ex is IOException||ex is InvalidDataException||ex is ArgumentException||
            ex is InvalidOperationException||ex is InvalidCastException||ex is KeyNotFoundException||ex is NullReferenceException||
            ex is UnauthorizedAccessException||ex is FormatException||ex is OverflowException) {
            MessageBox.Show("Choose a valid Deskpond aquarium invitation.","Deskpond");return;
        }
        PresentTank(guest,title);
    }

    void PresentTank(Save guest,string title) {
        var render=TankFrame(guest,1);
        var image=new System.Windows.Controls.Image{Source=render(0)};
        var window=new Window{Title="Visiting · "+title,Content=image,Width=576,Height=298,Topmost=true,
            WindowStartupLocation=WindowStartupLocation.CenterScreen,Background=B(Ink)};
        var timer=new System.Windows.Threading.DispatcherTimer{Interval=TimeSpan.FromMilliseconds(80)};
        var clock=System.Diagnostics.Stopwatch.StartNew();
        timer.Tick+=(sender,args)=>image.Source=render(clock.Elapsed.TotalSeconds);
        window.Closed+=(sender,args)=>timer.Stop();
        timer.Start();window.ShowDialog();
    }

    async void ExportPhoto(string name,string ext) {
        var dialog=new SaveFileDialog{FileName="Deskpond-"+name+"."+ext,DefaultExt="."+ext,Filter=ext.ToUpperInvariant()+"|*."+ext};
        if(dialog.ShowDialog()!=true) return;
        try {
            if(ext=="json") {File.WriteAllBytes(dialog.FileName,Invite());return;}
            bool gif=ext=="gif";
            BitmapEncoder encoder=gif?(BitmapEncoder)new GifBitmapEncoder():new PngBitmapEncoder();
            if(name=="aquarium") {
                var render=TankFrame(ReadTank(Invite(),out _),gif?1:4);
                for(int i=0;i<(gif?64:1);i++) {
                    var image=render(i*.08);
                    if(gif) {
                        var meta=new BitmapMetadata("gif");
                        meta.SetQuery("/grctlext/Delay",(ushort)8);
                        encoder.Frames.Add(BitmapFrame.Create(image,null,meta,null));
                        await System.Threading.Tasks.Task.Delay(1);
                    } else encoder.Frames.Add(BitmapFrame.Create(image));
                }
            } else encoder.Frames.Add(BitmapFrame.Create(LakeCard(name=="year")));
            using(var stream=dialog.OpenFile()) encoder.Save(stream);
        } catch(Exception ex) when(ex is IOException||ex is InvalidDataException||ex is UnauthorizedAccessException||ex is System.Runtime.InteropServices.COMException) {
            MessageBox.Show("Couldn’t save that file. Try a different folder.","Deskpond");
        }
    }
    void PhotoMenu(Forms.ToolStripItemCollection menu) {
        menu.Add(ExpeditionTitle(Expedition(Week(DateTime.Now)).Length)).Enabled=false;
        menu.Add("Save aquarium invitation…",null,(a,b)=>ExportPhoto("visit","json"));
        menu.Add("Visit a friend’s aquarium…",null,(a,b)=>VisitTank());
        var photos=new Forms.ToolStripMenuItem("Photo mode");
        photos.DropDownItems.Add("Fishing cat postcard…",null,(a,b)=>ExportPhoto("postcard","png"));
        photos.DropDownItems.Add("Year in review…",null,(a,b)=>ExportPhoto("year","png"));
        photos.DropDownItems.Add("Aquarium wallpaper…",null,(a,b)=>ExportPhoto("aquarium","png"));
        photos.DropDownItems.Add("Animated aquarium…",null,(a,b)=>ExportPhoto("aquarium","gif"));
        menu.Add(photos);
    }
}

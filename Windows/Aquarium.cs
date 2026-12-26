using System;
using System.Linq;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Media;
using static View;
using static System.Math;

partial class Deskpond {
    bool interactive,arrange,scaling;
    int inspecting=-1,decorId=-1;
    Point start;
    Point? food;
    double fed,dx,dy,original;
    class Swimmer {
        public double X,Y,V,Face=1,Target,Height,Until,Size,Beat;
        public bool Behind;
        public int Id;
        public bool Bed=>new[]{"Sea Urchin","Giant Clam","Pearl Oyster","Sea Star","Sea Cucumber","Sea Bunny","Blue Crab","Lobster","Hermit Crab","King Crab","Flounder"}.Contains(Catalog.Fish[Id].Name);
        public bool Fixed=>new[]{"Sea Urchin","Giant Clam","Pearl Oyster","Sea Star","Sea Cucumber"}.Contains(Catalog.Fish[Id].Name);
        public Rect Bounds=>new Rect(X-Size/2,Y-Size*.32,Size,Size*.64);
    }
    List<Swimmer> school=new List<Swimmer>();
    void ToggleTank() {
        if(tank.IsVisible) {Interact(false);tank.Shell.Hide();return;}
        var a=SystemParameters.WorkArea;
        tank.Shell.Width=Min(s.Width,a.Width);tank.Shell.Height=tank.Shell.Width*258/560;
        tank.Show(s.Placed?s.Left:a.Right-s.Width-18,s.Placed?s.Top:a.Bottom-tank.Shell.Height-18);
        Interact(false);
    }
    void ResizeTank(double width) {
        var a=SystemParameters.WorkArea;
        double w=Min(Min(a.Width,a.Height*560/258),Max(280,Min(width,1120)));
        tank.Shell.Width=w;tank.Shell.Height=w*258/560;
        tank.Show(tank.Shell.Left,tank.Shell.Top);Remember();
    }
    void Remember() {
        s.Width=tank.Shell.Width;s.Left=tank.Shell.Left;s.Top=tank.Shell.Top;s.Placed=true;s.Write();
    }
    void Interact(bool active) {
        interactive=active;arrange=false;decorId=inspecting=-1;
        tank.ClickThrough(!active);tank.InvalidateVisual();
    }
    Rect ObjectBox(int i) {
        var p=s.Place(i);
        return new Rect(p.X-p.W/2,p.Y-p.W,p.W,p.W);
    }
    void TankEvents() {
        tank.Down=p=>{
            start=p;decorId=-1;
            if(!arrange) return;
            foreach(int i in s.Decor.AsEnumerable().Reverse()) {
                var box=ObjectBox(i);
                if(!box.Contains(p)) continue;
                decorId=i;dx=p.X-s.Place(i).X;dy=p.Y-s.Place(i).Y;
                scaling=p.X>box.Right-16&&p.Y<box.Top+16;
                original=box.Width;break;
            }
        };
        tank.Move=p=>{
            if(arrange&&decorId>=0) {
                var item=s.Place(decorId);
                if(scaling) item.W=Max(35,Min(172,original+.5*(p.X-start.X)-(p.Y-start.Y)));
                else {item.X=p.X-dx;item.Y=p.Y-dy;}
                item.X=Max(item.W/2,Min(560-item.W/2,item.X));
                item.Y=Max(46+item.W,Min(258,item.Y));
            } else if(!arrange&&(p-start).Length>4) {
                tank.ReleaseMouseCapture();
                if(System.Windows.Input.Mouse.LeftButton==System.Windows.Input.MouseButtonState.Pressed) tank.Shell.DragMove();
                Remember();
            }
        };
        tank.Up=p=>{
            if(arrange){s.Write();return;}
            var hit=school.LastOrDefault(f=>f.Bounds.Contains(p));
            inspecting=hit==null?-1:hit.Id;
            if(hit==null) {food=p;fed=now;}
        };
    }
    void Swim(double dt) {
        school.RemoveAll(f=>!s.Lineup.Contains(f.Id));
        foreach(int id in s.Lineup) if(!school.Any(f=>f.Id==id)) {
            int i=school.Count;
            school.Add(new Swimmer{Id=id,X=66+i*84,Y=65+i%3*59,Size=Min(88,42+Log10(Catalog.Fish[id].MaxMM/10.0)*16)});
        }
        if(now-fed>5) food=null;
        foreach(var f in school) {
            if(f.Fixed) {f.Y=220;continue;}
            if(now>=f.Until||arrange) {
                f.Target=f.X>280?Encounter.Rng.Next(50,220):Encounter.Rng.Next(340,510);
                f.Height=Encounter.Rng.Next(49,203);f.Until=now+Encounter.Rng.Next(6,13);
                f.Behind=!arrange&&s.Decor.Count>0&&Encounter.Rng.Next(3)==0;
                if(f.Behind) {
                    var item=s.Place(s.Decor[Encounter.Rng.Next(s.Decor.Count)]);
                    f.Target=item.X; f.Height=item.Y-item.W*.28;
                    f.Until=now+Abs(f.Target-f.X)/34+3;
                }
            }
            if(food!=null) {f.Target=food.Value.X;f.Height=food.Value.Y;f.Until=now+.7;f.Behind=false;}
            double speed=food!=null?78:f.Bed?14:36+6*Sin(now+f.Id);
            f.V+=(Max(-speed,Min(speed,(f.Target-f.X)*1.6))-f.V)*(1-Exp(-dt*3));
            f.X=Max(44,Min(516,f.X+f.V*dt));
            f.Y+=Max(-18,Min(18,(f.Bed?218:Max(42,Min(223,f.Height)))-f.Y))*dt;
            if(Abs(f.V)>2) f.Face+=(Sign(f.V)-f.Face)*Min(1,dt*6);
            f.Beat+=dt*(2+Abs(f.V)*.066);
        }
    }
    void Aquarium() {
        var v=tank;var d=v.D;
        if(!s.NoGlass||interactive) {
            d.PushOpacity(interactive?.85:.37);v.Background(s.Scene,.12);d.Pop();
            for(int i=0;i<15;i++) v.Dot((i*193)%555,258-(now*(8+i%5)+i*37)%258,1+i%3,0x93dada,.7);
        }
        void Layer(bool back) {
            foreach(var f in school.Where(o=>o.Behind==back)) {
                d.PushTransform(new TranslateTransform(f.X,f.Y+(f.Bed?0:3*Sin(f.Beat*.55))));
                d.PushTransform(new RotateTransform(f.Bed?0:3*Sin(f.Beat)));
                double scale=back?.79:1;
                d.PushTransform(new ScaleTransform(scale*(.55+.45*Abs(f.Face)),scale));
                v.Fish(f.Id,0,0,f.Size,f.Face>0);
                d.Pop();d.Pop();d.Pop();
            }
        }
        Layer(true);
        foreach(int i in s.Decor) {
            var b=ObjectBox(i);
            d.DrawImage(Ornament(i),b);
            if(arrange) {
                d.DrawRectangle(null,new Pen(B(Mint),1),b);
                v.Box(b.Right-16,b.Top,16,16,Mint,3);
                v.Text("+",b.Right-13,b.Top-2,14,Ink);
            }
        }
        Layer(false);
        if(food.HasValue) v.Dot(food.Value.X,food.Value.Y,3,Gold);
        if(!interactive) return;
        v.Box(0,0,560,44,Ink,0,.9);
        v.Button("−",8,6,35,32,()=>ResizeTank(tank.Shell.Width-80));
        v.Button("+",48,6,35,32,()=>ResizeTank(tank.Shell.Width+80));
        v.Button("Choose fish",92,6,109,32,()=>Open(1));
        v.Button(arrange?"Finish editing":"Decor",208,6,122,32,()=>arrange=!arrange);
        v.Button("Hide",339,6,84,32,ToggleTank);
        v.Button("Done",431,6,120,32,()=>Interact(false),Mint);
        v.Box(16,209,528,37,Ink,10,.87);
        string hint=arrange?(s.Decor.Count==0?"Equip decorations in Tackle first":"Drag decor or pull its top right corner"):school.Count==0?"Choose a catch in Journal to add it here":"Drag water to move   ·   Click to feed   ·   Tap a fish";
        v.Text(inspecting<0?hint:Catalog.Fish[inspecting].Fact,280,217,14,White,1);
    }
}

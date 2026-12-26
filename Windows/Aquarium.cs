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
        public double X,Y,V,VY,Face=1,Target,Height,Until,Size,Beat,Cruise,Depth;
        public SwimCycle Cycle;
        public bool Behind;
        public int Id;
        public bool Fixed,Walking,Sideways,Octopus,Jelly,Eel,Glide,Hover,Bed;
        public Swimmer(int id,int slot) {
            Id=id;
            Fixed=new[]{3,24,34,74,75}.Contains(id);
            Sideways=id==13||id==61;
            Walking=Sideways||new[]{4,5,19,31,69}.Contains(id);
            Octopus=id==18||id==30||id==86;
            Jelly=id==12||id==72;
            Eel=new[]{14,57,78,81,94,102}.Contains(id);
            Glide=new[]{15,23,28,32,56,58,62,65,68,89,91,92,96,99,103}.Contains(id);
            Hover=new[]{11,27,33,77,79,86,88,93,97}.Contains(id);
            Bed=Fixed||Walking||new[]{18,30,76,80,82,83,90,98}.Contains(id);
            X=66+slot*84;Y=Bed?218:65+slot%3*59;
            Beat=Encounter.Rng.NextDouble()*2*PI;
            Face=Sideways||Octopus||Jelly||X>280?-1:1;
            Size=Min(88,42+Log10(Catalog.Fish[id].MaxMM/10.0)*16);
            if(!Fixed&&id!=82&&id!=90&&id!=98) Cycle=new SwimCycle(id);
        }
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
            school.Add(new Swimmer(id,school.Count));
        }
        if(now-fed>5) food=null;
        foreach(var f in school) {
            if(f.Fixed) continue;
            if(arrange) f.Behind=false;
            if(now>=f.Until) {
                f.Target=f.X>280?Encounter.Rng.Next(50,220):Encounter.Rng.Next(340,510);
                f.Height=Encounter.Rng.Next(49,203);
                f.Until=now+Encounter.Rng.Next(6,13);
                bool resting=f.Cruise==0;
                f.Cruise=f.Glide?22:f.Eel?31:36;
                if(f.Bed) {
                    bool right=f.X<162||(f.X<398&&Encounter.Rng.Next(2)==0);
                    f.Target=f.X+(right?113:-113);
                    f.Height=Encounter.Rng.Next(214,223);
                    f.Cruise=!resting&&Encounter.Rng.Next(4)==0?0:f.Sideways?23:f.Walking?13:f.Octopus?10:5;
                    f.Until=now+(f.Cruise==0?.65+Encounter.Rng.NextDouble()*.8:1.6+Encounter.Rng.NextDouble()*2.2);
                } else if(f.Jelly||f.Hover) {
                    f.Target=Max(72,Min(488,f.X+Encounter.Rng.Next(-100,101)));
                    f.Cruise=9;
                }
                f.Behind=!arrange&&!f.Jelly&&s.Decor.Count>0&&Encounter.Rng.Next(3)==0;
                if(f.Behind) {
                    var item=s.Place(s.Decor[Encounter.Rng.Next(s.Decor.Count)]);
                    f.Target=item.X;f.Height=item.Y-item.W*.28;
                    f.Cruise=f.Bed?17:32;
                    f.Until=now+Abs(f.Target-f.X)/f.Cruise+3;
                }
            }
            bool feeding=food!=null&&!f.Jelly&&!f.Bed;
            if(feeding) {f.Target=food.Value.X;f.Height=food.Value.Y;f.Until=now+.7;f.Behind=false;}
            f.Depth=Max(0,Min(1,f.Depth+(f.Behind?.85:-.7)*dt));
            double pulse=Pow(Max(0,Sin(f.Beat)),2);
            double speed=feeding?68:f.Cruise*(f.Octopus?.56+1.36*pulse:1+.14*Sin(f.Beat*.29));
            double vx=Max(-speed,Min(speed,(f.Target-f.X)*1.3));
            double limit=f.Bed?(speed==0?0:4):f.Hover||f.Jelly?5:18;
            double height=f.Bed?Max(212,Min(222,f.Height)):Max(47,Min(215,f.Height));
            double vy=Max(-limit,Min(limit,(height-f.Y)*.6));
            if(f.Jelly) {vy+=7.5-32*pulse;vx+=3.2*Sin(f.Beat*.45);}
            if(f.Glide||f.Hover) vy+=3*Cos(f.Beat);
            if(!f.Bed) vy+=Max(0,54-f.Y)-Max(0,f.Y-206);
            double ease=1-Exp(-dt*(f.Jelly||f.Walking?5:feeding?3.2:1.8));
            f.V+=(vx-f.V)*ease;f.VY+=(vy-f.VY)*ease;
            f.X=Max(44,Min(516,f.X+f.V*dt));f.Y=Max(36,Min(224,f.Y+f.VY*dt));
            if(!f.Sideways&&!f.Octopus&&!f.Jelly&&Abs(f.V)>2) f.Face+=Max(-4*dt,Min(4*dt,Sign(f.V)-f.Face));
            double pace=Sqrt(f.V*f.V+f.VY*f.VY);
            if(f.Walking) f.Beat+=dt*f.V*(f.Face>0?-1:1)*1.25*34/(f.Size*(1-.21*f.Depth));
            else if(f.Jelly) f.Beat+=dt*(f.Id==72?2.4:1.97);
            else if(f.Octopus) f.Beat+=dt*(2.05+.055*pace);
            else if(f.Glide) f.Beat+=dt*(.95+.03*pace);
            else f.Beat+=dt*(1.6+.11*pace);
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
                double lift=f.Walking?.31*Abs(Sin(f.Beat)):f.Octopus?.65*Max(0,Sin(f.Beat)):0;
                d.PushTransform(new TranslateTransform(f.X,f.Y-lift*f.Size/34));
                double tilt=f.Bed?0:f.Hover||f.Jelly?2.6*Sin(f.Beat):Max(-16,Min(16,40*Atan2(f.VY,Max(25,Abs(f.V)))))*Sign(f.Face);
                d.PushTransform(new RotateTransform(tilt));
                double scale=1-.21*f.Depth;
                d.PushTransform(new ScaleTransform(scale*(.58+.42*Abs(f.Face))*(f.Face>0?-1:1),scale));
                if(f.Cycle==null) v.Fish(f.Id,0,0,f.Size);
                else {
                    double unit=f.Size/34;
                    d.DrawImage(f.Cycle.Frame(f.Beat),new Rect(-20*unit,-15*unit,40*unit,30*unit));
                }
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

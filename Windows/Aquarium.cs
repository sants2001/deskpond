using System;
using System.Linq;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Media;
using static View;
using Forms=System.Windows.Forms;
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
        public bool Behind,Dressed;
        public int Shelter=-1;
        public int Id;
        public bool Fixed,Walking,Sideways,Octopus,Jelly,Eel,Glide,Hover,Bed;
        public Swimmer(int id,int slot,bool dressed=false) {
            Id=id;Dressed=dressed;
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
            if(!Fixed&&id!=90&&id!=98) Cycle=new SwimCycle(id,dressed);
        }
        public Rect Bounds=>new Rect(X-Size/2,Y-Size*.32,Size,Size*.64);
    }
    List<Swimmer> school=new List<Swimmer>();
    double glassOpacity=1;
    static double GlassAt(double current,Point pointer,bool editing,double dt) {
        bool over=!editing && new Rect(0,0,560,258).Contains(pointer);
        return editing?1:current+((over?.15:1)-current)*(1-Exp(-dt*6));
    }
    bool resizingTank;
    double initialMouseX,initialWidth;
    int editing=-1;
    static readonly int[] ThemeRanks={1,2,4,7},Tops={0xabffff,0xffba81,0xb7b5ff,0x6cffc9},Bottoms={0x063661,0xbf4168,0x42308b,0x17697e};
    void TankMenu(Forms.ToolStripItemCollection menu) {
        var corners=new Forms.ToolStripMenuItem("Move to Corner");
        var colors=new Forms.ToolStripMenuItem("Aquarium Color");
        for(int i=0;i<4;i++) {
            int n=i;
            corners.DropDownItems.Add(new[]{"Top Left","Top Right","Bottom Left","Bottom Right"}[i],null,(a,b)=>{
                var area=SystemParameters.WorkArea;
                tank.Show(n%2==0?area.Left+18:area.Right-18-tank.Shell.Width,n<2?area.Top+18:area.Bottom-18-tank.Shell.Height);
                Remember();
            });
            bool unlocked=s.Rank>=ThemeRanks[n];
            string title=new[]{"Reef","Sunset","Moonlight","Aurora"}[n]+(unlocked?"":"   (Rank "+ThemeRanks[n]+")");
            colors.DropDownItems.Add(new Forms.ToolStripMenuItem(title,null,(a,b)=>{s.Theme=n;s.Write();}){Enabled=unlocked,Checked=s.Theme==n});
        }
        menu.Add(corners);menu.Add(colors);
        var residents=new Forms.ToolStripMenuItem("Boss residents");
        var exhibits=new Forms.ToolStripMenuItem("Aquarium exhibits");
        exhibits.DropDownItems.Add(new Forms.ToolStripMenuItem("None",null,(a,b)=>{s.Exhibit=0;s.Write();}){Checked=s.Exhibit==0});
        for(int i=0;i<3;i++) {
            int n=i;
            residents.DropDownItems.Add(new Forms.ToolStripMenuItem(BossNames[n],null,(a,b)=>{s.HiddenBosses^=1<<n;s.Write();})
                {Enabled=s.HasLake(n+3),Checked=s.Resident(n)});
            exhibits.DropDownItems.Add(new Forms.ToolStripMenuItem(new[]{"Morning","Afternoon","Night"}[n],null,(a,b)=>{s.Exhibit=n+1;s.Write();})
                {Enabled=s.CanExhibit(n),Checked=s.Exhibit==n+1});
        }
        var gear=new Forms.ToolStripMenuItem("Boss rewards");
        gear.DropDownItems.Add(new Forms.ToolStripMenuItem("Inkbrush rod",null,(a,b)=>{s.Inkbrush=!s.Inkbrush;s.Write();})
            {Enabled=s.HasLake(3),Checked=s.Inkbrush});
        gear.DropDownItems.Add(new Forms.ToolStripMenuItem("Shark tooth float",null,(a,b)=>{s.SharkTooth=!s.SharkTooth;s.Write();})
            {Enabled=s.HasLake(4),Checked=s.SharkTooth});
        gear.DropDownItems.Add(new Forms.ToolStripMenuItem("Storm lantern",null,(a,b)=>{s.StormLight=!s.StormLight;s.Write();})
            {Enabled=s.HasLake(5),Checked=s.StormLight});
        menu.Add(gear);menu.Add(residents);menu.Add(exhibits);
        PhotoMenu(menu);
        menu.Add(s.NoGlass?"Show Aquarium Glass":"Hide Aquarium Glass",null,(a,b)=>{s.NoGlass=!s.NoGlass;s.Write();});
    }
    void FitItem(Placement item) {
        item.W=Max(32,Min(152,item.W));
        item.X=Max(4+item.W/2,Min(556-item.W/2,item.X));
        item.Y=Max(54+item.W,Min(256,item.Y));
    }
    void EditBar() {
        var v=tank;
        if(!s.Decor.Contains(editing)) editing=s.Decor.FirstOrDefault();
        if(s.Decor.Count>0) {
            int id=editing;
            void Cycle(int by) {editing=s.Decor[(s.Decor.IndexOf(id)+by+s.Decor.Count)%s.Decor.Count];}
            void Zoom(int by) {var p=s.Place(id);p.W+=by;FitItem(p);s.Write();}
            v.Button("‹",8,6,32,32,()=>Cycle(-1));
            v.Text(Catalog.Items[id].Name,113,12,14,Gold,1);
            v.Button("›",185,6,32,32,()=>Cycle(1));
            v.Button("−",227,6,37,32,()=>Zoom(-8));v.Button("+",271,6,37,32,()=>Zoom(8));
            v.Button("Reset",318,6,93,32,()=>{s.Layout[(s.Scene-19)*8+id-11]=null;s.Place(id);s.Write();});
        } else v.Button("Shop decorations",10,6,197,32,()=>{Interact(false);Open(2);tab=2;});
        v.Button("Done",423,6,127,32,()=>arrange=false,Mint);
    }
    int GroupCount=>s.Automatic?Max(1,(s.Collected().Length+5)/6):1;
    void ChangeGroup(int by) {tankPage=(tankPage+by+GroupCount)%GroupCount;inspecting=-1;}
    void TankBar() {
        var v=tank;
        if(arrange) {EditBar();return;}
        v.Button("Min",8,6,44,32,()=>ResizeTank(280));
        v.Button("Max",56,6,44,32,()=>ResizeTank(1120));
        v.Button("Choose fish",106,6,102,32,()=>Open(7));
        v.Button("Decor",214,6,74,32,()=>{arrange=true;inspecting=-1;});
        if(GroupCount>1) {
            v.Button("‹",294,6,31,32,()=>ChangeGroup(-1));
            v.Text((tankPage+1)+"/"+GroupCount,352,12,14,Mint,1);
            v.Button("›",379,6,31,32,()=>ChangeGroup(1));
        }
        v.Button("Hide",417,6,59,32,ToggleTank);
        v.Button("Done",481,6,69,32,()=>Interact(false),Mint);
        v.Line(537,256,558,235,White,2);v.Line(546,256,558,244,Mint,2);
    }
    void Visit(Swimmer f) {
        int id=s.Decor[Encounter.Rng.Next(s.Decor.Count)];
        var p=s.Place(id);
        bool hull=id>=16,light=id==13||id==14||id==15;
        double y=p.Y-p.W*(id==16?.23:.35);
        if(f.Bed&&y<184 || Abs(f.X-p.X)>(f.Bed||f.Hover?145:310)) {f.Behind=false;return;}
        f.Target=p.X+(light?Sign(f.X-p.X)*p.W*.36:0);f.Height=y;
        f.Cruise=f.Bed?17:32;
        f.Shelter=hull&&!f.Glide&&p.W>=f.Size*(id==16?1.2:1.45)?id:-1;
        f.Behind=!light;
        f.Until=now+Max(Abs(f.Target-f.X)/f.Cruise,Abs(f.Height-f.Y)/18)+(f.Shelter>=0?3:light?1.15:0);
    }
    void ToggleTank() {
        if(tank.IsVisible) {Interact(false);tank.Shell.Hide();return;}
        var a=SystemParameters.WorkArea;
        double initial=s.Width;
        glassOpacity=1;
        if(!s.Placed && initial==440) initial*=InterfaceScale;
        tank.Shell.Width=Min(initial,Min(a.Width,a.Height*560/258));tank.Shell.Height=tank.Shell.Width*258/560;
        tank.Show(s.Placed?s.Left:a.Right-tank.Shell.Width-18,s.Placed?s.Top:a.Bottom-tank.Shell.Height-18);
        Interact(false);
    }
    void ResizeTank(double width,bool persist=true) {
        var a=SystemParameters.WorkArea;
        double w=Min(Min(a.Width,a.Height*560/258),Max(280,Min(width,1120)));
        tank.Shell.Width=w;tank.Shell.Height=w*258/560;
        tank.Show(tank.Shell.Left,tank.Shell.Top);if(persist) Remember();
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
            resizingTank=!arrange&&p.X>=530&&p.Y>=231;
            if(resizingTank) {
                initialMouseX=Forms.Control.MousePosition.X;initialWidth=tank.Shell.Width;return;
            }
            if(!arrange) return;
            foreach(int i in s.Decor.AsEnumerable().Reverse().OrderByDescending(j=>j==editing))
            {
                var box=ObjectBox(i);
                if(!box.Contains(p)) continue;
                editing=i;
                decorId=i;dx=p.X-s.Place(i).X;dy=p.Y-s.Place(i).Y;
                scaling=p.X>box.Right-16&&p.Y<box.Top+16;
                original=box.Width;break;
            }
        };
        tank.Move=p=>{
            if(resizingTank) {
                ResizeTank(initialWidth+(Forms.Control.MousePosition.X-initialMouseX)/VisualTreeHelper.GetDpi(tank).DpiScaleX,false);
                return;
            }
            if(arrange&&decorId>=0) {
                var item=s.Place(decorId);
                if(scaling) item.W=Max(32,Min(152,original+.5*(p.X-start.X)-(p.Y-start.Y)));
                else {item.X=p.X-dx;item.Y=p.Y-dy;}
                FitItem(item);
            } else if(!arrange&&(p-start).Length>4) {
                tank.ReleaseMouseCapture();
                if(System.Windows.Input.Mouse.LeftButton==System.Windows.Input.MouseButtonState.Pressed) tank.Shell.DragMove();
                Remember();
            }
        };
        tank.Up=p=>{
            if(resizingTank) {resizingTank=false;Remember();return;}
            if(arrange){s.Write();return;}
            var hit=school.LastOrDefault(f=>f.Bounds.Contains(p));
            inspecting=hit==null||inspecting==hit.Id?-1:hit.Id;
            if(hit==null) {food=p;fed=now;}
        };
    }
    void Swim(double dt) {
        var ids=s.Automatic?s.Collected().Skip(6*tankPage).Take(6).ToList():s.Lineup;
        if(!ids.Contains(inspecting)) inspecting=-1;
        school.RemoveAll(f=>!ids.Contains(f.Id)||f.Dressed!=s.Dressed.Contains(f.Id));
        foreach(int id in ids) if(!school.Any(f=>f.Id==id)) school.Add(new Swimmer(id,school.Count,s.Dressed.Contains(id)));
        var pointer=tank.PointFromScreen(new Point(Forms.Control.MousePosition.X,Forms.Control.MousePosition.Y));
        pointer=new Point(pointer.X*560/tank.Shell.Width,pointer.Y*258/tank.Shell.Height);
        glassOpacity=GlassAt(glassOpacity,pointer,interactive,dt);
        if(now-fed>5) food=null;
        foreach(var f in school) {
            if(f.Shelter>=0 && (arrange||!s.Decor.Contains(f.Shelter)||food!=null)) {f.Shelter=-1;f.Behind=false;f.Until=0;}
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
                f.Shelter=-1;
                if(f.Behind) Visit(f);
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
        DrawTank(s,school,now,interactive,arrange,food,interactive?1:glassOpacity);
    }
    static double CurrentAt(double x,double t)=>.72*Sin(t*.92-x*.012)+.28*Sin(t*1.53-x*.021+.4);

    static void WaterLight(DrawingContext d,int scene,double t) {
        bool reef=scene==19;
        double center=reef?64:287,span=reef?265:scene==20?174:131;
        var tint=(SolidColorBrush)B(scene==21?0xe3bcff:scene==20?0xfff8aa:0x9dfaff);
        var clear=tint.Color;clear.A=0;
        var gradient=new LinearGradientBrush(tint.Color,clear,90);
        gradient.Freeze();
        for(int n=-3;n<=3;n++) {
            double x=center+n*(reef?14:20)+9*CurrentAt(center+n*34,t);
            double end=x+(reef?97:-24)+19*n+25*CurrentAt(x,t-.7);
            double depth=172+36*Sin(n*4+t*.55),w=2.3+2*(1+Cos(t*1.4+n*3));
            double light=.085+.059*Sin(t*1.21-n*1.8);
            foreach(double spread in new[]{3.7,2.6,1.8,1.1,.55}) {
                double dx=w*spread;
                var ray=new StreamGeometry();
                using(var g=ray.Open()) {
                    g.BeginFigure(new Point(x-dx,0),true,true);
                    g.LineTo(new Point(x+dx,0),false,false);
                    g.LineTo(new Point(end+dx*2.7,depth),false,false);
                    g.LineTo(new Point(end-dx*2.7,depth),false,false);
                }
                ray.Freeze();
                d.PushOpacity(light*.31);d.DrawGeometry(gradient,null,ray);d.Pop();
            }
        }
        for(int i=0;i<56;i++) {
            bool floor=i>=39;
            int row=i%5;
            double phase=i*2.41+t*(.88+.12*row),pulse=(1+Sin(phase))*.5;
            double x=(floor||reef?280:center)+(i*.618034%1*2-1)*(floor?108:span);
            double shift=CurrentAt(x,t-row*.28),y=floor?207+row*10:3+row*4.5;
            double strength=pulse*(floor?.16:.46-row*.064),w=(5+pulse*16)*(floor?1.45:1);
            double a=Round(x+shift*13-w/2),b=Round(y+2*Sin(phase+x*.08)+shift*1.6);
            d.PushOpacity(strength);
            d.DrawRectangle(tint,null,new Rect(a,b,Round(w),1));
            d.DrawRectangle(tint,null,new Rect(a+Round(w),b+(i%2==0?1:-1),Round(w*.46),1));
            if(pulse>.76) {
                d.PushOpacity((pulse-.76)*4);
                d.DrawRectangle(Brushes.White,null,new Rect(a+2,b-1,3,2));
                d.Pop();
            }
            d.Pop();
        }
        for(int i=0;i<24;i++) {
            double x=36+i*139%490,f=(t*(.019+.005*(i%3))+i*.618)%1;
            double size=i%4==0?1.5:1;
            d.PushOpacity(Sin(f*PI)*(.27+.19*Sin(i+t*1.32)));
            d.DrawRectangle(tint,null,new Rect(x+13*CurrentAt(x,t-f),240-f*233,size,size));
            d.Pop();
        }
        var glint=new LinearGradientBrush(Colors.Transparent,Colors.Transparent,90);
        glint.GradientStops.Add(new GradientStop(Color.FromArgb(143,201,255,255),.5));
        glint.Freeze();
        foreach(double edge in new[]{3,557})
            d.DrawRectangle(glint,null,new Rect(edge-.8,85+68*CurrentAt(edge,t*.64),1.6,64));
    }

    static readonly (int x,int y,int h)[][] Plants={
        new[]{(12,181,87),(94,232,54),(419,238,44),(546,149,90)},
        new[]{(27,252,65),(128,211,90),(392,218,49),(540,253,98),(119,93,68),(111,135,53),(480,86,-63),(483,127,-49)},
        new[]{(19,258,36),(49,1,-51),(497,1,-59),(535,253,32)},
        new[]{(19,255,44),(102,222,26),(471,73,-38),(546,254,62)}
    };
    static readonly int[][] Foliage={
        new[]{0x075473,0x128074,0x55ad64,0xb8dc57},
        new[]{0x094c42,0x397828,0x82ac26,0xe2e353},
        new[]{0x193368,0x255d92,0x3299b9,0x71eefb},
        new[]{0x073353,0x195e65,0x589047,0xb5c960}
    };
    static readonly double[] BladeLength={1,.75,.59,.43,.32},BladeReach={.12,.35,.56,.64,.86};

    static void WaterGarden(DrawingContext d,int scene,double t) {
        if(scene==22) {
            var glow=new RadialGradientBrush(Color.FromRgb(255,177,58),Color.FromArgb(0,255,177,58));
            glow.Freeze();
            foreach(var (x,y) in new[]{(63,108),(115,142),(476,128),(528,105)}) {
                d.PushOpacity(.23+.12*CurrentAt(x,t)+.04*Sin(t*4+x));
                d.DrawEllipse(glow,null,new Point(x,y),25,24);
                d.Pop();
            }
        }
        var shades=Foliage[scene-19];
        var left=new Point[21];var ridge=new Point[21];var right=new Point[21];
        void Ribbon(Point[] a,Point[] b,int shade,int start=0) {
            var blade=new StreamGeometry();
            using(var g=blade.Open()) {
                g.BeginFigure(a[start],true,true);
                for(int k=start+1;k<=20;k++) g.LineTo(a[k],false,false);
                for(int k=20;k>=start;k--) g.LineTo(b[k],false,false);
            }
            blade.Freeze();
            d.DrawGeometry(B(shades[shade]),null,blade);
        }
        d.PushOpacity(.88);
        var plants=Plants[scene-19];
        for(int index=0;index<plants.Length;index++) {
            var (x,y,h)=plants[index];
            bool broad=index>=4,hanging=!broad&&h<0;
            for(int j=0;j<(broad?1:hanging?2:5);j++) {
                int side=j%2==0?1:-1;
                double len=h*BladeLength[j],spread=side*(hanging?.09:BladeReach[j]),phase=j*2.1+x;
                for(int k=0;k<=20;k++) {
                    double u=k/20.0,wave=CurrentAt(x,t-1.1*u-j*.18);
                    double bend=spread*u+.22*wave*u*u+.061*Sin(8*u+phase+t)*u;
                    double mid=x+side*j+Abs(len)*bend,py=Round(y-len*u+Sin(u*1.57)*wave*spread*5);
                    double fold=Sin(11*u+phase+t),ruffle=.11*Cos(31*u+phase);
                    double r=hanging?.7:Min(4.1,Abs(len)*.083)*Pow(Sin(PI*u),.58)*(.82+.19*fold+ruffle);
                    if(broad) {
                        double px=Round(x+len*u+wave*3*u),arc=y-24*Sin(PI*u*.88)+u*(11*wave+2.2*fold+1.4*Cos(24*u+phase));
                        left[k]=new Point(px,Round(arc+r*1.7));
                        ridge[k]=new Point(px,Round(arc+r*fold));
                        right[k]=new Point(px,Round(arc-r*1.7));
                        continue;
                    }
                    left[k]=new Point(Round(mid-r),py);
                    ridge[k]=new Point(Round(mid+r*.61*fold),py);
                    right[k]=new Point(Round(mid+r),py);
                }
                Ribbon(left,right,0);Ribbon(ridge,right,1);Ribbon(left,right,1,10);
                Ribbon(ridge,right,2,7);Ribbon(ridge,right,3,broad?19:16);
                if(broad) {
                    var rim=new Point[21];
                    for(int k=0;k<=20;k++) rim[k]=new Point(right[k].X,right[k].Y+(left[k].Y-right[k].Y)*(.16+.09*Cos(k*2+phase)));
                    Ribbon(rim,right,3,6);
                    for(int k=4;k<=18;k++) {
                        d.PushOpacity(.425*(1+Sin(t*1.3+k*.55+x)));
                        d.DrawRectangle(B(0xfffa8b),null,new Rect(right[k].X,right[k].Y,2,1));
                        d.Pop();
                        d.DrawRectangle(B(shades[2]),null,new Rect(ridge[k].X,ridge[k].Y,2,1));
                    }
                }
                if(hanging) {
                    for(int k=3;k<=19;k+=3) {
                        var p=ridge[k];int dx=k%2==0?1:-1;
                        d.DrawRectangle(B(shades[2]),null,new Rect(p.X+dx*1.7-1,p.Y,2,3));
                        d.DrawRectangle(B(shades[3]),null,new Rect(p.X+dx*2.5,p.Y+2,1,2));
                    }
                } else {
                    foreach(int k in new[]{6,9,13,17})
                        d.DrawRectangle(B(shades[k<11?1:2]),null,new Rect(left[k].X,left[k].Y,1,2));
                }
            }
        }
        d.Pop();
    }

    static void WaterBubbles(DrawingContext d,double t) {
        var rim=new Pen(B(0x88eafb),.85);
        rim.Freeze();
        for(int i=0;i<16;i++) {
            double phase=(t*(.047+.009*(i%4))+i*.618)%1;
            int origin=(i%2==0?36:469)+i*29%57;
            double x=origin+CurrentAt(origin,t-phase)*10+Sin(t*1.21+i)*3;
            double y=244-phase*228,r=1.4+i%4*.78,fade=Sin(PI*phase);
            d.PushOpacity(.44*fade);
            d.DrawEllipse(null,rim,new Point(x,y),r,r);
            d.Pop();d.PushOpacity(.7*fade);
            d.DrawEllipse(Brushes.White,null,new Point(x-.59*r+.75,y-.72*r+.75),.75,.75);
            d.Pop();
        }
    }

    void DrawTank(Save s,List<Swimmer> school,double now,bool interactive,bool arrange,Point? food,double glass=1) {
        var v=tank;var d=v.D;
        double waterTime=SystemParameters.ClientAreaAnimation?now:0;
        if(!s.NoGlass||interactive) {
            d.PushOpacity(glass);
            d.PushOpacity(interactive?1:.82);v.Background(s.Scene,0);d.Pop();
            d.PushOpacity(interactive?.24:.12);
            d.DrawRoundedRectangle(Gradient(Tops[s.Theme],Bottoms[s.Theme]),new Pen(B(Tops[s.Theme]),3),new Rect(1,1,558,256),16,16);
            d.Pop();
            if(glass>.16) {
                d.PushOpacity((glass-.16)/(.84*glass));
                WaterLight(d,s.Scene,waterTime);
                WaterGarden(d,s.Scene,waterTime);
                d.Pop();
            }
            WaterBubbles(d,waterTime);
            d.Pop();
        }
        void Layer(bool back) {
            foreach(var f in school.Where(o=>o.Behind==back)) {
                bool crisp=f.Cycle?.Crisp==true;
                double visible=1;
                if(f.Shelter>=0) visible*=Min(1,.1+Abs(f.X-f.Target)/24);
                d.PushOpacity(visible);
                double lift=crisp?0:f.Walking?.31*Abs(Sin(f.Beat)):f.Octopus?.65*Max(0,Sin(f.Beat)):0;
                d.PushTransform(new TranslateTransform(crisp?Round(f.X):f.X,crisp?Round(f.Y):f.Y-lift*f.Size/34));
                double tilt=crisp||f.Bed?0:f.Hover||f.Jelly?2.6*Sin(f.Beat):Max(-16,Min(16,40*Atan2(f.VY,Max(25,Abs(f.V)))))*Sign(f.Face);
                d.PushTransform(new RotateTransform(tilt));
                double scale=1-.21*f.Depth;
                d.PushTransform(new ScaleTransform(scale*(crisp?1:.58+.42*Abs(f.Face))*(f.Face>0?-1:1),scale));
                if(f.Cycle==null) v.Portrait(f.Id,0,0,f.Size,f.Dressed);
                else {
                    double unit=f.Size/34;
                    d.DrawImage(f.Cycle.Frame(f.Beat),new Rect(-20*unit,-15*unit,40*unit,30*unit));
                }
                d.Pop();d.Pop();d.Pop();d.Pop();
            }
        }
        Layer(true);
        void OrnamentAt(int id,Rect frame) {
            bool sway=id==11&&!arrange&&waterTime>0&&!s.NoGlass;
            var image=Ornament(id);
            if(!sway) { d.DrawImage(image,frame);return; }
            double joint=Round(frame.Bottom-frame.Height*.23),x=frame.X+frame.Width/2;
            d.PushClip(new RectangleGeometry(new Rect(frame.X,joint,frame.Width,frame.Bottom-joint)));
            d.DrawImage(image,frame);
            d.Pop();
            d.PushClip(new RectangleGeometry(new Rect(frame.X-frame.Width*.1,frame.Y-frame.Height*.1,frame.Width*1.2,joint-frame.Y+frame.Height*.1)));
            d.PushTransform(new RotateTransform(.067*180/PI*CurrentAt(x,waterTime),x,joint));
            d.DrawImage(image,frame);
            d.Pop();d.Pop();
        }
        if(!arrange) for(int i=0;i<3;i++) if(s.Resident(i)) v.Resident(i,now,s.AnglerLook,s.ShowCat,!s.NoGlass&&s.Decor.Contains(16)?s.Place(16):null);
        d.PushOpacity(glass);
        if(!arrange) {
            if(s.Exhibit>=1&&s.Exhibit<=3) {
                int n=s.Exhibit-1;
                OrnamentAt(new[]{11,18,15}[n],new Rect(8,140,108,108));
                d.DrawImage(Ornament(n==1?12:13),new Rect(91,193,54,54));
            }
            if(s.StormLight&&s.HasLake(5)) d.DrawImage(Ornament(14),new Rect(444,176,72,72));
        }
        foreach(int i in s.Decor.OrderBy(j=>arrange&&editing==j?300:s.Place(j).Y)) {
            var p=s.Place(i);
            var b=new Rect(p.X-p.W/2,p.Y-p.W,p.W,p.W);
            d.PushOpacity(.25);d.DrawEllipse(B(Ink),null,new Point(b.X+b.Width/2,b.Bottom-2),b.Width*.46,b.Width*.06);d.Pop();
            if(i==14) {d.PushOpacity(.19+.04*Sin(waterTime*2));v.Dot(b.X+b.Width*.5,b.Top+b.Height*.45,b.Width*.46,Gold);d.Pop();}
            OrnamentAt(i,b);
            if(arrange) {
                d.DrawRectangle(null,new Pen(B(editing==i?Gold:Mint),editing==i?2:1),b);
                v.Box(b.Right-16,b.Top,16,16,Mint,3);
                v.Text("+",b.Right-13,b.Top-2,14,Ink);
            }
        }
        d.Pop();
        Layer(false);
        if(s.ShowCat&&!arrange&&!s.Resident(2)) v.AnglerCat(now);
        if(food.HasValue) v.Dot(food.Value.X,food.Value.Y,3,Gold);
        if(!interactive) return;
        v.Box(0,0,560,44,Ink,0,.9);
        TankBar();
        if(inspecting<0&&school.Count>0&&!arrange) return;
        int infoTop=inspecting<0?51:school.Any(f=>f.Id==inspecting&&f.Y>135)?51:209;
        v.Box(16,infoTop,514,40,Ink,10,.87);
        string hint=arrange?(s.Decor.Count==0?"Equip decorations in Tackle first":"Drag decor or pull its top right corner"):school.Count==0?"Choose a catch in Journal to add it here":"Drag water to move   ·   Click to feed   ·   Tap a fish";
        v.Text(inspecting<0?hint:Catalog.Fish[inspecting].Fact,274,infoTop+5,13,White,1,493);
    }
}

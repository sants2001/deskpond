using System;
using System.Windows;
using System.Windows.Media;
using static System.Math;
using static View;

public partial class Save {
    public bool RadioOn,RadioPaused;
    public int WindowPercent;
    public int RadioTrack=-1,Dashboard,OrdinaryRipples,Cove,Weather,Furniture,Boat;
    public double? RadioX,RadioY;
}

partial class Deskpond {
    readonly View radio=new View(324,192,false);
    static readonly string[] Stations={"Morning","Afternoon","Night","Lake","Petals","Stars","Maple","Cove","Reeds","Daybreak"};
    static readonly string[] Tracks={"Sunrise","Lazy afternoon","Moonlit lake","Old pier","Petals on the Line","Shooting Stars","Maple Glow","Quiet Cove","Water Reeds","First Light"};
    // Save slot 5 belonged to Lantern Drift. Never reuse it for a new song.
    int Station {
        get {
            int i=s.RadioTrack;
            if(i<0||i==5||i>Stations.Length) return Encounter.Pool(DateTime.Now.Hour);
            return i<5?i:i-1;
        }
    }
    void SaveStation(int index) => s.RadioTrack=index<5?index:index+1;
    int Palette=>Max(0,Min(s.Dashboard,2));
    bool radioPreview;
    Point? radioGrip;
    void CastSpot() { if(boss>=0) OfferBoss(boss);else Start(RandomGame()); }
    void InitRadio() {
        RenderOptions.SetBitmapScalingMode(radio,BitmapScalingMode.NearestNeighbor);
        radio.Paint=DrawRadio;
        radio.Dismiss=ToggleRadio;
        radio.Down=p=>radioGrip=p;
        radio.Move=p=>{
            if(!radioGrip.HasValue) return;
            var a=SystemParameters.WorkArea;
            radio.Shell.Left=Max(a.Left,Min(a.Right-radio.Shell.Width,radio.Shell.Left+(p.X-radioGrip.Value.X)*radio.Shell.Width/radio.W));
            radio.Shell.Top=Max(a.Top,Min(a.Bottom-radio.Shell.Height,radio.Shell.Top+(p.Y-radioGrip.Value.Y)*radio.Shell.Height/radio.H));
        };
        radio.Up=p=>{
            radioGrip=null;
            s.RadioX=radio.Shell.Left;s.RadioY=radio.Shell.Top;s.Write();
        };
    }
    void ShowRadio() {
        var area=SystemParameters.WorkArea;
        SaveStation(Station);
        radio.Show(s.RadioX??(area.Right-radio.Shell.Width-16),s.RadioY??(area.Top+16));
        Audio();
    }
    void ToggleRadio() {
        s.RadioOn=!s.RadioOn;
        if(s.RadioOn) ShowRadio();
        else {radio.Shell.Hide();radioPreview=false;Audio();}
        s.Write();
    }
    void Tune(int step) {
        if(FocusBoss()) return;
        if(step!=0) {SaveStation((Station+Stations.Length+step)%Stations.Length);s.RadioPaused=false;}
        else s.RadioPaused=!s.RadioPaused;
        s.Write();Audio();
        if(s.Silent(true)&&!s.RadioPaused) Open(4);
    }
    void DrawRadio() {
        var v=radio;
        v.Box(0,0,324,192,0xa6dbff,17,.78);
        v.Box(1,1,322,190,0x112038,16,.93);
        var box=new Rect(6,6,312,132);
        v.D.PushClip(new RectangleGeometry(box,12,12));
        if(radioPreview) {
            v.D.PushTransform(new MatrixTransform(1.5,0,0,1.5,6,6));
            DrawCornerScene(v);
            v.D.Pop();
        } else v.Lake(now,box,Encounter.Pool(DateTime.Now.Hour),s.Float,s.AnglerLook,s.PierLook,style:s);
        v.D.Pop();
        if(radioPreview) {
            bool result=ended;
            double elapsed=now-cornerResult;
            v.Text(!result?"Fish on!":elapsed<RevealAt?"Reeling in…":(r.Score>=r.Goal)?"Landed!":"Got away",162,152,16,White,1);
            return;
        }
        v.Button("×",289,10,24,24,ToggleRadio,Ink,16);
        int tint=new[]{0xff9d52,0x69dabc,0xaf9afa,0xff8176,0xff98bd,0x98baff,0xffad58,0x65cddd,0x8ad89a,0xffdc81}[Station];
        bool paused=s.RadioPaused||bossWindow?.Journal==false||s.Silent(true);
        v.Dot(31,165,18,0x253e56);v.Dot(31,165,16,Ink);
        int bob=162+(paused?0:(int)Round(Sin(now*3)*2));
        v.Line(31,bob-11,31,bob-4,tint,3);
        v.Dot(31,bob,7,White);v.Box(24,bob-6,14,7,tint,3);v.Line(20,bob+6,42,bob+6,0x7cd7ef,2);
        v.Text("RIPPLE FM",59,146,11,tint);
        if(paused) v.Text(s.Silent(true)?"MUTED":"PAUSED",132,146,10,Gold);
        else for(int i=0;i<5;i++) {double h=3+6*Abs(Sin(now*4+i));v.Box(134+5*i,159-h,3,h,Mint,1);}
        v.Text(Tracks[Station],59,161,Tracks[Station].Length>14?13:15,White);
        for(int i=0;i<3;i++) {
            int x=214+38*i,step=i-1,c=i==1?Ink:White;
            v.Dot(x,165,16,i==1?Mint:Blue);
            if(i!=1||paused) {
                int dir=i==0?-1:1;
                for(int j=-5;j<=5;j++) v.Line(x-4*dir,165+j,x+(4-Abs(j)*1.5)*dir,165+j,c,1.2);
                if(i!=1) v.Line(x+6*dir,160,x+6*dir,170,c,2);
            } else {v.Box(x-5,159,3,12,c,1);v.Box(x+2,159,3,12,c,1);}
            v.Hit(x-17,148,34,34,()=>Tune(step));
        }
    }
}

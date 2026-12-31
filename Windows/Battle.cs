using System;
using System.Windows;
using System.Windows.Media;
using static View;
using static System.Math;

partial class Deskpond {
    void DrawFloat(View v,double x,double y) {
        v.D.DrawImage(View.FloatSprite(s.Float),new Rect(x-11,y-11,22,22));
    }
    void Battle() {
        var v=game;
        v.Background(19,.56);
        v.Button("×",372,8,28,27,Close,Ink,17);
        v.Box(10,9,166,26,Ink,13);
        v.Text("Score",22,12,14);
        v.Text(r.Score+" / "+r.Goal,163,12,14,Gold,2);
        v.Button(Encounter.Tiers[r.Tier]+(r.Practice&&!ended?"   ›":""),185,9,116,26,()=>{
            if(r.Practice&&!ended) Start(r.Mode,(r.Tier+1)%5);
        },Ink,13);
        v.Box(307,9,58,26,Ink,13);
        v.Text(r.Mode==1?(5-r.Age).ToString("0.0")+"s":Min(5,r.Attempt+1)+"/5",336,12,14,White,1);
        if(ended) {
            bool win=r.Score>=r.Goal;
            if(now-cornerResult<RevealAt) {
                v.Text("Reeling in…",204,78,22,Honey,1);
                v.Text("Watch the live pier",204,115,15,White,1);
                return;
            }
            RoundSummary(win);return;
        }
        frame=r.Snapshot();
        if(r.Practice) v.Text("PRACTICE",17,40,10,Mint);
        if(r.Current>0) v.Text(Save.Currents[r.Current],361,40,12,Gold,2);
        var p=r.Target;
        bool perfect=r.Mode==0&&Abs(r.Offset)<=r.TimingPerfect;
        string hint;
        switch(r.Mode) {
        case 0:
            v.Dot(p.X,p.Y,r.RingRadius,0x135667);
            v.Fish(r.Id,p.X,p.Y,50*r.RingRadius/32);
            v.Dot(p.X,p.Y,r.RingRadius,0x148961,2*r.TimingWindow);
            v.Dot(p.X,p.Y,r.RingRadius,Mint,2*r.TimingGreat);
            v.Dot(p.X,p.Y,r.RingRadius,White,2*r.TimingPerfect);
            v.Dot(p.X,p.Y,r.RingRadius+r.Offset,perfect?White:r.Pause>0&&Abs(r.Offset)>r.TimingWindow?0xff947f:Gold,perfect?3:2);
            hint=perfect?"Tap for 100!":"Match gold to the white line";
            break;
        case 1:
            v.Line(r.Lure.X-18,0,r.Lure.X,r.Lure.Y,White);
            v.Fish(r.Id,p.X,p.Y,72);
            v.Dot(r.Lure.X,r.Lure.Y,r.Radius,r.OnFish?Mint:Gold,3);
            DrawFloat(v,r.Lure.X,r.Lure.Y);
            hint=r.Started?"Stay on the fish   "+r.Tracked.ToString("0.00")+"s":"Hold and drag onto the fish";
            break;
        case 2:
            v.D.PushOpacity(.55);v.Dot(p.X,p.Y,r.Radius,0x45d6d8);v.D.Pop();
            v.Fish(r.Id,p.X,p.Y,r.Radius*1.5);
            v.Dot(p.X,p.Y,r.Radius+4,Mint,2);
            v.Dot(p.X-r.Radius*.53,p.Y-r.Radius*.57,4,White);
            hint=r.Started?"Pop now   +"+r.PopValue:"Tap to start    ·    Pop 5 bubbles";
            break;
        default:
            Dial(v);
            double fishX=311+3*Sin(now*1.7),fishY=144+2*Cos(now*2.3);
            v.Fish(r.Id,fishX,fishY,63,true);
            for(int i=0;i<2;i++) v.Dot(fishX+32+4*i,fishY-4-(now*12+i*9)%18,1.6-i*.4,0x96ece9,1);
            hint="Tap on the white center line";
            break;
        }
        if(r.Pause>0) hint=r.Message;
        v.Box(55,172,298,29,Ink,14);
        v.Text(hint,204,176,14,r.Pause>0?Gold:White,1);
    }
    void Dial(View v) {
        var d=v.D;
        d.PushTransform(new TranslateTransform(204,104));
        v.Line(-143,19,151,-58,Ink,9);
        v.Line(-143,19,151,-58,Soft,5);
        v.Line(-142,19,-59,-3,0xab612f,19);
        v.Line(-142,16,-59,-6,0xffca84,8);
        for(int i=0;i<8;i++) v.Line(-140+i*10,9-i*2.6,-136+i*10,27-i*2.6,0x965332,2);
        v.Line(42,35,96,-28,Mint,1.4);v.Line(96,-28,142,-45,Mint,1.4);
        v.Dot(96,-28,4,Soft,2);v.Dot(142,-45,4,Soft,2);
        double x=156+4*Sin(now*2);
        v.Line(142,-45,x,17,Mint);DrawFloat(v,x,20);
        d.DrawEllipse(Gradient(0xadcede,0x25415f),new Pen(B(Ink),2),new Point(),62,62);
        v.Dot(0,0,57,Ink);
        for(int i=0;i<6;i++) v.Dot(0,0,45+2*i,0x54dfe1,1.2);
        v.Dot(0,0,41,Panel);v.Dot(0,0,40,Soft,2);
        d.PushTransform(new RotateTransform(r.Zone*180/PI));
        void Band(double limit,int tint,double outer=58) {
            double a=limit*Encounter.RadiansPerOffset;
            var zone=new StreamGeometry();
            using(var path=zone.Open()) {
                path.BeginFigure(new Point(outer*Cos(a),-outer*Sin(a)),true,true);
                path.ArcTo(new Point(outer*Cos(a),outer*Sin(a)),new Size(outer,outer),0,false,SweepDirection.Clockwise,true,false);
                path.LineTo(new Point(41*Cos(a),41*Sin(a)),true,false);
                path.ArcTo(new Point(41*Cos(a),-41*Sin(a)),new Size(41,41),0,false,SweepDirection.Counterclockwise,true,false);
            }
            d.DrawGeometry(B(tint),null,zone);
        }
        Band(r.TimingWindow,0xffaa20);
        Band(r.TimingGreat,0xffdf52);
        Band(r.TimingPerfect+.20,0x935018,62);
        Band(r.TimingPerfect,0xffffff,62);
        d.Pop();
        d.PushTransform(new RotateTransform(r.Angle*180/PI));
        for(int i=0;i<10;i++) {
            double t=i*PI/5;v.Dot(28*Cos(t),28*Sin(t),6,Ink);v.Dot(28*Cos(t),28*Sin(t),6,Blue,1.5);
        }
        v.Line(-31,0,37,0,Soft,8); v.Dot(-31,0,10,Ink);v.Dot(-31,0,8,0xe79753);v.Dot(-31,0,3,Panel);
        d.DrawGeometry(Gradient(0xffffff,0x16deff),new Pen(B(Ink),1.5),Geometry.Parse("M 9,-3 L 36,-6 61,0 36,6 9,3 Z"));
        v.Line(13,0,54,0,White,2);
        v.Dot(0,0,15,Ink);v.Dot(0,0,13,Gold);v.Dot(0,0,10,Blue);v.Dot(0,0,6,0xfdb66c);v.Line(-4,0,4,0,Ink,2);
        d.Pop();d.Pop();
    }
}

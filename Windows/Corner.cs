using System;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Text.RegularExpressions;
using System.Runtime.InteropServices;
using static System.Math;
using static View;

partial class Deskpond {
    static readonly BitmapSource[] landings=new BitmapSource[180];
    static BitmapSource landingSheet;
    void DrawLanding(View v,Rect box,double age,int sprite,SwimCycle cycle) {
        int i=age<1?(int)(30*age):30+(int)((age-1)*15)%30;
        int k=60*Encounter.Pool(DateTime.Now.Hour)+i;
        if(landingSheet==null) landingSheet=Load("PierLift.png");
        if(landings[k]==null) landings[k]=new CroppedBitmap(landingSheet,new Int32Rect(k%10*208,k/10*88,208,88));
        var pose=PierArt.Frames;
        var d=v.D;
        d.PushTransform(new TranslateTransform(box.X,box.Y));
        d.PushTransform(new ScaleTransform(box.Width/208,box.Height/88));
        d.DrawImage(landings[k],new Rect(0,0,208,88));
        double moment=i<30?i/30d:1+(i-30)/15d;
        int beat=(int)(moment*5),mood=moment<.4?2:moment>1.1?8:1;
        int hop=moment>=.4&&moment<.8?(int)Round(2*Sin((moment-.4)*PI/.4)):0;
        v.LakeLayers(new Rect(0,0,208,88),k/60,beat,63+(mood-1)*10+beat%10,s.AnglerLook,s.PierLook,hop);
        v.LineFloat(new Rect(0,0,208,88),132+k,s.Float);
        d.PushClip(new RectangleGeometry(new Rect(0,0,208,74)));
        d.PushTransform(new TranslateTransform(pose[i,0],pose[i,1]));
        d.PushTransform(new RotateTransform(pose[i,3]*.001*180/PI));
        double unit=pose[i,2]*.001;
        if(cycle==null) v.Fish(sprite,0,0,34*unit);
        else d.DrawImage(cycle.Frame(age*4+5*(1-Exp(-4*age))),new Rect(-20*unit,-15*unit,40*unit,30*unit));
        d.Pop();d.Pop();d.Pop();d.Pop();d.Pop();
    }
    readonly View corner=new View(208,88,false);
    static readonly BitmapSource[] emptyFrames=new BitmapSource[90];
    static BitmapSource emptySheet;
    const double LiftDelay=.48, RevealAt=1.55, FinishAt=2.95;
    static double LiftAge(double elapsed)=>Max(0,(elapsed-LiftDelay)*.78);
    double cornerStart,cornerResult=double.NegativeInfinity;
    SwimCycle cornerCycle;
    void SyncCorner() {
        bool playing=game.IsVisible&&!ended;
        bool result=game.IsVisible&&ended;
        double age=now-(cornerResult);
        if(!playing&&(!result||age>=FinishAt)) {
            if(corner.IsVisible) corner.Shell.Hide();
            cornerCycle=null;
            radioPreview=false;
            return;
        }
        if(radio.IsVisible) {
            if(!radioPreview) cornerStart=now;
            radioPreview=true;
            if(corner.IsVisible) corner.Shell.Hide();
            return;
        }
        radioPreview=false;
        if(!corner.IsVisible) {
            cornerStart=now;
            var area=SystemParameters.WorkArea;
            corner.ClickThrough(true);
            corner.Show(area.Right-corner.Shell.Width-16,area.Top+16);
        }
        corner.Shell.Opacity=playing?Min(1,.4+5*(now-cornerStart)):Min(1,3*(FinishAt-age));
        corner.InvalidateVisual();
    }
    void DrawCorner()=>DrawCornerScene(corner);
    void DrawCornerScene(View corner) {
        bool result=ended;
        var box=new Rect(0,0,208,88);
        int pool=Encounter.Pool(DateTime.Now.Hour);
        double elapsed=now-(cornerResult);
        if(!result||elapsed<LiftDelay) {
            double t=Max(0,now-cornerStart);
            if(t<.8) DrawToss(corner,box,t);
            else corner.Lake(t,box,pool,s.Float,s.AnglerLook,s.PierLook,style:s);
        } else {
            double age=LiftAge(elapsed);
            if(r.Score>=r.Goal) {
                DrawLanding(corner,box,age,r.Id,cornerCycle);
            } else {
                if(emptySheet==null) emptySheet=Load("EmptyHook.png");
                int i=pool*30+Min(29,(int)(age*20));
                var frame=emptyFrames[i]??(emptyFrames[i]=new CroppedBitmap(emptySheet,new Int32Rect(i%10*208,i/10*88,208,88)));
                corner.D.DrawImage(frame,box);
                int beat=i%30/4;
                corner.LakeLayers(box,pool,beat,(i%30<11?73:83)+beat,s.AnglerLook,s.PierLook);
            }
        }
    }
    static BitmapSource castSheet;
    static readonly BitmapSource[] tossFrames=new BitmapSource[72];
    void DrawToss(View v,Rect box,double age) {
        if(castSheet==null) castSheet=Load("PierCast.png");
        int k=Encounter.Pool(DateTime.Now.Hour)*24+(int)(30*age);
        if(tossFrames[k]==null) tossFrames[k]=new CroppedBitmap(castSheet,new Int32Rect(k%8*208,k/8*88,208,88));
        v.D.DrawImage(tossFrames[k],box);
        int beat=k%24/6;
        v.LakeLayers(box,k/24,beat,50+beat,s.AnglerLook,s.PierLook);
        v.LineFloat(box,60+k,s.Float);
    }
    static string Weight(long mg)=>mg<1000?mg+" mg":mg<1000000?(mg/1000d).ToString("0.0")+" g":(mg/1000000d).ToString("0.00")+" kg";
}

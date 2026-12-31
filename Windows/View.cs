using System;
using System.Collections.Generic;
using System.Globalization;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Input;
using System.Windows.Interop;
using System.Runtime.InteropServices;
using static System.Math;

partial class View : FrameworkElement {
    public readonly Window Shell;
    public readonly double W,H;
    public Action Paint;
    public Action<Point> Down,Move,Up;
    public Action Dismiss;
    public Point MouseAt;
    public DrawingContext D;
    readonly List<(Rect area,Action action)> hits=new List<(Rect,Action)>();
    static readonly Dictionary<int,Brush> palette=new Dictionary<int,Brush>();
    public const int Ink=0x07172f, Panel=0x142945, Blue=0x254666, White=0xf7fbff, Soft=0xa7c6df, Mint=0x75efbd, Gold=0xffce65;
    public static int[] Grades={0xcee5e7,0x75efae,0x69caff,0xe1a1ff,0xffca54};
    public static string Asset(string name)=>System.IO.Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"Assets",name);
    public static BitmapSource Load(string file) {
        var src=new BitmapImage(new Uri(Asset(file)));
        src.Freeze(); return src;
    }
    public static BitmapSource Pond=Load("Pond.png"), Atlas=Load("Creatures.png"), Decor=Load("Decor.png"), Waters=Load("Waters.png");
    static BitmapSource[] fish=new BitmapSource[Catalog.Fish.Length], things=new BitmapSource[8], scenes=new BitmapSource[4];
    public const int AtlasCount=105;
    public static BitmapSource Reef(int id,bool dressed)=>Load("Reef"+id+(dressed?"Outfit":"")+".png");
    public static BitmapSource ReefPortrait(int id,bool dressed)=>new CroppedBitmap(Reef(id,dressed),new Int32Rect(18,24,204,132));
    public static BitmapSource Sprite(int n)=>fish[n]??(fish[n]=n>=AtlasCount?ReefPortrait(n,false):new CroppedBitmap(Atlas,new Int32Rect(n%7*204,n/7*132,204,132)));
    public static BitmapSource Scenery(int i)=>i==19?Pond:scenes[i-19]??(scenes[i-19]=new CroppedBitmap(Waters,new Int32Rect(0,(i-20)*482+4,1086,474)));
    public static BitmapSource Ornament(int id) {
        int n=id-11,k=n%4;
        int[] a=n<4?new[]{0,448,887,1330,1774}:new[]{0,409,893,1330,1774};
        return things[n]??(things[n]=new CroppedBitmap(Decor,new Int32Rect(a[k],n<4?0:429,a[k+1]-a[k],n<4?429:458)));
    }
    public View(int w,int h,bool activate=true) {
        W=w;H=h;
        Shell=new Window{Title="Deskpond",Width=w,Height=h,ResizeMode=ResizeMode.NoResize,WindowStyle=WindowStyle.None,
            ShowInTaskbar=false,Topmost=true,AllowsTransparency=true,Background=Brushes.Transparent,ShowActivated=activate,Content=this};
        Shell.Closing+=(s,e)=>{if(Dismiss!=null) {e.Cancel=true; Dispatcher.BeginInvoke(Dismiss);}};
        Shell.KeyDown+=(s,e)=>{if(e.Key==Key.Escape) Dismiss?.Invoke();};
        MouseLeftButtonDown+=(s,e)=> {
            var p=Local(e); MouseAt=p;
            for(int i=hits.Count-1;i>=0;i--) if(hits[i].area.Contains(p)) { hits[i].action(); InvalidateVisual(); return; }
            if(Down!=null) { CaptureMouse(); Down(p); }
            else if(p.Y<60) Shell.DragMove();
        };
        MouseMove+=(s,e)=>{ MouseAt=Local(e); if(IsMouseCaptured) Move?.Invoke(MouseAt); };
        MouseLeftButtonUp+=(s,e)=>{if(IsMouseCaptured){ReleaseMouseCapture();Up?.Invoke(Local(e));}};
    }
    Point Local(MouseEventArgs e)=>LocalPoint(e.GetPosition(this));
    internal Point LocalPoint(Point p) {
        return new Point(p.X*W/ActualWidth,p.Y*H/ActualHeight);
    }
    public void Show(double x,double y) {
        var a=SystemParameters.WorkArea;
        Shell.Left=Max(a.Left,Min(a.Right-Shell.Width,x));
        Shell.Top=Max(a.Top,Min(a.Bottom-Shell.Height,y));
        Shell.Show(); InvalidateVisual();
    }
    public void Center() {
        var a=SystemParameters.WorkArea;
        Show(a.Left+(a.Width-Shell.Width)/2,a.Top+(a.Height-Shell.Height)/2);
        Shell.Activate();
    }
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr handle,int index);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr handle,int index,int value);
    public void ClickThrough(bool enabled) {
        var handle=new WindowInteropHelper(Shell).EnsureHandle();
        int style=GetWindowLong(handle,-20);
        SetWindowLong(handle,-20,enabled?style|0x20:style&~0x20);
    }
    protected override void OnRender(DrawingContext dc)=>DrawAt(dc,ActualWidth,ActualHeight);
    internal void DrawAt(DrawingContext dc,double width,double height) {
        hits.Clear(); D=dc;
        dc.PushTransform(new ScaleTransform(width/W,height/H));
        dc.PushClip(new RectangleGeometry(new Rect(0,0,W,H),17,17));
        Paint?.Invoke();
        dc.Pop();dc.Pop();D=null;
    }
    public static Brush B(int rgb) {
        if(!palette.TryGetValue(rgb,out var b)) {
            b=new SolidColorBrush(Color.FromRgb((byte)(rgb>>16),(byte)(rgb>>8),(byte)rgb)); b.Freeze();palette[rgb]=b;
        }
        return b;
    }
    public static Brush Gradient(int a,int b)=>new LinearGradientBrush(((SolidColorBrush)B(a)).Color,((SolidColorBrush)B(b)).Color,90);
    internal int Palette;
    int Tone(int c) {
        if(Palette==0) return c;
        bool pink=Palette==1;
        switch(c) {
            case 0x301f35: return pink?0x421f3c:0x101e3e;
            case 0x824347: case 0x9b5951: case 0xb86b49: case 0xc88158: case 0xaa604c: return pink?0xd87b95:0x5186a9;
            case 0x51374c: return pink?0x663552:0x2b3962;
            case 0x633641: return pink?0x753856:0x214165;
            case 0xffdfa4: return pink?0xffdfda:0xc6edeb;
            case 0x492c39: return pink?0x592338:0x172e4c;
            case 0x21564f: return pink?0x873152:0x21564f;
            case 0x79413b: return pink?0x79413b:0x2c5063;
            case 0x25454a: return pink?0x57334e:0x1a3854;
            case 0xffefc1: case 0xdb8a57: case 0xeaa46b: case Gold: return pink?0xffb1bd:0x88eddc;
            case Mint: return pink?0xffd28a:0xcbbaff;
            default: return c;
        }
    }
    public void Box(double x,double y,double w,double h,int c,double r=8,double alpha=1) {
        if(alpha<1) D.PushOpacity(alpha);
        D.DrawRoundedRectangle(B(Tone(c)),null,new Rect(x,y,w,h),r,r);
        if(alpha<1) D.Pop();
    }
    public void Dot(double x,double y,double r,int c,double stroke=0) {
        D.DrawEllipse(stroke==0?B(c):null,stroke==0?null:new Pen(B(c),stroke),new Point(x,y),r,r);
    }
    public void Line(double x,double y,double a,double b,int c,double w=1)=>D.DrawLine(new Pen(B(c),w),new Point(x,y),new Point(a,b));
    static Typeface font=new Typeface(new FontFamily("Segoe UI"),FontStyles.Normal,FontWeights.SemiBold,FontStretches.Normal);
    public void Text(string t,double x,double y,double size=15,int c=White,int align=0,double max=0) {
        var f=new FormattedText(t,CultureInfo.CurrentCulture,FlowDirection.LeftToRight,font,size,B(Tone(c)),VisualTreeHelper.GetDpi(this).PixelsPerDip);
        if(max>0) f.MaxTextWidth=max;
        if(align==1) x-=f.Width/2; else if(align==2) x-=f.Width;
        D.DrawText(f,new Point(x,y));
    }
    public void Cell(string text,double left,double y,double width,double size,int color,int align=0) {
        var f=new FormattedText(text,CultureInfo.CurrentCulture,FlowDirection.LeftToRight,font,size,B(Tone(color)),VisualTreeHelper.GetDpi(this).PixelsPerDip);
        if(f.Width>width) f.SetFontSize(Max(11,size*width/f.Width));
        f.MaxLineCount=1;f.MaxTextWidth=width;f.Trimming=TextTrimming.CharacterEllipsis;
        f.TextAlignment=align==2?TextAlignment.Right:align==1?TextAlignment.Center:TextAlignment.Left;
        D.DrawText(f,new Point(left,y));
    }
    public void Hit(double x,double y,double w,double h,Action a)=>hits.Add((new Rect(x,y,w,h),a));
    public void Button(string t,double x,double y,double w,double h,Action a,int c=Blue,double size=14) {
        Box(x,y,w,h,c);Cell(t,x+3,y+h/2-size*.69,w-6,size,c==Mint||c==Gold?Ink:White,1); Hit(x,y,w,h,a);
    }
    public void Fish(int id,double x,double y,double w,bool right=false,bool hidden=false) {
        D.PushTransform(new TranslateTransform(x,y));
        if(right) D.PushTransform(new ScaleTransform(-1,1));
        var img=Sprite(id);var rect=new Rect(-w/2,-w*11/34,w,w*22/34);
        if(hidden) D.DrawRectangle(new ImageBrush(img){Opacity=.21},null,rect);
        else D.DrawImage(img,rect);
        if(right) D.Pop(); D.Pop();
    }
    public void Background(int scene=19,double dim=.32) {
        D.DrawImage(Scenery(scene),new Rect(0,0,W,H)); Box(0,0,W,H,Ink,0,dim);
    }
    public void Bobber(double x,double y,int c) {
        Line(x,y-12,x,y+11,Ink,3); Line(x,y-10,x,y-6,c,2);
        Dot(x,y,9,Ink);Dot(x,y,7,White);
        D.PushClip(new RectangleGeometry(new Rect(x-8,y-8,16,8)));Dot(x,y,7,c);D.Pop();
        Line(x-7,y,x+7,y,Ink,1.5); Dot(x-2,y-4,1.6,White);
    }
}

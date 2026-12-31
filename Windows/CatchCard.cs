using System;
using System.IO;
using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;
using static View;

partial class Deskpond {
    static BitmapSource cardSheet;
    static BitmapSource RenderCard(Catch fish,DateTime? unlocked) {
        var sheet=cardSheet??(cardSheet=Load("Cards.png"));
        var scene=new DrawingVisual();
        RenderOptions.SetBitmapScalingMode(scene,BitmapScalingMode.NearestNeighbor);
        using(var d=scene.RenderOpen()) {
            void Part(int x,int y,int w,int h,int left,int top) {
                var crop=new CroppedBitmap(sheet,new Int32Rect(x,y,w,h));
                d.DrawImage(crop,new Rect(left,top,w*5,h*5));
            }
            void Value(string text,int x,int width) {
                text=text.ToUpperInvariant();
                int step=Math.Min(30,width*5/text.Length);
                int left=x*5-(step*text.Length-5)/2;
                for(int i=0;i<text.Length;i++)
                    d.DrawImage(new CroppedBitmap(sheet,new Int32Rect(6*(text[i]-32),sheet.PixelHeight-8,5,7)),
                        new Rect(left+i*step,1165,step-5,35));
            }
            string Date(DateTime? date)=>date?.ToString("dd MMM yyyy",CultureInfo.InvariantCulture)??"Undated";
            if(fish==null) {
                Part(0,0,216,270,0,0);
                Value(Date(unlocked),157,86);
            } else {
                Part(216,0,216,270,0,0);
                Part(fish.Costume?216:0,270+48*fish.Id,216,48,0,175);
                d.DrawImage(fish.Costume?Outfit(fish.Id):Sprite(fish.Id),new Rect(200,495,680,440));
                Value((fish.MM/10d).ToString("0.0",CultureInfo.InvariantCulture)+" cm",42,60);
                Value(fish.WeightMG>0?Weight(fish.WeightMG).Replace(CultureInfo.CurrentCulture.NumberFormat.NumberDecimalSeparator,"."):"-",104,60);
                Value(Date(fish.Date==default(DateTime)?(DateTime?)null:fish.Date),170,67);
            }
        }
        var bitmap=new RenderTargetBitmap(1080,1350,96,96,PixelFormats.Pbgra32);
        bitmap.Render(scene); bitmap.Freeze();
        return bitmap;
    }

    void ShareCard(Catch fish) {
        var bitmap=RenderCard(fish,s.CatUnlockedAt);
        var stack=new StackPanel {Margin=new Thickness(12)};
        var dialog=new Window {Owner=game.IsVisible?game.Shell:home.Shell,Title="Share catch card",
            WindowStartupLocation=WindowStartupLocation.CenterOwner,Content=stack,Topmost=true,
            SizeToContent=SizeToContent.WidthAndHeight,ResizeMode=ResizeMode.NoResize,Background=B(Ink)};
        stack.Children.Add(new Image {Source=bitmap,Width=304,Height=380});
        var buttons=new StackPanel {Orientation=Orientation.Horizontal,Margin=new Thickness(0,10,0,0)};
        stack.Children.Add(buttons);
        var copy=new Button {Content="Copy image",Width=108,Height=32,IsDefault=true};
        var save=new Button {Content="Save PNG…",Width=106,Margin=new Thickness(6,0,6,0)};
        var cancel=new Button {Content="Cancel",Width=78,IsCancel=true};
        buttons.Children.Add(copy); buttons.Children.Add(save); buttons.Children.Add(cancel);
        copy.Click+=(_,e)=>{
            try {Clipboard.SetImage(bitmap);dialog.Close();}
            catch(System.Runtime.InteropServices.ExternalException) {MessageBox.Show(dialog,"Clipboard busy. Try again or save the PNG.");}
        };
        save.Click+=(_,e)=>{
            var picker=new SaveFileDialog {FileName="Deskpond.png",Filter="PNG image|*.png",DefaultExt=".png"};
            if(picker.ShowDialog(dialog)!=true) return;
            try {
                var png=new PngBitmapEncoder();
                png.Frames.Add(BitmapFrame.Create(bitmap));
                using(var output=picker.OpenFile()) png.Save(output);
                dialog.Close();
            } catch(Exception ex) when(ex is IOException||ex is UnauthorizedAccessException) {
                MessageBox.Show(dialog,"Could not save the card. Try another folder.");
            }
        };
        dialog.ShowDialog();
    }
}

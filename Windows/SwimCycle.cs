using System;
using System.IO;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using static System.Math;

sealed class SwimCycle {
    static readonly byte[] mesh=File.ReadAllBytes(View.Asset("Swim.bin"));
    readonly BitmapSource[] frames=new BitmapSource[40];
    readonly int[] source=new int[204*132];
    readonly int rig;
    public SwimCycle(int id) {
        rig=mesh[id];
        var sprite=new FormatConvertedBitmap(View.Sprite(id),PixelFormats.Pbgra32,null,0);
        sprite.CopyPixels(source,204*4,0);
    }

    static int Offset(int i,int u,int v) {
        int a=mesh[i]*(6-u)+mesh[i+2]*u, b=mesh[i+82]*(6-u)+mesh[i+84]*u;
        return (a*(6-v)+b*v+72)/144-32;
    }

    public BitmapSource Frame(double phase) {
        int index=((int)Round(phase*20/PI)%40+40)%40;
        if(frames[index]!=null) return frames[index];
        var output=new int[240*180];
        int start=Catalog.Fish.Length+(rig*40+index)*41*31*2;
        for(int y=0;y<180;y++) {
            int row=start+y/6*82;
            for(int x=0;x<240;x++) {
                int cell=row+x/6*2;
                int sx=x-18+Offset(cell,x%6,y%6), sy=y-24+Offset(cell+1,x%6,y%6);
                if(sx>=0&&sy>=0&&sx<204&&sy<132) output[y*240+x]=source[sy*204+sx];
            }
        }
        var frame=BitmapSource.Create(240,180,96,96,PixelFormats.Pbgra32,null,output,240*4);
        frame.Freeze();
        return frames[index]=frame;
    }
}

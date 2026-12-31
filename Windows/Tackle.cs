using System;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using static View;

partial class Deskpond {
    void PreviewTank(int id) {
        var v=home;int scene=tab==3?id:s.Scene;
        var area=new Rect(18,106,420,142);
        v.D.PushClip(new RectangleGeometry(area,10,10));
        v.D.DrawImage(Scenery(scene),area);
        var decor=tab==2?s.Decor.Where(i=>i!=id).Concat(new[]{id}):s.Decor.AsEnumerable();
        foreach(int i in decor) {
            var p=s.Place(i,scene);
            double w=p.W*.68;
            v.D.DrawImage(Ornament(i),new Rect(16+p.X*424/560-w/2,106+p.Y*142/258-w,w,w));
        }
        int j=0;
        foreach(int fish in (s.Automatic?s.Collected():s.Lineup.ToArray()).Take(4)) {
            v.Portrait(fish,87+93*j,145+27*(j%2)+3*Math.Sin(now+j),64,s.Dressed.Contains(fish));j++;
        }
        v.D.Pop();
    }
    void ClaimTrophy(int id) {
        var dialog=new Window{Owner=home.Shell,Title=Save.LakeNames[id],Width=338,SizeToContent=SizeToContent.Height,
            WindowStartupLocation=WindowStartupLocation.CenterOwner,ResizeMode=ResizeMode.NoResize,Background=B(Panel)};
        var body=new System.Windows.Controls.StackPanel{Margin=new Thickness(18)};
        var prompt=new System.Windows.Controls.TextBlock{Foreground=B(White),TextWrapping=TextWrapping.Wrap,
            Text="Enter the outfit code shown after your fifth win against "+BossNames[id-3]+"."};
        var input=new System.Windows.Controls.TextBox{FontSize=18,Padding=new Thickness(7),Margin=new Thickness(0,12,0,12)};
        var apply=new System.Windows.Controls.Button{Content="Claim and equip",IsDefault=true,Background=B(Mint),Height=36};
        apply.Click+=(sender,e)=>{
            if(!s.ClaimLook(id,input.Text.Trim())) {
                prompt.Text="That code does not match this outfit and save.";
                input.SelectAll();input.Focus();return;
            }
            s.Write();Sound("pop");dialog.DialogResult=true;
        };
        body.Children.Add(prompt);body.Children.Add(input);body.Children.Add(apply);
        dialog.Content=body;
        dialog.Loaded+=(sender,e)=>input.Focus();
        dialog.ShowDialog();
    }

    int StylePreview() {
        if(tab==4) return detail>=0&&detail<7?detail:s.AnglerLook;
        return detail>=7&&detail<Save.LakeNames.Length?detail:7+s.PierLook;
    }
    int lakePart=2,lakeTrial=-1;
    static readonly string[][] LakeLabels={
        new[]{"Pine lake","Beacon bay","Blossom inlet","Midnight trench"},
        new[]{"Automatic","Clear","Rain","Storm","Fog","Snow","Stars"},
        new[]{"Timber","Bamboo","Shrine","Moonstone"},
        new[]{"Classic","Garden","Reading nook","Lanterns"},
        new[]{"Open water","Sailboat","Fishing boat"}
    };
    static readonly int[] CatchGates={0,10,35,75};
    int LakeValue=>new[]{s.Cove,s.Weather,s.PierLook,s.Furniture,s.Boat}[lakePart];
    bool AllowedPart(int n,int pool)=>lakePart==0?s.Book.Count>=CatchGates[n]:lakePart!=1||n!=6||pool==2;
    void SetPart(int n) {
        if(!AllowedPart(n,Encounter.Pool(DateTime.Now.Hour))) return;
        switch(lakePart) {
            case 0:s.Cove=n;break;
            case 1:s.Weather=n;break;
            case 3:s.Furniture=n;break;
            case 4:s.Boat=n;break;
        }
        s.Write();Sound("pop");
    }
    void LakeOptions() {
        var v=home;
        int pool=Encounter.Pool(DateTime.Now.Hour);
        int n=lakeTrial<0?LakeValue:lakeTrial;
        var names=LakeLabels[lakePart];
        var preview=new Save{Cove=lakePart==0?n:s.Cove,Weather=lakePart==1?n:s.Weather,
            Furniture=lakePart==3?n:s.Furniture,Boat=lakePart==4?n:s.Boat};
        var rect=new Rect(20,153,416,158);
        v.D.PushClip(new RectangleGeometry(rect,8,8));
        v.Lake(now,rect,pool,s.Float,s.AnglerLook,s.PierLook,style:preview);
        v.D.Pop();
        Paper(318,58);
        v.Text(names[n],29,322,17,Coffee);
        bool unlocked=AllowedPart(n,pool),active=LakeValue==n;
        v.Text(unlocked?"Included with your lake":lakePart==0?s.Book.Count+" / "+CatchGates[n]+" catches to unlock":"Available at night from 6 PM",29,346,13,Sepia);
        if(unlocked&&!active) v.Button("Equip",298,330,130,33,()=>SetPart(n),Mint);
        else v.Text(active?"Equipped":"Locked",363,336,15,active?Pine:Sepia,1);
        int cols=names.Length==7?4:names.Length;
        for(int i=0;i<names.Length;i++) {
            int item=i,w=426/cols,x=16+i%cols*w,y=382+i/cols*37;
            v.Button(names[i],x,y,w-4,33,()=>lakeTrial=item,n==i?Gold:LakeValue==i?Mint:Walnut,13);
        }
    }
    void LakeShop() {
        var v=home;
        StyleDoors(58);
        bool clothes=tab==4;
        if(!clothes) {
            string[] names={"Scenery","Weather","Pier","Furniture","Boat"};
            for(int i=0;i<5;i++) {
                int part=i;
                v.Button(names[i],17+85*i,114,82,31,()=>{lakePart=part;lakeTrial=-1;detail=-1;},lakePart==part?Gold:Walnut,13);
            }
            if(lakePart!=2) {LakeOptions();return;}
        }
        int id=StylePreview(),price=Save.LakeCosts[id];
        bool active=s.WearingLake(id),owned=s.HasLake(id),reward=Save.TrophyLook(id)&&!owned;
        var box=clothes?new Rect(20,118,416,176):new Rect(20,153,416,141);
        v.Box(18,box.Y-2,420,box.Height+4,0xc88158,9);
        v.D.PushClip(new RectangleGeometry(box,8,8));
        v.Lake(now,box,Encounter.Pool(DateTime.Now.Hour),s.Float,clothes?id:s.AnglerLook,clothes?s.PierLook:id-7,style:s);
        v.D.Pop();
        Paper(303,64);
        v.Text(Save.LakeNames[id],28,309,17,Coffee);
        bool legacy=reward&&!string.IsNullOrEmpty(s.BossBadges[id-3]);
        string status=reward?BossNames[id-3]+" · "+s.Wins(id-3)+" / 5 wins":owned?"In your collection":
            price>s.Coins?"Need "+(price-s.Coins)+" more coins":"Buy to equip and keep";
        v.Text(status,28,335,13,0x744337);
        if(reward&&!legacy) {
            v.Box(295,317,132,34,Blue);
            v.Text("Boss reward",361,324,14,Soft,1);
        } else if(active||(!owned&&!reward&&price>s.Coins)) {
            v.Box(295,317,132,34,active?Mint:Blue);
            v.Text(active?"Equipped":price+" coins",361,324,14,active?Ink:Soft,1);
        } else {
            v.Button(reward?"Old code":owned?"Equip":"Buy "+price,295,317,132,34,()=>{
                if(reward) {ClaimTrophy(id);return;}
                if(s.EquipLake(id)) {s.Write();Sound("pop");}
            },Gold);
        }
        for(int i=0;i<(clothes?7:4);i++) {
            int choice=clothes?i:7+i,w=clothes?56:101,x=17+i*(clothes?61:107);
            bool worn=s.WearingLake(choice);
            v.Box(x,376,w,78,id==choice?Gold:worn?Mint:0x915447,6);
            v.Box(x+2,378,w-4,74,id==choice?0x754046:Ink,5);
            if(clothes) v.MiniCat(i,x+10,383);
            else v.MiniPier(i,x+8,382,84,42);
            string note=!clothes?Save.LakeNames[choice]:worn?"On":s.HasLake(choice)?"Owned":Save.TrophyLook(choice)?"Boss":Save.LakeCosts[choice].ToString();
            v.Text(note,x+w/2,429,13,worn?Mint:White,1);
            v.Hit(x,376,w,78,()=>detail=choice);
        }
    }

    void BaitShop() {
        var v=home;
        var utc=DateTime.UtcNow;
        int active=s.ActiveBait(utc),current=s.ActiveCurrent;
        v.Text(Save.Currents[current]+"  /  Rare or better",21,107,17);
        v.Text(Save.Odds[current].Skip(2).Sum()+"% base",434,109,15,Gold,2);
        int[] colors={White,0xb16236,Gold,Ink,0xeb545e,0xff9990,Mint,0x1dac94};
        for(int i=0;i<Catalog.Baits.Length;i++) {
            int id=i,y=140+i*67;
            var b=Catalog.Baits[i];
            bool enabled=active<0 && s.Coins>=b.Price;
            DisplayCase(16,y,424,61,i==active?0x154855:Velvet,i==active?Mint:Brass);
            for(int row=0;row<b.Art.Length;row++) for(int col=0;col<b.Art[row].Length;col++) {
                int pixel="wcykrpgm".IndexOf(b.Art[row][col]);
                if(pixel>=0) v.Box(26+4*col,y+10+4*row,4,4,colors[pixel],0);
            }
            var a=Save.Chances(current,i);
            v.Text(b.Name+"  /  "+b.Hours+"h",86,y+5,17,i==active?Mint:White);
            v.Text(a.Skip(2).Sum()+"%   ·   Epic "+a[3]+"%   ·   Legendary "+a[4]+"%",86,y+32,13,Honey);
            string title=i==active?"Active":active>=0?b.Price+" coins":"Buy "+b.Price;
            v.Button(title,327,y+12,102,36,()=>{if(enabled&&s.BuyBait(id,DateTime.UtcNow))s.Write();},enabled?Gold:i==active?Mint:Walnut);
        }
        v.Text(active<0?"Starts on purchase. One bait at a time.":Catalog.Baits[active].Name+" active  /  "+s.BaitTime(utc)+" left",20,410,15,active<0?Gold:Mint);
        v.Text("Regular ripples only. Runs while closed.",20,436,14,Honey);
    }
    void Tackle() {
        if(tab==4||tab==5) {LakeShop();return;}
        var titles=new[]{"Rods","Floats","Decor","Scenes",s.ActiveBait(DateTime.UtcNow)<0?"Bait":"Bait •","Style"};
        for(int i=0;i<6;i++) {
            int n=i==4?6:i==5?4:i;
            home.Button(titles[i],16+i*71,62,66,33,()=>{tab=n;row=0;detail=-1;},tab==n?Mint:TabWood,13);
        }
        if(tab==6) {BaitShop();return;}
        int[] ids=new[]{new[]{0,1,2,6,7,8,9,10},new[]{3,4,5},Enumerable.Range(11,8).ToArray(),new[]{19,20,21,22}}[tab];
        var v=home;
        int id=ids.Contains(detail)?detail:ids.FirstOrDefault(s.Equipped);
        if(!ids.Contains(id)) id=ids[0];
        var item=Catalog.Items[id];
        bool owns=s.Has(id),active=s.Equipped(id),buyable=s.Coins>=item.Price;
        DisplayCase(16,104,424,208,Velvet,Brass);
        if(tab>=2) {
            PreviewTank(id);
            int index=Array.IndexOf(ids,id);
            v.Button("‹",24,155,32,40,()=>detail=ids[(index+ids.Length-1)%ids.Length],Walnut,22);
            v.Button("›",399,155,32,40,()=>detail=ids[(index+1)%ids.Length],Walnut,22);
        } else {
            DisplayCase(28,117,123,123,0x49344a,Walnut);
            v.GearIcon(id,now,new Rect(32,120,113,113));
            v.Text(item.Name,165,126,21,Gold);
            v.Text(item.Detail,165,161,15,White,0,258);
        }
        Paper(249,64);
        v.Text(tab>=2?item.Name:owns?"In your collection":item.Price+" coins",29,254,16,Coffee);
        string status=active?"Equipped":owns?"Owned":buyable?"Buy to equip and keep":"Need "+(item.Price-s.Coins)+" more coins";
        v.Text(status,29,279,13,active?Pine:Sepia);
        string action=active?tab==2?"Remove":"In use":owns?"Equip":"Buy for "+item.Price;
        v.Button(action,306,260,122,39,()=>{if((!active||tab==2)&&s.Equip(id)) {detail=id;s.Write();}},active||(!owns&&!buyable)?Walnut:Gold);
        int w=426/ids.Length;
        for(int i=0;i<ids.Length;i++) {
            int x=16+i*w,n=ids[i];
            DisplayCase(x,322,w-3,78,id==n?0x754046:Velvet,id==n?Gold:s.Equipped(n)?Mint:0x915447);
            if(tab<=1) v.GearIcon(n,now,new Rect(x+(w-50)/2,324,48,48));
            else if(tab==2) v.D.DrawImage(Ornament(n),new Rect(x+(w-49)/2,326,46,46));
            else v.D.DrawImage(Scenery(n),new Rect(x+5,329,w-13,41));
            var name=Catalog.Items[n].Name;
            if(ids.Length==8&&name.Length>8) name=name.Split(' ').Last();
            v.Text(name,x+(w-3)/2,377,ids.Length==8?10:12,id==n?Gold:s.Equipped(n)?Mint:White,1);
            if(s.Equipped(n)) v.Dot(x+7,331,3,Mint);
            v.Hit(x,322,w-3,78,()=>detail=n);
        }
        if(tab>=2) {
            v.Button("View aquarium",16,416,205,39,()=>{Close();if(!tank.IsVisible) ToggleTank();},Walnut);
            v.Button("Arrange decor",231,416,209,39,()=>{
                Close();if(!tank.IsVisible) ToggleTank();Interact(true);arrange=true;editing=id;
            },Mint);
        } else v.Text(tab==0?"Select a rod to preview its perk.":"Floats change the look of your bobber.",228,426,14,Honey,1);
    }
}

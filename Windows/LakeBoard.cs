using System;
using System.Linq;
using System.Windows;
using System.IO;
using Microsoft.Win32;
using static View;
using static System.Math;

partial class Deskpond {
    bool allRecords;
    int order,tankPage;
    const string RunKey=@"Software\Microsoft\Windows\CurrentVersion\Run",LoginTitle="Deskpond";
    string LoginCommand=>"\""+System.Windows.Forms.Application.ExecutablePath+"\"";
    bool AtLogin() {
        if(testing) return false;
        using(var key=Registry.CurrentUser.OpenSubKey(RunKey)) return key?.GetValue(LoginTitle) as string==LoginCommand;
    }
    void ToggleLogin() {
        if(testing) return;
        try {
            using(var key=Registry.CurrentUser.CreateSubKey(RunKey)) {
                if(AtLogin()) key.DeleteValue(LoginTitle,false);
                else key.SetValue(LoginTitle,LoginCommand);
            }
        } catch(Exception e) when(e is UnauthorizedAccessException||e is System.Security.SecurityException||e is IOException) {
            MessageBox.Show(home.Shell,"Windows could not change this startup setting.","Deskpond");
        }
    }
    void DrawCurrents() {
        var v=home;
        v.Text("Choose a current",20,59,22);
        int bait=s.ActiveBait(DateTime.UtcNow);
        v.Text(bait<0?"Faster water raises the odds of a rare bite.":"Odds include your "+Catalog.Baits[bait].Name+" boost.",20,93,15,Soft);
        for(int i=0;i<3;i++) {
            int n=i,y=127+i*106;
            bool active=s.ActiveCurrent==i,open=s.Unlocked(i);
            v.Box(16,y,424,98,active?0x154855:Ink);
            v.Text(Save.Currents[i],28,y+7,18,active?Mint:White);
            v.Text(i==0?"Base speed and targets":"+"+5*i+"% speed    +"+15*i+" pts needed",105,y+11,13,Soft);
            if(open) v.Button(active?"Active":"Select",339,y+6,89,31,()=>{s.Current=n;s.Write();},active?Mint:Blue);
            else {
                v.Text("Rank "+Save.Gates[i],427,y+4,13,Gold,2);
                v.Text("or "+Save.Totals[i]+" catches",427,y+21,12,Gold,2);
            }
            var chances=Save.Chances(i,bait);
            for(int j=0;j<5;j++) {
                int x=63+j*82;
                v.Text(Encounter.Tiers[j],x,y+45,13,Grades[j],1);
                v.Text(chances[j]+"%",x,y+64,16,White,1);
            }
        }
        v.Text("Rank "+s.Rank+"   •   "+s.Book.Count+" catches    /    Unlock with either milestone",228,446,13,Soft,1);
    }
    void Collection() {
        var v=home;
        if(detail>=0) {History();return;}
        for(int i=0;i<3;i++) {
            int n=i;
            v.Button(pools[i],16+i*106,62,101,33,()=>{tab=n;row=0;detail=-1;},tab==i?Mint:TabWood,13);
        }
        v.Button("Bosses ›",334,62,106,33,OpenJournal,Gold,13);
        Paper(103,309);
        v.Box(26,133,403,2,0xd39461,0);
        v.Text(new[]{"5 AM to noon","Noon to 6 PM","6 PM to 5 AM"}[tab],28,108,14,Coffee);
        v.Text(s.Collected().Length+" found   /   "+s.Outfits.Count+" outfits",428,109,13,Pine,2);
        var group=global::Fish.InPool(tab);
        for(int grade=0;grade<5;grade++) {
            var ids=group.Where(n=>Catalog.Fish[n].Tier==grade).ToArray();
            int step=337/ids.Length, y=141+grade*54;
            for(int j=0;j<=grade;j++) Jewel(56+11*j-grade*11/2,y+13,Grades[grade]);
            v.Text(Encounter.Tiers[grade],56,y+23,13,Coffee,1);
            if(grade<4) v.Box(25,y+50,404,1,0xe0a972,0);
            for(int slot=0;slot<ids.Length;slot++) {
                int id=ids[slot],x=94+slot*step;
                int count=s.Book.Count(c=>c.Id==id);
                bool seen=count>0;
                DisplayCase(x,y,step-4,48,seen?0x49344a:Velvet,seen?0x935245:0xc48b62);
                v.Portrait(id,x+(step-4)/2,y+22,step-6,s.Dressed.Contains(id),!seen);
                if(seen) v.Text(s.Outfits.Contains(id)?"×"+count:count+"/"+Catalog.CostumeGoals[grade],x+step-8,y+33,10,White,2);
                if(s.Outfits.Contains(id)) v.Dot(x+6,y+6,3,Gold);
                if(seen) v.Hit(x,y,step-4,49,()=>{detail=id;row=0;});
            }
        }
        if(s.CollectedCat) {
            v.Button(s.ShowCat?"Fishing cat on":"Fishing cat off",16,421,136,35,()=>{s.ShowCat=!s.ShowCat;s.Write();},s.ShowCat?Mint:Walnut,13);
            v.Button("Cat card",159,421,80,35,()=>ShareCard(null),Gold,13);
            v.Text("1/1   Fishing cat",436,428,14,Gold,2);
        }
        else {
            v.MiniCat(0,25,417);
            v.Text("Fishing cat",76,428,15,Gold);
            v.Text("1 in 1,000 per catch",427,429,14,Honey,2);
        }
    }
    static int SizeMedal(Fish f,int mm) {
        int x=(mm-f.MinMM)*100,span=f.MaxMM-f.MinMM;
        return x>=span*95?3:x>=span*80?2:x>=span*50?1:0;
    }
    void History() {
        var v=home;int id=detail,tier=Catalog.Fish[id].Tier;
        var f=Catalog.Fish[id];
        var list=s.Book.Where(c=>c.Id==id).Reverse().ToList();
        bool has=s.Outfits.Contains(id),wear=s.Dressed.Contains(id);
        v.Button("‹ Journal",16,61,100,33,()=>{detail=-1;row=0;},Walnut);
        if(has) v.Button(wear?"Wear original":"Wear costume",132,61,137,33,()=>{
            if(!s.Dressed.Remove(id)) s.Dressed.Add(id);s.Write();
        },wear?Walnut:Mint);
        int medal=SizeMedal(f,list.Max(c=>c.MM));
        v.Text(new[]{"Bronze","Silver","Gold","Platinum"}[medal],280,69,13,new[]{0xf1a571,0xd8e6ee,Gold,Mint}[medal]);
        v.Text(Encounter.Tiers[tier],436,68,15,Grades[tier],2);
        DisplayCase(16,104,132,108,Velvet,Brass);
        v.Portrait(id,81,154,120,wear);v.Cell(f.Name,158,105,273,18,White);
        v.Text(list.Count+" caught    •    Best "+Length(list.Max(c=>c.MM)),158,132,14,Honey);
        int goal=Catalog.CostumeGoals[tier];
        v.Text(has?"1/1    "+PrivateArt.Outfits[id]:"Outfit   "+list.Count+"/"+goal+" catches",158,154,13,has?Gold:Honey);
        if(!has) {
            v.Box(322,161,96,5,Walnut,0);
            v.Box(322,161,96*list.Count/goal,5,Gold,0);
        }
        bool inTank=!s.Automatic&&s.Lineup.Contains(id);
        v.Button(inTank?"Remove from tank":!s.Automatic&&s.Lineup.Count>=6?"Tank full   /   Choose fish":"Add to tank",158,180,269,31,()=>{
            if(!inTank&&!s.Automatic&&s.Lineup.Count==6) Open(7);
            else {s.Pick(id);tankPage=0;s.Write();}
        },Walnut);
        DisplayCase(16,219,424,51,0x25454a,Brass);
        v.Text(f.Fact,28,224,14,White,0,398);
        Paper(275,139);
        for(int i=0;i<4 && i+row*4<list.Count;i++) {
            var c=list[i+row*4];int y=277+i*33;
            if(i>0) v.Box(26,y,404,1,0xe0a972,0);
            v.Cell(c.Date.ToString("dd MMM yyyy",System.Globalization.CultureInfo.InvariantCulture),28,y+6,85,13,Coffee);
            v.Cell(c.Date.ToString("h:mm tt",System.Globalization.CultureInfo.InvariantCulture),118,y+6,73,13,Coffee,2);
            if(c.Costume) v.Text("1/1",200,y+6,13,Sepia);
            v.Cell(Length(c.MM),220,y+6,68,12,Coffee,2);
            v.Cell(c.WeightMG>0?Weight(c.WeightMG):"-",292,y+6,74,12,Pine,2);
            v.Button("Share",374,y+3,55,25,()=>ShareCard(c),Walnut,12);
        }
        Pages((list.Count+3)/4);
    }
    void PersonalRecords() {
        var v=home;
        v.Button("Today",16,105,103,31,()=>{allRecords=false;row=0;},!allRecords?Gold:Blue);
        v.Button("All time",125,105,107,31,()=>{allRecords=true;row=0;},allRecords?Gold:Blue);
        var rows=s.Records(allRecords?(DateTime?)null:DateTime.Now,order);
        int rare=rows.Where(o=>Catalog.Fish[o.Id].Tier>=2).Sum(o=>o.Count);
        v.Cell(rows.Sum(o=>o.Count)+" caught   /   "+rare+" Rare or better",236,112,200,13,Mint,2);
        for(int i=0;i<3;i++) {
            int n=i;v.Button(new[]{"Most caught","Longest","Heaviest"}[i],16+143*i,146,138,33,()=>{order=n;row=0;},order==i?Mint:Blue);
        }
        int pages=Max(1,(rows.Length+3)/4);row=Min(row,pages-1);
        if(rows.Length==0) v.Text("Land a fish to start your records.",228,278,16,Soft,1);
        int y=189;
        foreach(var item in rows.Skip(row*4).Take(4)) {
            int id=item.Id;
            v.Box(16,y,424,53,Ink);v.Portrait(id,55,y+26,68,s.Dressed.Contains(id));
            v.Text(Catalog.Fish[id].Name,100,y+4,15,Grades[Catalog.Fish[id].Tier]);
            v.Cell("×"+item.Count,100,y+26,68,14,Honey);
            v.Cell(Length(item.Length),170,y+26,91,14,White,2);
            v.Cell(item.MG>0?Weight(item.MG):"Unweighed",265,y+26,133,14,Mint,2);
            v.Text("›",420,y+9,20,Soft,1);
            v.Hit(16,y,424,53,()=>{Open(1);tab=Catalog.Fish[id].Pool;detail=id;});
            y+=57;
        }
        Pages(pages);
    }
    void LineupPage() {
        var v=home;var all=s.Collected();
        v.Text("Choose fish",20,56,21);
        v.Text(s.Automatic?"Automatic":s.Lineup.Count+" / 6 chosen",434,61,15,Mint,2);
        void Pick(int id) {s.Pick(id);tankPage=0;s.Write();}
        for(int i=0;i<6;i++) {
            int x=17+i*71;v.Box(x,96,65,50,Ink);
            if(!s.Automatic&&i<s.Lineup.Count) {
                int id=s.Lineup[i];v.Portrait(id,x+32,121,62,s.Dressed.Contains(id));
                v.Hit(x,96,65,50,()=>Pick(id));
            } else v.Text("+",x+32,105,18,Soft,1);
        }
        v.Text(all.Length==0?"Catch your first fish to get started.":!s.Automatic&&s.Lineup.Count==6?"Remove a fish above to make room.":"Choose up to six. Auto shows all catches in groups of six.",19,154,14,Soft);
        int j=0;
        foreach(int id in all.Skip(9*row).Take(9)) {
            int x=17+j%3*142,y=186+j/3*74;j++;
            bool chosen=!s.Automatic&&s.Lineup.Contains(id);
            v.Box(x,y,137,69,chosen?0x175455:Ink);v.Portrait(id,x+68,y+24,71,s.Dressed.Contains(id));
            v.Text(Catalog.Fish[id].Name,x+68,y+46,Catalog.Fish[id].Name.Length>17?10:12,chosen?Mint:White,1);
            v.Hit(x,y,137,69,()=>Pick(id));
        }
        int pages=Max(1,(all.Length+8)/9);
        v.Button("Auto",16,420,77,36,()=>{s.SetStock(true);tankPage=0;s.Write();},s.Automatic?Gold:Blue);
        v.Button("‹",101,420,40,36,()=>row=(row+pages-1)%pages);
        v.Text((row+1)+" / "+pages,182,429,14,White,1);
        v.Button("›",218,420,40,36,()=>row=(row+1)%pages);
        v.Button(tank.IsVisible?"Hide tank":"Show tank",266,420,173,36,()=>{ToggleTank();home.Shell.Activate();},Mint);
    }
    void RoundSummary(bool win) {
        var v=game;
        v.Portrait(r.Id,76,80,119,win&&s.Dressed.Contains(r.Id));
        v.Text(win?Catalog.Fish[r.Id].Name:"Got away",146,42,18,win?Gold:White);
        string info=r.Practice?"Practice":win?Length(r.MM)+"    "+Weight(r.WeightMG):r.Goal+" points needed";
        if(win&&!r.Practice&&!s.Outfits.Contains(r.Id))
            info+="    Outfit "+s.Book.Count(c=>c.Id==r.Id)+"/"+Catalog.CostumeGoals[r.Tier];
        v.Cell(info,146,68,242,14,Mint);
        v.Text(earned>0?"Fish +"+r.BaseCoins+"   Score +"+r.Bonus+(r.RankPay>0?"   Rank +"+r.RankPay:""):"Try another round",146,90,13,White);
        v.Box(12,119,384,27,Ink);
        v.Text(r.Score==500?"Perfect 500!":r.Score+" / 500",22,122,14,Gold);
        v.Text(r.NewBest?"New best!":"Best "+r.Best,204,122,14,Mint,1);
        v.Text(earned>0?"+"+earned+" coins":Encounter.Games[r.Mode],385,122,14,White,2);
        v.Hit(12,119,384,27,()=>{Open(3);tab=r.Practice?1:0;});
        string note=r.NewOutfit?"1/1   "+PrivateArt.Outfits[r.Id]+(r.NewCat?"   +   Fishing cat":""):r.NewCat?"Fishing cat unlocked!":win?Catalog.Fish[r.Id].Fact:"";
        if(note!="") v.Text(note,16,148,r.NewOutfit||r.NewCat?13:11,r.NewOutfit||r.NewCat?Gold:Soft,0,374);
        v.Button(r.Practice?"Replay":"Journal",13,179,122,26,()=>{if(r.Practice)Start(r.Mode,r.Tier);else{Open(1);tab=Catalog.Fish[r.Id].Pool;if(win)detail=r.Id;}},Blue,13);
        if(win&&!r.Practice&&s.Book.Count>0) v.Button(r.NewCat?"Cat card":"Share",143,179,122,26,()=>ShareCard(r.NewCat?null:s.Book.Last()),Blue,13);
        else v.Button(r.Practice?"Next game":"Scores",143,179,122,26,()=>{if(r.Practice)Start((r.Mode+1)%4,r.Tier);else Open(3);},Blue,13);
        v.Button("Done",273,179,122,26,Close,Mint,13);
    }
}

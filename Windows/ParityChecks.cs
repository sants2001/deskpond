using System;
using System.Linq;
using System.IO;
using System.Threading.Tasks;
using System.Windows.Threading;
using Microsoft.Web.WebView2.Core;
using static View;

partial class Deskpond {
    void CheckBossWindows() {
        var frame=new DispatcherFrame();
        Exception failure=null;
        home.Dispatcher.BeginInvoke(new Action(async ()=>{
            try {await ExerciseBossWindows();}
            catch(Exception ex) {failure=ex;}
            finally {frame.Continue=false;}
        }));
        Dispatcher.PushFrame(frame);
        if(failure!=null) throw new InvalidOperationException("In-game boss failed",failure);
    }
    async Task ExerciseBossWindows() {
        var original=s;
        string path=Save.FileName;
        Save.FileName=Path.Combine(Path.GetDirectoryName(path),"boss-check.xml");
        try {
            s=new Save{RadioOn=true,RadioTrack=4};
            var legacy=new Save();
            legacy.LakePurchases.Add(4);
            Require(legacy.Wins(1)==5&&!legacy.RecordBoss(1,1),"Prior browser rewards preserved");
            for(int tide=0;tide<3;tide++) {
                s.BossWins[tide]=4;
                var window=await ShowBoss(tide);
                var web=window.Browser;
                Require(Theme()==null&&!CanInstall&&FocusBoss(),"Boss owns music and prevents update "+tide);
                Start(2,0);
                Require(!game.IsVisible&&bossWindow==window,"No competing game "+tide);
                for(int j=0;j<100&&await web.ExecuteScriptAsync("!!bank && !!themeBuffer")!="true";j++) await Task.Delay(40);
                Require(await web.ExecuteScriptAsync("bank?.duration>36.56 && !!themeBuffer")=="true","WebView decoded boss track and effects "+tide);
                Require(await web.ExecuteScriptAsync("!!windowsHost && paired && id==="+tide+" && chapter===4 && !!document.querySelector('#live #pond') && !!document.querySelector('#play .choice')")=="true","Native stacked boss scene "+tide);
                using(var image=File.Create("BossWindow"+tide+".png"))
                    await web.CoreWebView2.CapturePreviewAsync(CoreWebView2CapturePreviewImageFormat.Png,image);
                if(tide==2) {
                    Require(await web.ExecuteScriptAsync("(()=>{begin();move(0);prepareGuard();render(0);return intent===4&&plans.length===7&&document.querySelectorAll('#lane .target').length===2})()")=="true","Twin thunder has two guard zones");
                    using(var image=File.Create("DragonGuard.png"))
                        await web.CoreWebView2.CapturePreviewAsync(CoreWebView2CapturePreviewImageFormat.Png,image);
                    await web.ExecuteScriptAsync("select(2)");
                }
                await web.ExecuteScriptAsync("chrome.webview.postMessage('win:3');chrome.webview.postMessage('win:6');chrome.webview.postMessage('win:5x')");
                await Task.Delay(80);
                Require(s.Wins(tide)==4,"Rejected invalid messages "+tide);
                await web.ExecuteScriptAsync("recordVictory();chrome.webview.postMessage('win:5')");
                for(int n=0;n<60&&!s.Resident(tide);n++) await Task.Delay(25);
                s=Save.Load();
                Require(s.Resident(tide)&&s.Wins(tide)==5&&s.LakePurchases.Count(i=>i==tide+3)==1&&s.AnglerLook==0,"Fifth win persists and unlocks exactly once "+tide);
                if(tide==1) {
                    await web.ExecuteScriptAsync("document.querySelector('#play .action').click()");
                    window.Close();
                    await Task.Delay(180);
                    Require(window.IsVisible&&await web.ExecuteScriptAsync("exitFight.open")=="true","Close requests confirmation");
                    await web.ExecuteScriptAsync("stay()");
                    Require(await web.ExecuteScriptAsync("!exitFight.open")=="true","Keep playing");
                }
                await web.ExecuteScriptAsync(tide==1?"requestExit();document.querySelector('#exitFight button:last-child').click()":"closeBoss()");
                for(int n=0;n<60&&bossWindow!=null;n++) await Task.Delay(25);
                Require(bossWindow==null&&Theme()=="RadioPetals","Closing boss restores FM "+tide);
            }
            Require(s.BossTimes.Count(n=>n>0)==3,"Only timestamp new boss wins");
            var book=await ShowBoss(2,true);
            var journal=book.Browser;
            for(int j=0;j<80&&await journal.ExecuteScriptAsync("!!document.querySelector('.story')")!="true";j++) await Task.Delay(50);
            Require(await journal.ExecuteScriptAsync("wins(2)===5 && tide===2 && date(2,0)==='Earlier win' && date(2,4)!=='Earlier win'")=="true","Journal reads real wins, preserves undated history");
            Require(Theme()=="RadioPetals","Keep radio while reading");
            using(var image=File.Create("JournalBoss.png"))
                await journal.CoreWebView2.CapturePreviewAsync(CoreWebView2CapturePreviewImageFormat.Png,image);
            await journal.ExecuteScriptAsync("document.querySelector('nav [data-view=\"1\"]').click()");
            Require(await journal.ExecuteScriptAsync("document.querySelectorAll('.stand').length===15")=="true","All trophies");
            await journal.ExecuteScriptAsync("requestExit()");
            for(int n=0;n<60&&bossWindow!=null;n++) await Task.Delay(25);
            Require(bossWindow==null,"Close boss journal");
            s=new Save{RadioOn=true,RadioPaused=true};
            var early=await ShowBoss(0);
            await early.Browser.ExecuteScriptAsync("recordVictory();chrome.webview.postMessage('win:2')");
            for(int n=0;n<60&&s.Wins(0)==0;n++) await Task.Delay(25);
            early.Close();
            for(int n=0;n<60&&bossWindow!=null;n++) await Task.Delay(25);
            Require(bossWindow==null&&Save.Load().Wins(0)==1&&Theme()==null&&s.RadioPaused,"One win per encounter and manual pause retained");
        } finally {
            bossWindow?.Finish();
            s=original;
            Save.FileName=path;
        }
    }

    static void CheckLakeShop() {
        var original=File.ReadAllText(Save.FileName);
        try {
            var buyer=new Save{Coins=90};
            Require(buyer.AnglerLook==0&&buyer.PierLook==0&&!buyer.EquipLake(8),"Timber and straw defaults, no overdraft");
            Require(buyer.EquipLake(1)&&buyer.Coins==0&&!buyer.EquipLake(1),"Charge for raincoat once");
            Require(buyer.EquipLake(0)&&buyer.EquipLake(1)&&buyer.Coins==0,"Free outfit swaps");
            buyer.Coins=1000;
            Require(!buyer.EquipLake(-1)&&!buyer.EquipLake(11)&&!buyer.EquipLake(4),"Invalid and boss purchases rejected");
            buyer.BossBadges[1]=Guid.NewGuid().ToString("N");
            buyer.Write();buyer=Save.Load();
            var code=buyer.BossBadges[1].Substring(0,10).ToUpperInvariant();
            Require(!buyer.ClaimLook(3,code)&&!buyer.ClaimLook(4,"bad")&&buyer.ClaimLook(4,code)&&
                !buyer.ClaimLook(4,code)&&buyer.AnglerLook==4&&buyer.Coins==1000,"Capture reward is boss-specific and free");
            Require(buyer.EquipLake(9)&&buyer.Coins==780&&buyer.PierLook==2&&buyer.AnglerLook==4,"Independent pier purchase");
            buyer.Write();buyer=Save.Load();
            Require(buyer.AnglerLook==4&&buyer.PierLook==2&&buyer.EquipLake(7)&&buyer.EquipLake(9)&&buyer.EquipLake(1)&&buyer.EquipLake(4)
                &&buyer.Outfits.Count==0&&!buyer.CollectedCat&&buyer.Coins==780,"Lake purchases survive restart without granting collectibles");
        } finally {File.WriteAllText(Save.FileName,original);}
    }

    void CheckParity() {
        var original=File.ReadAllText(Save.FileName);
        File.WriteAllText(Save.FileName,"<Save><SavedWith>1.14.0</SavedWith><Coins>740</Coins><Rank>4</Rank><Book><Catch><Id>2</Id><MM>95</MM></Catch></Book><Lineup><int>2</int></Lineup></Save>");
        var old=Save.Load();
        Require(old.Coins==740&&old.Rank==4&&old.Lineup.Single()==2&&old.Outfits.Count==0&&old.Records(null,2).Single().MG==0&&!old.Automatic,"Older private saves retain coins and chosen fish without invented weights");
        File.WriteAllText(Save.FileName,original);
        Require(old.AnglerLook==0&&old.PierLook==0&&old.LakePurchases.Count==0,"Legacy lake defaults");
        CheckLakeShop();
        var save=new Save();
        var utc=DateTime.UtcNow;
        Require(old.ActiveBait(utc)==-1,"No bait on older saves");
        for(int i=0;i<Catalog.Baits.Length;i++) {
            var player=new Save();
            var b=Catalog.Baits[i];
            Require(!player.BuyBait(i,utc),"No free bait");
            player.Coins=1000;
            Require(player.BuyBait(i,utc)&&!player.BuyBait(i,utc)&&player.Coins==1000-b.Price,"No stacking or double charge");
            var end=utc.AddHours(b.Hours);
            Require(player.ActiveBait(end.AddSeconds(-1))==i&&player.ActiveBait(end)==-1,"Bait expires on time");
            for(int c=0;c<3;c++) {
                var distribution=Enumerable.Range(0,1000).GroupBy(n=>Save.RollTier(c,n,i)).Select(g=>g.Count());
                Require(distribution.SequenceEqual(Save.Chances(c,i).Select(n=>n*10)),"Bait distribution");
            }
        }

        var gauge=new Fish("Sample",1,11,"",0,0);
        Require(new[]{59,60,89,90,104,105}.Select(mm=>SizeMedal(gauge,mm)).SequenceEqual(new[]{0,1,1,2,2,3}),"Match size medal boundaries");
        Require(!save.Unlocked(1)&&!save.Unlocked(2),"Calm default");
        for(int c=0;c<3;c++) {
            var weights=Enumerable.Range(0,1000).GroupBy(i=>Save.RollTier(c,i)).Select(g=>g.Count());
            Require(weights.SequenceEqual(Save.Odds[c].Select(n=>n*10)),"Current "+c+" distribution");
            save.Current=c;save.Rank=Save.Gates[c];
            for(int m=0;m<4;m++) for(int k=0;k<5;k++) {
                var e=new Encounter(save,m,k);
                if(e.Goal!=(m==2&&k==4?400:new[]{250,325,365,395,425}[k])+15*c) throw new Exception("Wrong target");
                if(m==1) {
                    for(int j=0;j<110;j++) {e.Tap(e.Target);if(e.Tick(.05))break;}
                } else {
                    if(m==2) e.Tap(e.Target);
                    for(int j=0;j<5;j++) {e.Age=m==2?.1:e.Beat;e.Tap(e.Target);e.Tick(.6);}
                }
                if(e.Score!=500||save.Finish(e)!=0) throw new Exception("Practice scoring");
            }
        }
        Require(save.Book.Count==0&&save.Outfits.Count==0&&!save.CollectedCat&&save.Coins==0,"60 perfect rounds, no practice rewards");
        save.Rank=1;
        for(int i=0;i<75;i++) {
            save.Book.Add(new Catch{Id=2,MM=102,Date=DateTime.Today.AddDays(-1)});
            if(save.Unlocked(1)!=(i>=19)||save.Unlocked(2)!=(i>=74)) throw new Exception("Catch gates");
        }
        save.Book.Add(new Catch{Id=2,MM=80,WeightMG=12000,Date=DateTime.Today});
        save.Book.Add(new Catch{Id=2,MM=90,WeightMG=11000,Date=DateTime.Today});
        var record=save.Records(DateTime.Today,2).Single();
        Require(record.Count==2&&record.Length==90&&record.MG==12000&&save.Records(null,0)[0].Length==102,"Local days and independent weight and length records");
        Require(Save.Mass(28,Catalog.Fish[28].MaxMM,1)==42000000000L,"64-bit species weights");
        save.RestoreOutfits();
        save.RestoreOutfits();
        Require(save.Outfits.SequenceEqual(new[]{2}) && save.Dressed.Count==0 && save.Book.Count==77,"Old catches restore one outfit without changing appearance");
        save=new Save();
        int speciesCount=Catalog.Fish.Length;
        Require(PrivateArt.Outfits.Distinct().Count()==speciesCount&&PrivateArt.Grams.Length==speciesCount&&
            Catalog.CostumeGoals.SequenceEqual(new[]{25,18,12,6,3}),"Named outfits, all weight scales and species goals");
        save.SetStock(true);
        for(int i=0;i<speciesCount;i++) {
            var f=Catalog.Fish[i];
            var e=new Encounter(save,0){Id=i,Tier=f.Tier,MM=f.MaxMM};
            int outfitTarget=Catalog.CostumeGoals[f.Tier];
            for(int n=1;n<outfitTarget;n++) {
                save.Land(e,limit=>{if(limit!=1000)throw new Exception("Unexpected draw");return 1;});
                if(e.NewOutfit||e.NewCat||save.Outfits.Contains(i)) throw new Exception("Early collectible "+i);
            }
            save.Land(e,limit=>{if(i!=0||limit!=1000)throw new Exception("Cat rerolled");return 0;});
            if(!e.NewOutfit||e.NewCat!=(i==0)||Outfit(i).PixelWidth!=204) throw new Exception("Collectible "+i);
        }
        save.Dressed.Remove(2);save.ShowCat=false;
        var again=new Encounter(save,0){Id=2,Tier=Catalog.Fish[2].Tier,MM=91,Score=500};save.Finish(again);
        Require(!again.NewOutfit&&!again.NewCat&&!save.Dressed.Contains(2)&&!save.ShowCat&&save.CollectedCat,"Independent cat and wearable toggles survive duplicate wins");
        save.Write();s=Save.Load();
        Require(old.CatUnlockedAt==null&&s.CatUnlockedAt==s.Book.First(c=>c.Costume).Date,"Cat date and older saves");
        Require(RenderCard(null,s.CatUnlockedAt).PixelWidth==1080&&RenderCard(s.Book.First(c=>c.Costume),null).PixelHeight==1350,"Share card dimensions");
        Require(s.Outfits.Count==speciesCount&&s.Dressed.Count==speciesCount-1&&s.Automatic&&!s.ShowCat&&s.Book.Last().WeightMG>0,"Playtest save round trip");
        foreach(bool suit in new[]{false,true}) {
            var ids=suit?PrivateArt.PixelIds.Union(PrivateArt.Scenes):PrivateArt.PixelIds;
            foreach(int id in ids.Concat(Enumerable.Range(AtlasCount,speciesCount-AtlasCount))) {
                var cycle=new SwimCycle(id,suit);
                for(int i=0;i<40;i++) {
                    var pose=cycle.Frame(i*Math.PI/20);
                    if(!cycle.Crisp||pose.PixelWidth!=(id>=AtlasCount?240:160)||pose.PixelHeight!=(id>=AtlasCount?180:120)) throw new Exception("Missing pose "+id+" frame "+i);
                }
            }
        }
        Require(PrivateArt.PixelIds.Length==13&&!new SwimCycle(14).Crisp,"Pixel poses, costume scenes and unchanged base eel rig");
        s.ShowCat=true;s.Dressed.Add(2);s.Rank=10;s.Current=2;
        Require(ScaleFor(new System.Windows.Rect(0,0,3840,2080),0)==2&&
                ScaleFor(new System.Windows.Rect(0,0,2560,1390),0)==1.5&&
                ScaleFor(new System.Windows.Rect(0,0,1920,1040),0)==1.25&&
                ScaleFor(new System.Windows.Rect(0,0,1280,690),250)*530<=666.01,"Automatic size and small-screen bounds");
        Open();
        foreach(int percent in new[]{125,150,200}) {
            ApplySize(percent,new System.Windows.Rect(0,0,3840,2080));
            Capture(home,"Display"+percent,true);
            var middle=home.LocalPoint(new System.Windows.Point(home.ActualWidth/2,home.ActualHeight/2));
            Require(Math.Abs(middle.X-228)<.01&&Math.Abs(middle.Y-265)<.01,"Pointer scales with display "+percent);
            Require(Math.Abs(home.ActualWidth-456*percent/100.0)<1&&Math.Abs(game.Shell.Width-408*percent/100.0)<1,"Window layout "+percent);
        }
        ApplySize(100);
        var frameSave=new Save{Coins=220};
        Require(!frameSave.WearFrame(3)&&frameSave.Coins==220&&frameSave.LakeFrame==0,"Frames require sufficient coins");
        Require(frameSave.WearFrame(2)&&frameSave.Coins==0&&frameSave.WearFrame(0)&&frameSave.WearFrame(2)&&frameSave.Frames.Count==1,"Frames charge only once");
        var memory=new MemoryStream();
        var codec=new System.Xml.Serialization.XmlSerializer(typeof(Save));
        codec.Serialize(memory,frameSave);memory.Position=0;
        var loadedFrame=(Save)codec.Deserialize(memory);
        Require(loadedFrame.HasFrame(2)&&loadedFrame.LakeFrame==2&&loadedFrame.Coins==0,"Equipped frame reload");
        Open(9);Capture(home,"PracticeRoom");
        int wallet=s.Coins;
        Open(10);
        for(int f=0;f<4;f++){frameChoice=f;Capture(home,"Frame"+f);}
        Require(s.Coins==wallet&&s.LakeFrame==0,"All frame previews are free");
        Open();Capture(home,"Lake");
        Open(6);Capture(home,"Currents");Open(3);tab=2;order=2;Capture(home,"Records");
        Open(4);Capture(home,"CabinSettings");
        Open(1);Capture(home,"Wardrobe");detail=2;Capture(home,"History");
        Open(7);Capture(home,"Lineup");Require(GroupCount==(speciesCount+5)/6,"Automatic aquarium pages");
        for(int i=0;i<7;i++) s.Pick(i);
        Require(!s.Automatic&&s.Lineup.Count==6,"Manual six-slot aquarium");
        var real=s;s=new Save();s.SetStock(true);
        Start(0);r.Score=500;r.Attempt=5;earned=s.Finish(r);ended=true;
        Require(earned==r.BaseCoins*2&&s.Lineup.Single()==r.Id,"Catch bonus and automatic lineup");
        s=new Save();r.Id=2;r.Tier=Catalog.Fish[2].Tier;r.MM=91;
        for(int n=0;n<Catalog.CostumeGoals[r.Tier];n++) s.Land(r,limit=>1);
        Require(r.NewOutfit&&!r.NewCat,"Outfit does not guarantee the cat");
        Capture(game,"OutfitWin");Close();s=real;
        Open(2);tab=6;Capture(home,"Bait");tab=0;Capture(home,"Rods");tab=1;Capture(home,"CabinFloats");tab=2;Capture(home,"CabinDecor");tab=3;detail=21;Capture(home,"Backdrop");
        for(int i=0;i<3;i++) {s.Dashboard=i;Open();Capture(home,"Palette"+i);}
        s.Dashboard=0;
        OpenStyle(5);
        for(lakePart=0;lakePart<5;lakePart++) {lakeTrial=1;Capture(home,"LakePart"+lakePart);}
        lakePart=2;lakeTrial=-1;
        Require(Stations.SequenceEqual(new[]{"Morning","Afternoon","Night","Lake","Petals","Stars","Maple","Cove","Reeds","Daybreak"})&&Tracks.Length==Stations.Length&&
            Stations.All(name=>File.Exists(Asset("Radio"+name+".m4a"))),"Ten mastered stations");
        s.RadioOn=true;s.RadioPaused=true;s.RadioTrack=5;ShowRadio();
        Require(s.RadioTrack>=0&&s.RadioTrack<3&&s.RadioPaused&&Theme()==null,"Retired station migrates without autoplay");
        s.RadioPaused=false;
        s.RadioOn=true;s.RadioTrack=4;ShowRadio();Capture(radio,"RippleFM");
        Require(Theme()=="RadioPetals","Station plays");
        for(int j=1;j<=Stations.Length;j++) {
            Tune(1);
            Require(Theme()=="Radio"+Stations[(4+j)%Stations.Length]&&s.RadioTrack!=5,"Radio cycle "+j);
        }
        for(int m=0;m<4;m++) {
            Start(m,0);
            Require(Theme()==GameThemes[m]&&radioPreview,"Fishing takes over "+GameThemes[m]);
            Capture(radio,"RadioCast"+m);
            ended=true;
            Require(Theme()=="RadioPetals","Same station after results "+m);
            Close();
            Require(Theme()=="RadioPetals"&&!radioPreview,"Same station after closing "+m);
        }
        CheckBossWindows();
        Open();Require(Theme()=="RadioPetals","Returning from boss restores station");
        s.RadioPaused=true;Start(2,0);
        Require(Theme()=="Bubbles","FM pause does not mute fishing");
        s.NoMusic=true;Require(Theme()==null,"Global mute still wins");s.NoMusic=false;
        Close();Require(Theme()==null,"Manual FM pause persists");
        s.RadioOn=false;s.RadioPaused=false;radio.Shell.Hide();
        Open(2);
        int balance=s.Coins,look=s.AnglerLook,dock=s.PierLook;
        OpenStyle(4);
        Require(StylePreview()==look,"Wardrobe opens on the worn outfit");
        for(int i=0;i<Save.LakeNames.Length;i++) {
            if(i==7) {
                OpenStyle(5);
                Require(StylePreview()==dock+7,"Lake opens on the active pier");
            }
            detail=i;
            Require(StylePreview()==i,"Preview "+Save.LakeNames[i]);
            Capture(home,"LakeLook"+i);
        }
        Require(s.Coins==balance&&s.AnglerLook==look&&s.PierLook==dock,"Preview preserves both selections and coins");
        Close();
        Require(!AtLogin(),"Packaged checks do not opt into login");
        s.Lineup=new System.Collections.Generic.List<int>{2,13,18,72,81,86};
        s.Decor=new System.Collections.Generic.List<int>{11,16,18};s.Theme=3;
        ToggleTank();ResizeTank(560);Interact(true);Menu();
        for(int i=0;i<90;i++) {now+=.04;Swim(.04);}
        Capture(tank,"PetTank");Interact(false);
        var center=new System.Windows.Point(280,129);
        glassOpacity=GlassAt(1,new System.Windows.Point(-1,129),false,1);
        Capture(tank,"DesktopTank");
        glassOpacity=GlassAt(glassOpacity,center,false,1);
        Require(glassOpacity<.16&&GlassAt(glassOpacity,center,true,0)==1,"Fade background only outside edit mode");
        Capture(tank,"HoverTank");
        glassOpacity=GlassAt(glassOpacity,new System.Windows.Point(561,129),false,1);
        Require(glassOpacity>.99,"Restore glass after pointer leaves");
        Interact(true);
        Require(school.Count==6&&school.All(f=>f.Dressed)&&school.Count(f=>f.Cycle.Crisp)==4,"Costumes on moving fish");
        s.LakePurchases.AddRange(new[]{3,4,5});
        Require(s.Resident(2),"Claimed boss swims");
        s.HiddenBosses=4;Require(!s.Resident(2),"Resident toggle");
        s.HiddenBosses=0;s.Exhibit=1;s.StormLight=true;
        Interact(false);Capture(tank,"BossTank");Interact(true);
        int slot=(s.Scene-19)*8;
        var saved=s.Place(11);
        var legacyItem=new Placement{X=12,Y=258,W=172};
        s.Layout[slot]=legacyItem;
        foreach(bool snapshot in new[]{false,true}) {
            var fitted=ReadTank(Invite(snapshot),out _).Place(11);
            Require(fitted.X==80&&fitted.Y==256&&fitted.W==152&&s.Place(11)==legacyItem&&
                legacyItem.X==12&&legacyItem.Y==258&&legacyItem.W==172,"Legacy decoration copy fitted "+snapshot);
        }
        s.Layout[slot]=saved;
        var sent=Invite();
        var visit=ReadTank(sent,out var goal);
        Require(visit!=s&&visit.Scene==s.Scene&&visit.Lineup.SequenceEqual(s.Lineup)&&visit.Dressed.Count==6&&visit.StormLight&&
            visit.Resident(0)&&visit.Resident(1)&&visit.Resident(2)&&visit.Decor.SequenceEqual(s.Decor),"Aquarium round trip");
        var mac=System.Text.Encoding.UTF8.GetBytes("{\"version\":1,\"scene\":43,\"fish\":[2],\"dressed\":[2],\"residents\":[2],\"cat\":true,\"decor\":{\"25\":{\"x\":208,\"bottom\":256,\"size\":94}},\"exhibit\":0,\"stormLight\":false,\"week\":0,\"expedition\":[2]}");
        var other=ReadTank(mac,out var oldWeek);
        Require(other.Scene==22&&other.Decor.Single()==16&&other.Resident(2)&&!other.Resident(0)&&oldWeek==goal&&
            sent.SequenceEqual(Invite()),"Mac invitation IDs, prior week and unchanged local tank");
        try {ReadTank(new byte[32769],out _);throw new Exception("Oversized invitation");} catch(InvalidDataException) {}
        try {ReadTank(System.Text.Encoding.UTF8.GetBytes(System.Text.Encoding.UTF8.GetString(mac).Replace("[2]","[999]")),out _);
            throw new Exception("Out of range species");} catch(InvalidDataException) {}
        Require(LakeCard(true).PixelWidth==1344&&LakeCard(false).PixelWidth==1344&&TankFrame(other,4)(4).PixelWidth==2240,"Photo dimensions");
        s.SharkTooth=s.Inkbrush=true;Open();Capture(home,"BossGear");Close();
        s.Dressed.Clear();Swim(.04);
        Require(school.All(f=>!f.Dressed),"Instant aquarium costume swap");
        arrange=true;Capture(tank,"Arrange");ToggleTank();Close();
    }
}

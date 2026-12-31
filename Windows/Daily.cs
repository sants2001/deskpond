using System;
using System.Linq;
using System.Text;
using System.Collections.Generic;
using System.Net.Http;
using System.Windows.Threading;
using System.Web.Script.Serialization;

public class DailyCatch {
    public string id,day;
    public int sprite,mm;
    public long? mg;
}

public class DailyProfile {
    public string Key=Guid.NewGuid().ToString("N")+Guid.NewGuid().ToString("N");
    public List<DailyCatch> Waiting=new List<DailyCatch>();
    public bool Leaving,Weights;
}

public partial class Save {
    public DailyProfile Daily;
}

partial class Deskpond {
    readonly HttpClient dailyClient=new HttpClient(new HttpClientHandler{AllowAutoRedirect=false,UseCookies=false}){Timeout=TimeSpan.FromSeconds(12)};
    readonly DispatcherTimer dailyClock=new DispatcherTimer{Interval=TimeSpan.FromSeconds(45)};
    readonly JavaScriptSerializer dailyJson=new JavaScriptSerializer();
    DailyProfile joining=new DailyProfile();
    bool sending;
    string dailyScope="global",dailyDay="", dailyMetric="points", dailySpecies="";
    Dictionary<string,object> standings=new Dictionary<string,object>();

    void StartDaily() {
        dailyClock.Tick+=(a,b)=>Flush();
        dailyClock.Start();
        Flush();
    }
    void ShowDaily(string error="") {
        var window=bossWindow;
        if(window?.DailyMessage==null||window.Browser.CoreWebView2==null) return;
        var data=new Dictionary<string,object>(standings){
            ["waiting"]=s.Daily?.Waiting.Count??0,["busy"]=sending,["joined"]=s.Daily!=null,
            ["weights"]=s.Daily?.Weights==true,["leaving"]=s.Daily?.Leaving==true,["error"]=error
        };
        window.Browser.CoreWebView2.PostWebMessageAsJson(dailyJson.Serialize(data));
    }
    void Flush() {
        if(s.Daily==null) return;
        if(s.Daily.Leaving) SendDaily("leave");
        else if(s.Daily.Waiting.Count>0) SendDaily("sync");
        else if(bossWindow?.DailyMessage!=null) SendDaily("refresh");
    }
    void DailyCommand(string input) {
        if(sending){ShowDaily();return;}
        var req=dailyJson.Deserialize<Dictionary<string,string>>(input);
        if(!req.TryGetValue("op",out var op)||!new[]{"join","refresh","add","remove","leave","equip","decline","weights","share","unshare","visit"}.Contains(op))return;
        dailyScope=req["scope"];dailyDay=req["day"];
        dailyMetric=req.TryGetValue("metric",out var metric)?metric:"points";
        dailySpecies=req.TryGetValue("species",out var species)?species:"";
        if(op=="join") joining.Weights=true;
        if(op=="weights"){if(s.Daily!=null){s.Daily.Weights=true;s.Write();}ShowDaily();return;}
        if(op=="leave"&&s.Daily!=null) {s.Daily.Leaving=true;s.Write();}
        if(op=="refresh") {if(s.Daily==null) ShowDaily(); else Flush();}
        else SendDaily(op,req["value"]);
    }
    async void SendDaily(string op,string value="") {
        if(sending||(s.Daily==null)!=(op=="join"))return;
        var profile=s.Daily??joining;
        var batch=profile.Waiting.Take(op=="sync"?100:0).ToArray();
        var packet=new Dictionary<string,object>{{"op",op},{"key",profile.Key},{"value",value},{"batch",batch},{"scope",dailyScope}};
        if(op=="share") packet["tank"]=dailyJson.Deserialize<Dictionary<string,object>>(Encoding.UTF8.GetString(Invite(true)));
        var origin=bossWindow;
        packet["metric"]=dailyMetric;
        if(dailySpecies!="") packet["species"]=dailySpecies;
        if(dailyDay!="") packet["day"]=dailyDay;
        sending=true;
        ShowDaily();
        string error="offline";
        bool more=false;
        try {
            using(var body=new StringContent(dailyJson.Serialize(packet),Encoding.UTF8,"application/json"))
            using(var res=await dailyClient.PostAsync("https://deskpond.app/api/daily",body)) {
                if(!res.IsSuccessStatusCode) return;
                var result=dailyJson.Deserialize<Dictionary<string,object>>(await res.Content.ReadAsStringAsync());
                if(result.TryGetValue("error",out var issue)){error=issue.ToString();return;}
                if(op=="sync") {
                    if(!result.TryGetValue("accepted",out var count)||!Equals(count,batch.Length))return;
                    profile.Waiting.RemoveRange(0,batch.Length);
                    s.Write();
                    more=true;
                } else if(op=="leave") {
                    if(!result.TryGetValue("left",out var left)||!Equals(left,true))return;
                    s.Daily=null;
                    s.Write();
                    joining=new DailyProfile();
                    standings.Clear();
                } else {
                    if(!result.ContainsKey("alias"))return;
                    if(op=="join"){s.Daily=profile;s.Write();}
                    if(op=="visit"){
                        if(!result.TryGetValue("tank",out var snapshot)){error="tank";return;}
                        result.Remove("tank");
                        Save guest;
                        try {guest=ReadTank(Encoding.UTF8.GetBytes(dailyJson.Serialize(snapshot)),out _);}
                        catch(Exception ex) when(ex is System.IO.InvalidDataException||ex is InvalidCastException||ex is KeyNotFoundException||
                            ex is NullReferenceException||ex is FormatException||ex is OverflowException||ex is ArgumentException||ex is InvalidOperationException){
                            error="tank";return;
                        }
                        if(origin!=null&&origin==bossWindow&&origin.IsVisible)PresentTank(guest,value);
                    }
                    standings=result;
                }
                error="";
            }
        } catch(Exception e) when(e is HttpRequestException||e is OperationCanceledException||e is InvalidOperationException||e is ArgumentException||e is System.IO.IOException||e is UnauthorizedAccessException) {
            error="offline";
        } finally {
            sending=false;
            ShowDaily(error);
        }
        if(more)Flush();
    }
}

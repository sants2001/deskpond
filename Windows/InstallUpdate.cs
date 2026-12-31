using System;
using System.IO;
using System.IO.Compression;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Diagnostics;
using System.Linq;
using System.Collections.Generic;
using System.Threading.Tasks;
using System.Windows;

partial class Deskpond {
    const string UpdateKey="BBtsZms1E7kn4tnddsYyvxxe6K1/1YXQkKVJVIBV4VJRAZNRfHDNON6TPhwNATJO/pUWYR9KtadrIjTS+Gs0lG0=";
    static string HashBytes(byte[] bytes) {
        using(var sha=SHA256.Create()) return BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-","").ToLowerInvariant();
    }
    public class SignedUpdate {
        public string version {get;set;}
        public string sha256 {get;set;}
        public string signature {get;set;}
        public int size {get;set;}
        public string FileName()=>"Deskpond-"+version+"-Windows-x64-preview.zip";
        public void Verify() {
            if(version==null||!Regex.IsMatch(version,@"\A(?:0|[1-9][0-9]{0,3})\.(?:0|[1-9][0-9]{0,3})\.(?:0|[1-9][0-9]{0,3})\z")||
               size<1||size>67108864||!Regex.IsMatch(sha256??"", @"\A[a-f0-9]{64}\z")) throw new InvalidDataException();
            var pub=new byte[]{69,67,83,49,32,0,0,0}.Concat(Convert.FromBase64String(UpdateKey).Skip(1)).ToArray();
            byte[] message=Encoding.UTF8.GetBytes("deskpond-release-v1\nsants2001/deskpond\n"+version+"\n"+FileName()+"\n"+size.ToString(System.Globalization.CultureInfo.InvariantCulture)+"\nsha256:"+sha256);
            using(var key=CngKey.Import(pub,CngKeyBlobFormat.EccPublicBlob))
            using(var verifier=new ECDsaCng(key){HashAlgorithm=CngAlgorithm.Sha256}) {
                if(!verifier.VerifyData(message,Convert.FromBase64String(signature??""))) throw new CryptographicException();
            }
        }
        public void ValidateArchive(byte[] bytes) {
            Verify();
            if(bytes.Length!=size||HashBytes(bytes)!=sha256) throw new InvalidDataException();
        }
    }
    SignedUpdate pendingUpdate;
    bool installing;
    static async Task<byte[]> FetchUpdate(SignedUpdate item) {
        item.Verify();
        var url=new Uri("https://github.com/sants2001/deskpond/releases/download/v"+item.version+"/"+item.FileName());
        using(var http=new HttpClient(new HttpClientHandler{UseCookies=false,AllowAutoRedirect=false}){
            MaxResponseContentBufferSize=item.size,Timeout=TimeSpan.FromMinutes(3)}) {
            using(var first=await http.GetAsync(url)) {
                if((int)first.StatusCode==200) return await first.Content.ReadAsByteArrayAsync();
                var dest=first.Headers.Location;
                if((int)first.StatusCode!=302||dest==null||!dest.IsAbsoluteUri||dest.Scheme!="https"||
                   dest.Host!="release-assets.githubusercontent.com"||!dest.IsDefaultPort) throw new HttpRequestException();
                return await http.GetByteArrayAsync(dest);
            }
        }
    }
    static string AppDir=>AppDomain.CurrentDomain.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
    static string[] UpdateFiles(byte[] bytes,string dest,bool helperOnly=false) {
        var files=new List<string>();
        using(var zip=new ZipArchive(new MemoryStream(bytes),ZipArchiveMode.Read)) {
            long total=0;
            foreach(var file in zip.Entries) {
                var name=file.FullName.Replace('\\','/');
                if(!Regex.IsMatch(name,@"\A(?:Deskpond\.exe(?:\.config)?|LICENSE|NOTICE|Assets/[a-zA-Z0-9_-]+\.(?:png|bin|m4a|wav))\z")||
                   (total+=file.Length)>134217728) throw new InvalidDataException();
                files.Add(name);
                if(helperOnly && name!="Deskpond.exe") continue;
                var path=Path.Combine(dest,name);
                Directory.CreateDirectory(Path.GetDirectoryName(path));
                using(var src=file.Open())
                using(var output=new FileStream(path,FileMode.CreateNew,FileAccess.Write)) src.CopyTo(output);
            }
        }
        if(!files.Contains("Deskpond.exe")||!files.Contains("Assets/Creatures.png")) throw new InvalidDataException();
        return files.ToArray();
    }
    static void SwitchFiles(string root,string source,string[] files,Action restart) {
        string backup=Path.Combine(source,"backup");
        if((File.GetAttributes(Path.Combine(root,"Assets"))&FileAttributes.ReparsePoint)!=0) throw new IOException();
        Directory.CreateDirectory(Path.Combine(backup,"Assets"));
        var done=new List<string>();
        try {
            foreach(var file in files.OrderBy(n=>n=="Deskpond.exe")) {
                var target=Path.Combine(root,file);
                if(File.Exists(target)) File.Replace(Path.Combine(source,file),target,Path.Combine(backup,file));
                else File.Move(Path.Combine(source,file),target);
                done.Add(file);
            }
            restart();
        } catch {
            done.Reverse();
            foreach(var file in done) {
                var old=Path.Combine(backup,file);
                var target=Path.Combine(root,file);
                if(File.Exists(old)) File.Replace(old,target,null);
                else File.Delete(target);
            }
            throw;
        }
    }
    static int FinishUpdate(int pid) {
        try {
            var stage=new DirectoryInfo(AppDir);
            if(!Regex.IsMatch(stage.Name,@"\A\.deskpond-[a-f0-9]{32}\z")) return 1;
            var root=stage.Parent.FullName;
            var installed=Path.Combine(root,"Deskpond.exe");
            var old=FileVersionInfo.GetVersionInfo(installed);
            if(old.ProductName!="Deskpond") return 1;
            var next=new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<SignedUpdate>(File.ReadAllText(Path.Combine(AppDir,"release.json")));
            var data=File.ReadAllBytes(Path.Combine(AppDir,"package.zip"));
            next.ValidateArchive(data);
            if(next.version!=Save.Version||Newer(next.version,System.Reflection.AssemblyName.GetAssemblyName(installed).Version.ToString(3))==null) return 1;
            try { using(var parent=Process.GetProcessById(pid)) if(!parent.WaitForExit(30000)) throw new IOException(); }
            catch(ArgumentException) {}
            var source=Path.Combine(AppDir,Guid.NewGuid().ToString("N"));
            var files=UpdateFiles(data,source);
            SwitchFiles(root,source,files,()=>Process.Start(new ProcessStartInfo(installed){WorkingDirectory=root,UseShellExecute=false}));
            try {
                Directory.Delete(source,true);
                File.Delete(Path.Combine(AppDir,"package.zip"));
                File.WriteAllText(Path.Combine(AppDir,"completed"),"");
            } catch(IOException) {} catch(UnauthorizedAccessException) {}
            return 0;
        } catch(Exception) {
            MessageBox.Show("Update could not finish. Reopen Deskpond from its original folder.","Deskpond");
            return 1;
        }
    }
    static void CleanUpdate() {
        try {
            foreach(var dir in Directory.EnumerateDirectories(AppDir,".deskpond-*")) {
                if(!Regex.IsMatch(Path.GetFileName(dir),@"\A\.deskpond-[a-f0-9]{32}\z")||
                   !File.Exists(Path.Combine(dir,"completed"))||(File.GetAttributes(dir)&FileAttributes.ReparsePoint)!=0) continue;
                foreach(var name in new[]{"Deskpond.exe","release.json","completed"}) File.Delete(Path.Combine(dir,name));
                Directory.Delete(dir);
            }
        } catch(IOException) {} catch(UnauthorizedAccessException) {}
    }
    bool CanRestart=>bossWindow==null && !game.IsVisible;
    bool CanInstall=>CanRestart && !storeBuild;
    async void InstallUpdate() {
        if(storeBuild||installing||pendingUpdate==null||available!=pendingUpdate.version) return;
        if(!CanInstall) {MessageBox.Show("Return to the lake to update.","Deskpond");return;}
        var item=pendingUpdate;
        if(MessageBox.Show("Download and verify Deskpond "+item.version+", then restart? Your catches and settings stay on this PC.","Deskpond",MessageBoxButton.OKCancel)!=MessageBoxResult.OK) return;
        installing=true;available=null;home.InvalidateVisual();
        var stage=Path.Combine(AppDir,".deskpond-"+Guid.NewGuid().ToString("N"));
        try {
            var bytes=await FetchUpdate(item);
            item.ValidateArchive(bytes);
            await Task.Run(()=>UpdateFiles(bytes,stage,true));
            File.WriteAllBytes(Path.Combine(stage,"package.zip"),bytes);
            File.WriteAllText(Path.Combine(stage,"release.json"),json.Serialize(item));
            if(!CanInstall) throw new IOException();
            Process.Start(new ProcessStartInfo(Path.Combine(stage,"Deskpond.exe"),"--finish-update "+Process.GetCurrentProcess().Id){UseShellExecute=false,WorkingDirectory=stage});
            Exit();
        } catch(Exception) {
            try { if(Directory.Exists(stage)) Directory.Delete(stage,true); } catch(IOException) {} catch(UnauthorizedAccessException) {}
            installing=false;available=item.version;home.InvalidateVisual();
            MessageBox.Show("Update failed. Finish your cast and check your connection and folder permissions. Your save is untouched.","Deskpond");
        }
    }
}

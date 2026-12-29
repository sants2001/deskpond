using System;
using System.Drawing;
using System.IO;
using System.Diagnostics;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows.Forms;
using System.Security.Cryptography;

[assembly:AssemblyTitle("Deskpond Setup")]
[assembly:AssemblyCompany("Deskpond")]
[assembly:AssemblyProduct("Deskpond")]

sealed class Setup : Form {
    static readonly string Home=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Deskpond Desktop");
    readonly Button action=new Button(), close=new Button();
    readonly Label title=new Label(),note=new Label();
    readonly Image[] lake=new Image[20];
    readonly Timer motion=new Timer { Interval=200 };
    readonly PictureBox scene=new PictureBox();
    bool busy,done;
    int index;

    static Stream Asset(string name) { return typeof(Setup).Assembly.GetManifestResourceStream(name); }

    Setup() {
        Text="Deskpond Setup";
        Icon=Icon.ExtractAssociatedIcon(typeof(Setup).Assembly.Location);
        FormBorderStyle=FormBorderStyle.FixedSingle;
        MaximizeBox=false;
        StartPosition=FormStartPosition.CenterScreen;
        ClientSize=new Size(624,432);
        AutoScaleMode=AutoScaleMode.None;
        BackColor=Color.FromArgb(14,24,51);
        for(int i=0;i<20;i++) lake[i]=Image.FromStream(Asset("lake"+i));
        scene.SetBounds(0,0,624,264);
        scene.SizeMode=PictureBoxSizeMode.StretchImage;
        scene.Image=lake[0];
        scene.AccessibleName="A cat fishing at sunrise";
        Controls.Add(scene);
        motion.Tick+=(s,e)=>{index=(index+1)%lake.Length;scene.Image=lake[index];};
        if(SystemInformation.IsMenuAnimationEnabled) motion.Start();
        Controls.Add(new Panel{Bounds=new Rectangle(0,264,624,3),BackColor=Color.FromArgb(64,83,123)});
        Line(title,284,30,21,Color.FromArgb(255,224,161),true);
        Line(note,318,24,15,Color.FromArgb(203,218,238),false);
        ButtonStyle(action,28,404,Color.FromArgb(119,239,188),BackColor);
        ButtonStyle(close,444,152,Color.FromArgb(38,61,92),Color.White);
        action.Click+=async(s,e)=>await Run();
        close.Click+=(s,e)=>Close();
        FormClosing+=(s,e)=>e.Cancel=busy;
        FormClosed+=(s,e)=>motion.Stop();
        AcceptButton=action; CancelButton=close;
        close.Text="Cancel";
        title.Text="A little lake for your desktop";
        note.Text="Adds Deskpond to Start for this account. Saves stay on this PC.";
        action.Text="Install Deskpond";
        if(Directory.Exists(Home)) {
            action.Enabled=false;
            action.Text="Already installed";
            title.Text="The Deskpond folder already exists";
            note.Text="Quit Deskpond and uninstall it in Windows Settings before reinstalling.";
            close.Text="Close";
        }
    }

    void Line(Label label,int y,int height,int size,Color color,bool bold) {
        label.SetBounds(26,y,576,height);
        label.Font=new Font(bold?"Consolas":"Segoe UI",size,bold?FontStyle.Bold:FontStyle.Regular,GraphicsUnit.Pixel);
        label.ForeColor=color;
        Controls.Add(label);
    }

    void ButtonStyle(Button b,int x,int width,Color bg,Color fg) {
        b.SetBounds(x,362,width,46);
        b.UseVisualStyleBackColor=false;
        b.BackColor=bg; b.ForeColor=fg;
        b.FlatStyle=FlatStyle.Flat;b.FlatAppearance.BorderSize=0;
        b.Font=new Font("Consolas",18,FontStyle.Bold,GraphicsUnit.Pixel);
        b.Cursor=Cursors.Hand;
        Controls.Add(b);
    }

    static int Install() {
        if(Directory.Exists(Home)) throw new IOException();
        string stage=Path.Combine(Path.GetTempPath(),"Deskpond-"+Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(stage);
        string file=Path.Combine(stage,"Deskpond.msi");
        try {
            using(var read=Asset("package"))
            using(var output=new FileStream(file,FileMode.CreateNew,FileAccess.Write)) read.CopyTo(output);
            using(var input=File.OpenRead(file))
            using(var hash=SHA256.Create())
            using(var reader=new StreamReader(Asset("digest"))) {
                if(BitConverter.ToString(hash.ComputeHash(input)).Replace("-","")!=reader.ReadToEnd().Trim()) throw new InvalidDataException();
            }
            using(var job=Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,"msiexec.exe"),"/i \""+file+"\" /qn /norestart"){UseShellExecute=false})) {
                job.WaitForExit();
                return job.ExitCode;
            }
        } finally {
            try { File.Delete(file);Directory.Delete(stage); } catch(IOException) {} catch(UnauthorizedAccessException) {}
        }
    }

    async Task Run() {
        if(busy) return;
        if(done) {
            try { Process.Start(new ProcessStartInfo(Path.Combine(Home,"Deskpond.exe")){WorkingDirectory=Home,UseShellExecute=false});Close(); }
            catch(Exception) { note.Text="Open Deskpond from the Windows Start menu."; }
            return;
        }
        busy=true;
        action.Enabled=close.Enabled=false;
        action.Text="Installing...";
        try {
            int result=await Task.Run((Func<int>)Install);
            if((result!=0 && result!=3010)||!File.Exists(Path.Combine(Home,"Deskpond.exe"))) throw new IOException("Windows Installer returned "+result+".");
            title.Text="Your lake is ready";
            note.Text="Look for the fishing float in the system tray after opening Deskpond.";
            done=true;
            action.Text="Open Deskpond";
        } catch(Exception err) {
            title.Text="Setup could not finish";
            note.Text=err is IOException && err.Message.StartsWith("Windows Installer") ? err.Message : "Close Deskpond and check the installation folder before trying again.";
            action.Text="Try again";
        } finally {
            close.Text="Close"; close.Enabled=true; action.Enabled=done||!Directory.Exists(Home);
            busy=false;
        }
    }

    [STAThread] static void Main() {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new Setup());
    }
}

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("LinkPicker")]
[assembly: AssemblyProduct("LinkPicker")]

class Browser
{
    public string Name, Exe, Arguments; // Arguments still contains %1
}

static class Program
{
    const string Clients = @"Software\Clients\StartMenuInternet";

    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

    [STAThread]
    static int Main(string[] args)
    {
        if (args.Length == 1 && args[0] == "--self-check") return SelfCheck();
        if (Environment.OSVersion.Platform == PlatformID.Win32NT) SetProcessDPIAware();
        Application.EnableVisualStyles();

        if (args.Length == 0) { ShowSetup(); return 0; }
        string url = WebUrl(args[0]);
        if (url == null) return 1;
        ShowPicker(url);
        return 0;
    }

    /// Any web page can trigger linkpicker:<url>, so only http(s) gets through.
    /// Quotes and spaces are escaped so a link can't add arguments to the browser's command line.
    static string WebUrl(string arg)
    {
        const string scheme = "linkpicker:";
        if (arg.StartsWith(scheme, StringComparison.OrdinalIgnoreCase)) arg = arg.Substring(scheme.Length);
        Uri uri;
        if (!Uri.TryCreate(arg, UriKind.Absolute, out uri) || uri.Host == "") return null;
        if (uri.Scheme != Uri.UriSchemeHttp && uri.Scheme != Uri.UriSchemeHttps) return null;
        string url = uri.AbsoluteUri.Replace("\"", "%22").Replace(" ", "%20");
        return url.Any(char.IsControl) ? null : url;
    }

    static List<Browser> Browsers()
    {
        var found = new List<Browser>();
        foreach (var hive in new[] { Registry.CurrentUser, Registry.LocalMachine })
        using (var clients = hive.OpenSubKey(Clients))
        {
            if (clients == null) continue;
            foreach (string id in clients.GetSubKeyNames())
            {
                // Internet Explorer is retired but still registered.
                if (id == "LinkPicker" || id.Equals("IEXPLORE.EXE", StringComparison.OrdinalIgnoreCase)) continue;
                using (var client = clients.OpenSubKey(id))
                using (var links = client.OpenSubKey(@"Capabilities\URLAssociations"))
                {
                    string progId = links == null ? null : links.GetValue("https") as string;
                    if (string.IsNullOrEmpty(progId)) continue;
                    using (var command = Registry.ClassesRoot.OpenSubKey(progId + @"\shell\open\command"))
                    {
                        var browser = ParseCommand(command == null ? null : command.GetValue(null) as string);
                        if (browser == null || !File.Exists(browser.Exe)) continue;
                        browser.Name = client.GetValue(null) as string;
                        if (string.IsNullOrEmpty(browser.Name)) browser.Name = id;
                        if (!found.Any(b => b.Exe == browser.Exe && b.Arguments == browser.Arguments)) found.Add(browser);
                    }
                }
            }
        }
        return found.OrderBy(b => b.Name, StringComparer.CurrentCultureIgnoreCase).ToList();
    }

    /// Splits a registered command such as: "C:\...\firefox.exe" -osint -url "%1"
    static Browser ParseCommand(string command)
    {
        if (string.IsNullOrWhiteSpace(command)) return null;
        command = Environment.ExpandEnvironmentVariables(command.Trim());
        int end, rest;
        if (command[0] == '"')
        {
            end = command.IndexOf('"', 1);
            if (end < 0) return null;
            rest = end + 1;
            return new Browser { Exe = command.Substring(1, end - 1), Arguments = WithUrl(command.Substring(rest)) };
        }
        end = command.IndexOf(".exe", StringComparison.OrdinalIgnoreCase);
        if (end < 0) return null;
        rest = end + 4;
        return new Browser { Exe = command.Substring(0, rest), Arguments = WithUrl(command.Substring(rest)) };
    }

    static string WithUrl(string arguments)
    {
        arguments = arguments.Trim();
        return arguments.Contains("%1") ? arguments : (arguments + " \"%1\"").Trim();
    }

    static void ShowPicker(string url)
    {
        Font font = SystemFonts.MessageBoxFont;
        int unit = font.Height, width = unit * 20;
        var form = new Form
        {
            Text = "LinkPicker", Font = font, KeyPreview = true, TopMost = true, ShowInTaskbar = false,
            FormBorderStyle = FormBorderStyle.FixedToolWindow, StartPosition = FormStartPosition.Manual,
            AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, Padding = new Padding(unit / 2),
        };
        var list = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoSize = true, Dock = DockStyle.Fill };
        form.Controls.Add(list);
        Action<string, FontStyle> addText = (text, style) => list.Controls.Add(new Label
            { Text = text, Font = new Font(font, style), Width = width, Height = unit * 3 / 2, AutoEllipsis = true, UseMnemonic = false });
        addText("Open " + new Uri(url).Host + " in", FontStyle.Bold);
        addText(url, FontStyle.Regular);

        Browser chosen = null;
        var browsers = Browsers();
        if (browsers.Count == 0) addText("No browsers found.", FontStyle.Regular);
        for (int i = 0; i < browsers.Count; i++)
        {
            var browser = browsers[i];
            var button = new Button
            {
                Text = (i < 9 ? "  " + (i + 1) + "   " : "  ") + browser.Name, Width = width, Height = unit * 5 / 2, UseMnemonic = false,
                TextAlign = ContentAlignment.MiddleLeft, ImageAlign = ContentAlignment.MiddleLeft,
                TextImageRelation = TextImageRelation.ImageBeforeText,
            };
            try
            {
                using (var icon = Icon.ExtractAssociatedIcon(browser.Exe))
                using (var bitmap = icon.ToBitmap())
                    button.Image = new Bitmap(bitmap, unit * 3 / 2, unit * 3 / 2);
            }
            catch (Exception) { } // the icon is optional
            button.Click += delegate { chosen = browser; form.Close(); };
            list.Controls.Add(button);
        }

        form.KeyDown += (sender, e) =>
        {
            int number = e.KeyCode >= Keys.NumPad1 && e.KeyCode <= Keys.NumPad9 ? e.KeyCode - Keys.NumPad1 : e.KeyCode - Keys.D1;
            if (e.KeyCode == Keys.Escape) form.Close();
            else if (e.Modifiers == Keys.None && number >= 0 && number < Math.Min(9, browsers.Count)) { chosen = browsers[number]; form.Close(); }
        };
        form.Load += delegate
        {
            Rectangle screen = Screen.FromPoint(Cursor.Position).WorkingArea;
            form.Location = new Point(
                Math.Max(screen.Left, Math.Min(Cursor.Position.X, screen.Right - form.Width)),
                Math.Max(screen.Top, Math.Min(Cursor.Position.Y, screen.Bottom - form.Height)));
        };
        form.Shown += delegate { form.Activate(); };
        // Clicking elsewhere cancels, like a menu. Queued because closing inside Deactivate is unsafe.
        form.Deactivate += delegate { if (form.Visible) form.BeginInvoke((Action)form.Close); };
        Application.Run(form);
        if (chosen != null) Open(chosen, url);
    }

    static void Open(Browser browser, string url)
    {
        try
        {
            Process.Start(new ProcessStartInfo(browser.Exe, browser.Arguments.Replace("%1", url)) { UseShellExecute = false });
        }
        catch (Exception error)
        {
            MessageBox.Show(error.Message, "Could not open " + browser.Name, MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }

    static void ShowSetup()
    {
        // Windows only lets the user change the default browser, in Settings.
        var answer = MessageBox.Show(
            "To choose a browser for every link, make LinkPicker your default browser.\n\n" +
            "Click OK to open Settings, then choose LinkPicker for HTTP and HTTPS.",
            "LinkPicker", MessageBoxButtons.OKCancel, MessageBoxIcon.Information);
        if (answer == DialogResult.OK) Process.Start("ms-settings:defaultapps?registeredAppUser=LinkPicker");
    }

    static void Check(bool ok, string what) { if (!ok) throw new Exception("Self-check failed: " + what); }

    static int SelfCheck()
    {
        Check(WebUrl("https://a.com/x?q=%20b#f") == "https://a.com/x?q=%20b#f", "plain");
        Check(WebUrl("linkpicker:https://a.com/x?u=http://c.d#f") == "https://a.com/x?u=http://c.d#f", "scheme");
        foreach (string bad in new[] { "linkpicker:file:///c:/x", "linkpicker:javascript:alert(1)", "file:///c:/x",
                                       "linkpicker:linkpicker:https://a.com", "https://", "/s", "" })
            Check(WebUrl(bad) == null, "rejects " + bad);
        string sneaky = WebUrl("https://a.com/\" --load-extension=\"c:\\x");
        Check(sneaky != null && !sneaky.Contains("\"") && !sneaky.Contains(" "), "argument injection");

        var quoted = ParseCommand("\"C:\\Program Files\\F\\firefox.exe\" -osint -url \"%1\"");
        Check(quoted.Exe == @"C:\Program Files\F\firefox.exe" && quoted.Arguments == "-osint -url \"%1\"", "quoted command");
        var bare = ParseCommand(@"C:\Program Files\B\b.exe --single-argument %1");
        Check(bare.Exe == @"C:\Program Files\B\b.exe" && bare.Arguments == "--single-argument %1", "bare command");
        Check(ParseCommand("\"C:\\b.exe\"").Arguments == "\"%1\"", "missing %1");
        Check(ParseCommand("") == null && ParseCommand("\"C:\\b.exe") == null, "bad command");

        Console.WriteLine("ok; browsers: " + string.Join(", ", Browsers().Select(b => b.Name)));
        return 0;
    }
}

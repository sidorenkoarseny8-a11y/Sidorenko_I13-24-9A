// 2>nul & goto :batch
/*
:batch
@echo off
setlocal
cd /d "%~dp0"
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo [ERROR] NET Framework compiler not found on this PC.
  pause
  exit /b 1
)
echo Building the game, 5-15 seconds...
"%CSC%" /nologo /codepage:65001 /target:winexe /out:"%~dp0SleepSim.exe" /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll "%~f0"
if errorlevel 1 (
  echo.
  echo [ERROR] Build failed. Send me the text above.
  pause
  exit /b 1
)
echo OK! Copying to Desktop...
copy /y "%~dp0SleepSim.exe" "%USERPROFILE%\Desktop\SleepSim.exe" >nul 2>&1
echo Starting game...
start "" "%~dp0SleepSim.exe"
exit /b
*/
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows.Forms;

// ==================== ХЕЛПЕРЫ ====================
public static class Ui
{
    [DllImport("user32.dll")]
    public static extern bool ReleaseCapture();
    [DllImport("user32.dll")]
    public static extern int SendMessage(IntPtr hWnd, int Msg, int wParam, int lParam);

    public static GraphicsPath Round(Rectangle r, int rad)
    {
        int d = rad * 2;
        if (d > r.Width) d = r.Width;
        if (d > r.Height) d = r.Height;
        if (d < 1) d = 1;
        GraphicsPath p = new GraphicsPath();
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    public static Color Mix(Color a, Color b, double t)
    {
        if (t < 0) t = 0; if (t > 1) t = 1;
        return Color.FromArgb(
            (int)Math.Round(a.A + (b.A - a.A) * t),
            (int)Math.Round(a.R + (b.R - a.R) * t),
            (int)Math.Round(a.G + (b.G - a.G) * t),
            (int)Math.Round(a.B + (b.B - a.B) * t));
    }

    public static Label Lbl(string t, int x, int y, int w, int h, float size, Color col, bool transparent)
    {
        Label l = new Label();
        l.Text = t;
        l.Bounds = new Rectangle(x, y, w, h);
        l.Font = new Font("Segoe UI", size);
        l.ForeColor = col;
        l.TextAlign = ContentAlignment.MiddleCenter;
        if (transparent) l.BackColor = Color.Transparent;
        return l;
    }

    public static void Drag(Control c)
    {
        c.MouseDown += delegate(object sender, MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left)
            {
                Control root = c.TopLevelControl != null ? c.TopLevelControl : c;
                ReleaseCapture();
                SendMessage(root.Handle, 0xA1, 0x2, 0);
            }
        };
    }
}

// ==================== ЛЕТАЮЩИЕ МОНЕТКИ ====================
public class Particle { public double X, Y, S, V, Drift, A; }

public class CoinsField
{
    public List<Particle> ps = new List<Particle>();
    Random r = new Random();

    public CoinsField(int count, int w, int h)
    {
        for (int i = 0; i < count; i++) ps.Add(New(w, h, true));
    }

    Particle New(int w, int h, bool anywhere)
    {
        Particle p = new Particle();
        p.S = 7 + r.NextDouble() * 13;
        p.V = 0.35 + r.NextDouble() * 0.9;
        p.X = r.NextDouble() * w;
        p.Y = anywhere ? r.NextDouble() * h : -p.S * 2;
        p.A = 25 + r.NextDouble() * 70;
        p.Drift = (r.NextDouble() - 0.5) * 0.5;
        return p;
    }

    public void Step(int w, int h)
    {
        foreach (Particle p in ps)
        {
            p.Y += p.V; p.X += p.Drift;
            if (p.Y > h + p.S * 2) { Particle np = New(w, h, false); p.X = np.X; p.Y = np.Y; p.S = np.S; p.V = np.V; p.A = np.A; p.Drift = np.Drift; }
            if (p.X < -20) p.X = w + 10;
            if (p.X > w + 20) p.X = -10;
        }
    }

    public void Draw(Graphics g)
    {
        foreach (Particle p in ps)
        {
            int a = (int)p.A;
            float fs = (float)p.S;
            using (SolidBrush b = new SolidBrush(Color.FromArgb(a, 255, 189, 46)))
                g.FillEllipse(b, (float)(p.X - fs / 2), (float)(p.Y - fs / 2), fs, fs);
            using (Font f = new Font("Segoe UI", fs * 0.62f, FontStyle.Bold))
            using (SolidBrush tb = new SolidBrush(Color.FromArgb(Math.Min(255, a + 90), 190, 120, 0)))
                g.DrawString("₽", f, tb, (float)(p.X - fs * 0.36), (float)(p.Y - fs * 0.45));
        }
    }
}

// ==================== КНОПКА В СТИЛЕ APPLE ====================
public class AppleButton : Control
{
    Timer tm;
    double anim;
    bool hover, down;
    public int Radius = 12;
    public Color BaseC = Color.FromArgb(0, 113, 227);
    public bool AlignLeft = false;

    public AppleButton()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        tm = new Timer(); tm.Interval = 16; tm.Tick += TmTick;
        Cursor = Cursors.Hand;
        Font = new Font("Segoe UI Semibold", 9.5F);
        ForeColor = Color.White;
    }

    void Kick() { if (!tm.Enabled) tm.Start(); }
    void TmTick(object sender, EventArgs e)
    {
        double target = (hover && Enabled) ? 1.0 : 0.0;
        if (anim < target) { anim = Math.Min(target, anim + 0.14); Invalidate(); }
        else if (anim > target) { anim = Math.Max(target, anim - 0.14); Invalidate(); }
        else tm.Stop();
    }

    protected override void OnMouseEnter(EventArgs e) { hover = true; Kick(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { hover = false; down = false; Kick(); base.OnMouseLeave(e); }
    protected override void OnMouseDown(MouseEventArgs e) { down = true; Kick(); base.OnMouseDown(e); }
    protected override void OnMouseUp(MouseEventArgs e) { down = false; Kick(); base.OnMouseUp(e); }
    protected override void OnEnabledChanged(EventArgs e) { hover = false; Kick(); Invalidate(); base.OnEnabledChanged(e); }
    protected override void OnTextChanged(EventArgs e) { Invalidate(); base.OnTextChanged(e); }

    protected override void OnPaintBackground(PaintEventArgs e) { }

    protected override void OnPaint(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        Color parent = Parent != null ? Parent.BackColor : Color.White;
        g.Clear(parent);
        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        Color fill;
        if (!Enabled) fill = Color.FromArgb(208, 208, 214);
        else
        {
            fill = BaseC;
            if (down) fill = Ui.Mix(fill, Color.Black, 0.18);
            else fill = Ui.Mix(fill, Color.White, 0.16 * anim);
        }
        using (GraphicsPath p = Ui.Round(r, Radius))
        using (SolidBrush b = new SolidBrush(fill))
            g.FillPath(b, p);
        Color tc = Enabled ? ForeColor : Color.FromArgb(130, 130, 135);
        if (AlignLeft)
            TextRenderer.DrawText(g, Text, Font, new Rectangle(14, 0, Width - 24, Height), tc,
                TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);
        else
            TextRenderer.DrawText(g, Text, Font, r, tc,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis);
    }
}

// ==================== ЦВЕТНАЯ ПОЛОСКА ====================
public class AppleBar : Control
{
    Timer tm;
    double shown = 50, target = 50;
    public Color FillC = Color.FromArgb(52, 199, 89);
    public Color TrackC = Color.FromArgb(232, 232, 237);

    public AppleBar()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        tm = new Timer(); tm.Interval = 30; tm.Tick += delegate { Step(); };
        Font = new Font("Segoe UI Semibold", 8.5F);
    }

    public void Set(double v)
    {
        if (v < 0) v = 0; if (v > 100) v = 100;
        target = v;
        if (!tm.Enabled) tm.Start();
    }

    void Step()
    {
        double diff = target - shown;
        if (Math.Abs(diff) < 0.35) { shown = target; Invalidate(); tm.Stop(); return; }
        shown += diff * 0.22;
        Invalidate();
    }

    protected override void OnPaintBackground(PaintEventArgs e) { }

    protected override void OnPaint(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.Clear(Parent != null ? Parent.BackColor : Color.White);
        Rectangle full = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath p = Ui.Round(full, Height / 2))
        using (SolidBrush tb = new SolidBrush(TrackC))
            g.FillPath(tb, p);
        int fw = (int)((Width - 2) * shown / 100.0);
        if (fw > 4)
        {
            Rectangle fr = new Rectangle(1, 1, Math.Min(fw, Width - 2), Height - 3);
            using (GraphicsPath p = Ui.Round(fr, (Height - 3) / 2))
            using (SolidBrush fb = new SolidBrush(FillC))
                g.FillPath(fb, p);
        }
        TextRenderer.DrawText(g, Text, Font, new Rectangle(12, 0, Width - 70, Height), ForeColor,
            TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
        TextRenderer.DrawText(g, ((int)Math.Round(shown)) + "%", Font, new Rectangle(Width - 56, 0, 48, Height), ForeColor,
            TextFormatFlags.Right | TextFormatFlags.VerticalCenter);
    }
}

// ==================== СКРУГЛЁННАЯ КАРТОЧКА ====================
public class Card : Panel
{
    public int Radius = 16;
    public Color BorderC = Color.FromArgb(229, 229, 234);

    public Card()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
    }

    protected override void OnPaintBackground(PaintEventArgs e) { }

    protected override void OnPaint(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.Clear(Parent != null ? Parent.BackColor : Color.White);
        Rectangle r = new Rectangle(0, 0, Width - 1, Height - 1);
        using (GraphicsPath p = Ui.Round(r, Radius))
        {
            using (SolidBrush b = new SolidBrush(BackColor)) g.FillPath(b, p);
            using (Pen pen = new Pen(BorderC)) g.DrawPath(pen, p);
        }
    }
}

// ==================== ГРАФИК КУРСА ====================
public class ChartBox : Control
{
    public Func<Coin> GetCoin;
    public double Phase;
    public Color TextC = Color.Black;

    public ChartBox()
    {
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                 ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
        Font = new Font("Segoe UI", 8F);
    }

    protected override void OnPaintBackground(PaintEventArgs e) { }

    protected override void OnPaint(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.Clear(Parent != null ? Parent.BackColor : Color.White);
        if (GetCoin == null) return;
        Coin c = GetCoin();
        if (c == null || c.History.Count < 2) return;
        List<double> pts = c.History.Skip(Math.Max(0, c.History.Count - 40)).ToList();
        double min = pts.Min(), max = pts.Max();
        if (max - min < 0.0001) { max = min + 0.0001; min -= 0.0001; }
        int W = Width, H = Height, pad = 12;
        int n = pts.Count;
        PointF[] arr = new PointF[n];
        for (int i = 0; i < n; i++)
        {
            double t = (pts[i] - min) / (max - min);
            arr[i] = new PointF(pad + (W - 2 * pad) * i / (float)(n - 1), (float)(H - pad - t * (H - 2 * pad)));
        }
        using (GraphicsPath gp = new GraphicsPath())
        {
            gp.AddLines(arr);
            gp.AddLine(arr[n - 1].X, H - pad, arr[0].X, H - pad);
            gp.CloseFigure();
            using (LinearGradientBrush lb = new LinearGradientBrush(new Rectangle(0, 0, W, H),
                Color.FromArgb(70, c.ChartColor), Color.FromArgb(8, c.ChartColor), LinearGradientMode.Vertical))
                g.FillPath(lb, gp);
        }
        using (Pen pen = new Pen(c.ChartColor, 2)) { pen.LineJoin = LineJoin.Round; g.DrawLines(pen, arr); }
        float pr = 3.2f + (float)(1.8 * (0.5 + 0.5 * Math.Sin(Phase)));
        using (SolidBrush pb = new SolidBrush(c.ChartColor))
            g.FillEllipse(pb, arr[n - 1].X - pr, arr[n - 1].Y - pr, pr * 2f, pr * 2f);
        using (SolidBrush wb = new SolidBrush(Color.White))
            g.FillEllipse(wb, arr[n - 1].X - 1.7f, arr[n - 1].Y - 1.7f, 3.4f, 3.4f);
        using (Pen lp = new Pen(Color.FromArgb(40, 0, 0, 0)))
            g.DrawRectangle(lp, 0, 0, W - 1, H - 1);
        using (SolidBrush tb = new SolidBrush(TextC))
        {
            g.DrawString(max.ToString("0.##"), Font, tb, 2, 1);
            g.DrawString(min.ToString("0.##"), Font, tb, 2, H - 18);
        }
        using (Font bf = new Font("Segoe UI Semibold", 9F, FontStyle.Bold))
        using (SolidBrush pb2 = new SolidBrush(TextC))
            g.DrawString(c.Price.ToString("0.##") + " ₽", bf, pb2, W - 96, 1);
    }
}

// ==================== ДАННЫЕ ИГРЫ ====================
public class Coin
{
    public string Ticker { get; set; }
    public string Name { get; set; }
    public double Price { get; set; }
    public double Amount { get; set; }
    public double Invested { get; set; }
    public Color ChartColor { get; set; }
    public List<double> History = new List<double>();

    public double Value { get { return Amount * Price; } }
    public double AvgBuy { get { return Amount > 0.00000001 ? Invested / Amount : 0; } }
    public double Profit { get { return Value - Invested; } }
    public override string ToString() { return Ticker + " — " + Name; }
}

public class MarketEvent
{
    public string Text; public string Ticker; public double MinPct; public double MaxPct;
    public MarketEvent(string text, string ticker, double min, double max)
    { Text = text; Ticker = ticker; MinPct = min; MaxPct = max; }
}

// ==================== ОКНО ЗАПУСКА ====================
public class SplashForm : Form
{
    Timer tm;
    double progress;
    int mode = 0;
    int statusIdx = -1;
    Label lblStatus;
    AppleBar bar;
    CoinsField coins;
    string[] statuses = { "загружаем пельмени...", "подключаем биржу Pelnex...", "будим ДрШирака...", "калибруем лень...", "запускаем рынок..." };

    public SplashForm()
    {
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(560, 380);
        BackColor = Color.White;
        DoubleBuffered = true;
        Opacity = 0;
        Region = new Region(Ui.Round(new Rectangle(0, 0, Width, Height), 30));

        coins = new CoinsField(14, ClientSize.Width, ClientSize.Height);

        Controls.Add(Ui.Lbl("😴", 0, 44, 560, 104, 52F, Color.FromArgb(29, 29, 31), true));
        Label title = Ui.Lbl("SleepSim", 0, 146, 560, 48, 28F, Color.FromArgb(29, 29, 31), true);
        title.Font = new Font("Segoe UI Semibold", 28F);
        Controls.Add(title);
        Controls.Add(Ui.Lbl("симулятор сна студента ДрШирака Чебупели", 0, 196, 560, 24, 10F, Color.FromArgb(110, 110, 115), true));
        lblStatus = Ui.Lbl("готовим общагу...", 0, 284, 560, 22, 9F, Color.FromArgb(140, 140, 146), true);
        lblStatus.Font = new Font("Segoe UI", 9F, FontStyle.Italic);
        Controls.Add(lblStatus);
        Controls.Add(Ui.Lbl("v1.2", 0, 330, 560, 20, 8F, Color.FromArgb(170, 170, 175), true));

        bar = new AppleBar();
        bar.Bounds = new Rectangle(90, 246, 380, 24);
        bar.TrackC = Color.FromArgb(232, 232, 237);
        bar.FillC = Color.FromArgb(10, 132, 255);
        Controls.Add(bar);

        Click += delegate { if (mode == 1) progress = 105; };
        Ui.Drag(this);

        tm = new Timer(); tm.Interval = 30; tm.Tick += Tick; tm.Start();
    }

    void Tick(object sender, EventArgs e)
    {
        if (mode == 0)
        {
            Opacity += 0.06;
            if (Opacity >= 1.0) { Opacity = 1.0; mode = 1; }
        }
        else if (mode == 1)
        {
            progress += 1.35;
            if (progress > 104) progress = 104;
            bar.Set(Math.Min(100, progress));
            int idx = (int)(progress / 22);
            if (idx > statuses.Length - 1) idx = statuses.Length - 1;
            if (idx != statusIdx) { statusIdx = idx; lblStatus.Text = statuses[idx]; }
            if (progress >= 104) mode = 2;
        }
        else
        {
            Opacity -= 0.07;
            if (Opacity <= 0.02) { tm.Stop(); Close(); return; }
        }
        coins.Step(ClientSize.Width, ClientSize.Height);
        Invalidate();
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        using (LinearGradientBrush lb = new LinearGradientBrush(ClientRectangle, Color.White, Color.FromArgb(242, 242, 247), LinearGradientMode.Vertical))
            g.FillRectangle(lb, ClientRectangle);
        coins.Draw(g);
    }
}

// ==================== КАК ИГРАТЬ ====================
public class RulesForm : Form
{
    const string RULES =
"🎯  ЦЕЛЬ\n" +
"Продержись как можно больше дней: спать, жрать пельмени, торговать криптой и каждые 7 дней сдавать сессию. Провалил экзамен — отчисление.\n\n" +
"☀️  ДЕНЬ\n" +
"•  🏫 Пары: +12📚 знаний, но −15⚡ сил.\n" +
"•  🍜 Столовка: пельмени возвращают сытость.\n" +
"•  🛴 Подработка: +400..700₽, но усталость.\n" +
"•  📱 Мемы: дофамин. Иногда залипёшь на 3 часа.\n\n" +
"🌙  НОЧЬ — вся магия тут\n" +
"•  Каждое действие = 1 час. Время: 23:00 → 07:00.\n" +
"•  📱 Залипнуть в телефон: торгуй криптой, рынок слегка шевелится.\n" +
"•  😴 Закрыть глаза: шанс уснуть растёт с усталостью. Уснул — проспишь до утра.\n" +
"•  Наутро рынок решает: новости двигают цены от −25% до +120%.\n" +
"•  Не спал вообще? Зомби-утро: настроению очень больно.\n\n" +
"📈  КРИПТА\n" +
"•  4 монеты: BTC, ETH, ДожеЧебупель, ШиракКоин.\n" +
"•  Продал дороже средней покупки — профит. Дешевле — боль.\n" +
"•  Мама иногда присылает переводы. Не сливай их весь в SHRK. (шутка. или нет)\n\n" +
"🎓  СЕССИЯ\n" +
"Утром каждого 7-го дня — экзамен. Нужно 50📚. Сдал — бонус. Провал — 💀 ОТЧИСЛЕНИЕ.\n\n" +
"💡  СОВЕТЫ\n" +
"•  Стрик сна 3+ ночи — достижение.\n" +
"•  Днём рынок спит: вся движуха ночью.\n" +
"•  'Всё наличкой' на дне рынка — путь к киту общежития.";

    public RulesForm()
    {
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.CenterParent;
        ClientSize = new Size(520, 600);
        BackColor = Color.White;
        DoubleBuffered = true;
        Region = new Region(Ui.Round(new Rectangle(0, 0, Width, Height), 26));

        Label title = Ui.Lbl("📖  Как играть", 0, 16, 520, 34, 17F, Color.FromArgb(29, 29, 31), true);
        title.Font = new Font("Segoe UI Semibold", 17F);
        Controls.Add(title);

        Panel scroll = new Panel();
        scroll.Location = new Point(30, 60);
        scroll.Size = new Size(460, 466);
        scroll.AutoScroll = true;
        scroll.BackColor = Color.White;
        Controls.Add(scroll);

        Label rules = new Label();
        rules.Text = RULES;
        rules.Font = new Font("Segoe UI", 9.5F);
        rules.ForeColor = Color.FromArgb(50, 50, 55);
        rules.AutoSize = true;
        rules.MaximumSize = new Size(436, 0);
        rules.Location = new Point(8, 6);
        scroll.Controls.Add(rules);

        AppleButton ok = new AppleButton();
        ok.Text = "Понятно, погнали";
        ok.Bounds = new Rectangle(160, 540, 200, 44);
        ok.BaseC = Color.FromArgb(10, 132, 255);
        ok.ForeColor = Color.White;
        ok.Font = new Font("Segoe UI Semibold", 11F);
        ok.Radius = 22;
        ok.Click += delegate { Close(); };
        Controls.Add(ok);

        Ui.Drag(this); Ui.Drag(title);
    }
}

// ==================== ГЛАВНОЕ МЕНЮ ====================
public class MenuForm : Form
{
    Timer tm;
    CoinsField coins;

    public MenuForm()
    {
        Text = "SleepSim";
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(560, 620);
        BackColor = Color.FromArgb(245, 245, 247);
        DoubleBuffered = true;
        Region = new Region(Ui.Round(new Rectangle(0, 0, Width, Height), 30));

        coins = new CoinsField(18, ClientSize.Width, ClientSize.Height);
        tm = new Timer(); tm.Interval = 33;
        tm.Tick += delegate { coins.Step(ClientSize.Width, ClientSize.Height); Invalidate(); };
        tm.Start();

        Controls.Add(Ui.Lbl("😴", 0, 42, 560, 110, 54F, Color.FromArgb(29, 29, 31), true));
        Label title = Ui.Lbl("SleepSim", 0, 150, 560, 52, 30F, Color.FromArgb(29, 29, 31), true);
        title.Font = new Font("Segoe UI Semibold", 30F);
        Controls.Add(title);
        Controls.Add(Ui.Lbl("студент  •  пельмени  •  крипта  •  сон", 0, 204, 560, 24, 10.5F, Color.FromArgb(110, 110, 115), true));

        AppleButton bPlay = MkBtn("▶    Играть", 120, 272, 320, 54, Color.FromArgb(10, 132, 255), Color.White, 13F);
        bPlay.Click += delegate { Play(); };
        AppleButton bRules = MkBtn("📖    Как играть", 120, 342, 320, 50, Color.FromArgb(229, 229, 234), Color.FromArgb(29, 29, 31), 11.5F);
        bRules.Click += delegate { new RulesForm().ShowDialog(this); };
        AppleButton bExit = MkBtn("🚪    Выход", 120, 408, 320, 50, Color.FromArgb(255, 59, 48), Color.White, 11.5F);
        bExit.Click += delegate { Close(); };

        Controls.Add(Ui.Lbl("v1.2  •  ДрШирак Чебупели inc.  •  биржа Pelnex", 0, 556, 560, 22, 8.5F, Color.FromArgb(150, 150, 155), true));

        Ui.Drag(this);
    }

    Label MkLbl(string t, int x, int y, int w, int h, float size, Color col)
    {
        Label l = Ui.Lbl(t, x, y, w, h, size, col, true);
        Controls.Add(l);
        return l;
    }

    AppleButton MkBtn(string t, int x, int y, int w, int h, Color baseC, Color foreC, float size)
    {
        AppleButton b = new AppleButton();
        b.Text = t;
        b.Bounds = new Rectangle(x, y, w, h);
        b.BaseC = baseC;
        b.ForeColor = foreC;
        b.Font = new Font("Segoe UI Semibold", size);
        b.Radius = h / 2;
        Controls.Add(b);
        return b;
    }

    void Play()
    {
        GameForm g = new GameForm();
        g.FormClosed += delegate { Show(); Activate(); };
        Hide();
        g.Show();
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        using (LinearGradientBrush lb = new LinearGradientBrush(ClientRectangle, Color.White, Color.FromArgb(240, 240, 245), LinearGradientMode.Vertical))
            g.FillRectangle(lb, ClientRectangle);
        coins.Draw(g);
    }
}

// ==================== ИГРА ====================
public class GameForm : Form
{
    // ===== СОСТОЯНИЕ =====
    Random rnd = new Random();
    int day = 1;
    bool isNight = false;
    int nightHour = 0;
    bool asleep = false;
    int sleptHours = 0;
    int sleepStreak = 0;
    double money = 1000;
    double energy = 80, satiety = 70, mood = 60, knowledge = 10;
    List<Coin> coins = new List<Coin>();
    List<MarketEvent> marketEvents = new List<MarketEvent>();
    HashSet<string> achievements = new HashSet<string>();
    string lastNews = "";
    int selIdx = 0;

    // ===== ТЕМА / АНИМАЦИИ =====
    Color cWinBg, cCard, cLine, cTxt, cSub, cTrack, cLogBg, cLogFg, cNews, cMoney;
    Color tWinBg, tCard, tLine, tTxt, tSub, tTrack, tLogBg, tLogFg, tNews, tMoney;
    double moneyFlash, phase, lastMoney;
    Timer animTm;
    CoinsField bgCoins;
    double tipCnt;
    int tipIdx = 0;
    string[] tips = {
        "💡 Совет: не спи всю ночь — зомби-утро бьёт по настроению.",
        "💡 ШиракКоин — самый волатильный. Купи на дне, продай на хайпе.",
        "💡 Мама любит переводы. Не трать их весь на DOGE.",
        "💡 50📚 к утру 7-го дня — и сессия твоя.",
        "💡 Стрик сна 3+ ночи = достижение и заряд бодрости.",
        "💡 Ночная доставка пельменей спасёт сытость посреди ночи.",
        "💡 Днём рынок спит. Вся движуха — ночью.",
        "💡 'Всё наличкой' на дне рынка — путь к киту общежития."
    };

    // ===== КОНТРОЛЫ =====
    Card headerCard, statsCard, actionsCard, phoneCard, newsCard, logCard;
    Label capStatus, capStats, capActions, capPhone, capLog;
    Label lblDay, lblMoney, lblStreak, lblNews, lblTip;
    Label lblPrice, lblOwned, lblAvg;
    Label[] pf = new Label[4];
    Label pfTotal;
    AppleBar bEnergy, bSatiety, bMood, bKnowledge;
    FlowLayoutPanel flow;
    AppleButton[] chips = new AppleButton[4];
    AppleButton btnPelmeni;
    ChartBox chart;
    ListBox logBox;
    Panel gameOver;
    Label lblGO;
    AppleButton btnRestart;

    public GameForm()
    {
        Text = "😴 SleepSim — ДрШирак Чебупели";
        ClientSize = new Size(1064, 716);
        FormBorderStyle = FormBorderStyle.FixedSingle;
        MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        Font = new Font("Segoe UI", 9F);
        DoubleBuffered = true;

        SetTheme(false);
        cWinBg = tWinBg; cCard = tCard; cLine = tLine; cTxt = tTxt; cSub = tSub;
        cTrack = tTrack; cLogBg = tLogBg; cLogFg = tLogFg; cNews = tNews; cMoney = tMoney;
        BackColor = cWinBg;

        bgCoins = new CoinsField(12, ClientSize.Width, ClientSize.Height);
        BuildUI();
        InitGame();

        animTm = new Timer(); animTm.Interval = 30; animTm.Tick += AnimTick; animTm.Start();
    }

    void SetTheme(bool n)
    {
        if (n)
        {
            tWinBg = Color.FromArgb(22, 22, 24);
            tCard = Color.FromArgb(44, 44, 46);
            tLine = Color.FromArgb(58, 58, 60);
            tTxt = Color.FromArgb(245, 245, 247);
            tSub = Color.FromArgb(152, 152, 157);
            tTrack = Color.FromArgb(58, 58, 60);
            tLogBg = Color.FromArgb(35, 35, 37);
            tLogFg = Color.FromArgb(232, 232, 237);
            tNews = Color.FromArgb(255, 214, 10);
            tMoney = Color.FromArgb(48, 209, 88);
        }
        else
        {
            tWinBg = Color.FromArgb(242, 242, 247);
            tCard = Color.White;
            tLine = Color.FromArgb(229, 229, 234);
            tTxt = Color.FromArgb(29, 29, 31);
            tSub = Color.FromArgb(134, 134, 139);
            tTrack = Color.FromArgb(232, 232, 237);
            tLogBg = Color.FromArgb(250, 250, 252);
            tLogFg = Color.FromArgb(29, 29, 31);
            tNews = Color.FromArgb(255, 59, 48);
            tMoney = Color.FromArgb(52, 199, 89);
        }
    }

    // ==================== ИНТЕРФЕЙС ====================
    void BuildUI()
    {
        // ---- левая колонка ----
        headerCard = new Card(); headerCard.Bounds = new Rectangle(20, 20, 470, 86); Controls.Add(headerCard);
        capStatus = Ui.Lbl("СТАТУС СТУДЕНТА", 18, 8, 240, 16, 8F, Color.Gray, false);
        capStatus.Font = new Font("Segoe UI Semibold", 8F);
        capStatus.TextAlign = ContentAlignment.MiddleLeft;
        headerCard.Controls.Add(capStatus);

        AppleButton btnMenu = new AppleButton();
        btnMenu.Text = "🏠  Меню";
        btnMenu.Bounds = new Rectangle(366, 8, 86, 26);
        btnMenu.BaseC = Color.FromArgb(142, 142, 147);
        btnMenu.ForeColor = Color.White;
        btnMenu.Font = new Font("Segoe UI Semibold", 8.5F);
        btnMenu.Radius = 9;
        btnMenu.Click += delegate { Close(); };
        headerCard.Controls.Add(btnMenu);

        lblDay = Ui.Lbl("", 18, 30, 240, 24, 11.5F, Color.Black, false);
        lblDay.Font = new Font("Segoe UI Semibold", 11.5F);
        lblDay.TextAlign = ContentAlignment.MiddleLeft;
        headerCard.Controls.Add(lblDay);

        lblMoney = Ui.Lbl("", 240, 26, 212, 34, 15F, Color.Green, false);
        lblMoney.Font = new Font("Segoe UI Semibold", 15F);
        lblMoney.TextAlign = ContentAlignment.MiddleRight;
        headerCard.Controls.Add(lblMoney);

        lblStreak = Ui.Lbl("", 18, 56, 340, 22, 9F, Color.Gray, false);
        lblStreak.TextAlign = ContentAlignment.MiddleLeft;
        headerCard.Controls.Add(lblStreak);

        statsCard = new Card(); statsCard.Bounds = new Rectangle(20, 120, 470, 158); Controls.Add(statsCard);
        capStats = Ui.Lbl("ПОКАЗАТЕЛИ", 18, 8, 240, 16, 8F, Color.Gray, false);
        capStats.Font = new Font("Segoe UI Semibold", 8F);
        capStats.TextAlign = ContentAlignment.MiddleLeft;
        statsCard.Controls.Add(capStats);

        bEnergy = MkBar("⚡  Энергия", 18, 32);
        bSatiety = MkBar("🍖  Сытость", 18, 62);
        bMood = MkBar("😊  Настроение", 18, 92);
        bKnowledge = MkBar("📚  Знания", 18, 122);

        actionsCard = new Card(); actionsCard.Bounds = new Rectangle(20, 292, 470, 348); Controls.Add(actionsCard);
        capActions = Ui.Lbl("ДЕЙСТВИЯ", 18, 8, 240, 16, 8F, Color.Gray, false);
        capActions.Font = new Font("Segoe UI Semibold", 8F);
        capActions.TextAlign = ContentAlignment.MiddleLeft;
        actionsCard.Controls.Add(capActions);

        flow = new FlowLayoutPanel();
        flow.Location = new Point(12, 30);
        flow.Size = new Size(446, 308);
        flow.BorderStyle = BorderStyle.None;
        actionsCard.Controls.Add(flow);

        lblTip = Ui.Lbl(tips[0], 24, 650, 460, 44, 9F, Color.Gray, false);
        lblTip.Font = new Font("Segoe UI", 9F, FontStyle.Italic);
        lblTip.TextAlign = ContentAlignment.MiddleLeft;
        Controls.Add(lblTip);

        // ---- правая колонка: телефон ----
        phoneCard = new Card(); phoneCard.Bounds = new Rectangle(506, 20, 538, 452); Controls.Add(phoneCard);
        capPhone = Ui.Lbl("📱  ТЕЛЕФОН • PELNEX  •  ДНЁМ РЫНОК СПИТ", 18, 10, 480, 16, 8F, Color.Gray, false);
        capPhone.Font = new Font("Segoe UI Semibold", 8F);
        capPhone.TextAlign = ContentAlignment.MiddleLeft;
        phoneCard.Controls.Add(capPhone);

        string[] tk = { "BTC", "ETH", "DOGE", "SHRK" };
        for (int i = 0; i < 4; i++)
        {
            int idx = i;
            AppleButton b = new AppleButton();
            b.Text = tk[i];
            b.Bounds = new Rectangle(18 + i * 124, 36, 118, 32);
            b.Radius = 10;
            b.Font = new Font("Segoe UI Semibold", 9.5F);
            b.Click += delegate { selIdx = idx; UpdatePhone(); };
            phoneCard.Controls.Add(b);
            chips[i] = b;
        }

        lblPrice = Ui.Lbl("", 18, 76, 246, 20, 9.5F, Color.Black, false);
        lblPrice.TextAlign = ContentAlignment.MiddleLeft;
        phoneCard.Controls.Add(lblPrice);
        lblOwned = Ui.Lbl("", 18, 100, 246, 20, 9.5F, Color.Black, false);
        lblOwned.TextAlign = ContentAlignment.MiddleLeft;
        phoneCard.Controls.Add(lblOwned);
        lblAvg = Ui.Lbl("", 18, 124, 246, 20, 9.5F, Color.Black, false);
        lblAvg.TextAlign = ContentAlignment.MiddleLeft;
        phoneCard.Controls.Add(lblAvg);

        chart = new ChartBox();
        chart.Bounds = new Rectangle(268, 72, 220, 160);
        chart.GetCoin = SelectedCoin;
        phoneCard.Controls.Add(chart);

        AppleButton b1 = MkPhoneBtn("Купить 100₽", 18, 240, 118, 34, Color.FromArgb(10, 132, 255), delegate { Buy(100); });
        AppleButton b2 = MkPhoneBtn("Купить 500₽", 142, 240, 118, 34, Color.FromArgb(10, 132, 255), delegate { Buy(500); });
        AppleButton b3 = MkPhoneBtn("Всё наличкой", 266, 240, 118, 34, Color.FromArgb(88, 86, 214), delegate { Buy(money); });
        AppleButton b4 = MkPhoneBtn("Продать всё", 390, 240, 112, 34, Color.FromArgb(255, 59, 48), delegate { SellAll(); });
        btnPelmeni = MkPhoneBtn("🥟  Доставка пельменей 300₽", 18, 282, 300, 34, Color.FromArgb(255, 149, 0), delegate { DeliverPelmeni(); });

        for (int i = 0; i < 4; i++)
        {
            pf[i] = new Label();
            pf[i].Bounds = new Rectangle(18, 324 + i * 24, 500, 22);
            pf[i].Font = new Font("Segoe UI", 9F);
            pf[i].TextAlign = ContentAlignment.MiddleLeft;
            phoneCard.Controls.Add(pf[i]);
        }
        pfTotal = new Label();
        pfTotal.Bounds = new Rectangle(18, 420, 500, 24);
        pfTotal.Font = new Font("Segoe UI Semibold", 9.5F);
        pfTotal.TextAlign = ContentAlignment.MiddleLeft;
        phoneCard.Controls.Add(pfTotal);

        // ---- новости ----
        newsCard = new Card(); newsCard.Bounds = new Rectangle(506, 486, 538, 52); Controls.Add(newsCard);
        lblNews = Ui.Lbl("", 16, 4, 506, 44, 9.5F, Color.Red, false);
        lblNews.Font = new Font("Segoe UI", 9.5F, FontStyle.Italic);
        lblNews.TextAlign = ContentAlignment.MiddleLeft;
        newsCard.Controls.Add(lblNews);

        // ---- журнал ----
        logCard = new Card(); logCard.Bounds = new Rectangle(506, 552, 538, 144); Controls.Add(logCard);
        capLog = Ui.Lbl("ЖУРНАЛ СОБЫТИЙ", 18, 8, 240, 16, 8F, Color.Gray, false);
        capLog.Font = new Font("Segoe UI Semibold", 8F);
        capLog.TextAlign = ContentAlignment.MiddleLeft;
        logCard.Controls.Add(capLog);

        logBox = new ListBox();
        logBox.Bounds = new Rectangle(12, 30, 514, 102);
        logBox.IntegralHeight = false;
        logBox.HorizontalScrollbar = true;
        logBox.BorderStyle = BorderStyle.None;
        logCard.Controls.Add(logBox);

        // ---- экран отчисления ----
        gameOver = new Panel();
        gameOver.Bounds = new Rectangle(0, 0, ClientSize.Width, ClientSize.Height);
        gameOver.BackColor = Color.FromArgb(24, 24, 26);
        gameOver.Visible = false;
        btnRestart = new AppleButton();
        btnRestart.Text = "🔁   Начать новую жизнь";
        btnRestart.Bounds = new Rectangle((ClientSize.Width - 260) / 2, ClientSize.Height - 96, 260, 48);
        btnRestart.BaseC = Color.FromArgb(10, 132, 255);
        btnRestart.ForeColor = Color.White;
        btnRestart.Font = new Font("Segoe UI Semibold", 11.5F);
        btnRestart.Radius = 24;
        btnRestart.Click += delegate { gameOver.Visible = false; InitGame(); };
        lblGO = new Label();
        lblGO.Dock = DockStyle.Fill;
        lblGO.TextAlign = ContentAlignment.MiddleCenter;
        lblGO.Font = new Font("Segoe UI Semibold", 14F);
        lblGO.ForeColor = Color.White;
        gameOver.Controls.Add(btnRestart);
        gameOver.Controls.Add(lblGO);
        Controls.Add(gameOver);
    }

    AppleBar MkBar(string caption, int x, int y)
    {
        AppleBar b = new AppleBar();
        b.Text = caption;
        b.Bounds = new Rectangle(x, y, 434, 24);
        b.FillC = Color.FromArgb(52, 199, 89);
        statsCard.Controls.Add(b);
        return b;
    }

    AppleButton MkPhoneBtn(string text, int x, int y, int w, int h, Color baseC, EventHandler onClick)
    {
        AppleButton b = new AppleButton();
        b.Text = text;
        b.Bounds = new Rectangle(x, y, w, h);
        b.BaseC = baseC;
        b.ForeColor = Color.White;
        b.Font = new Font("Segoe UI Semibold", 9F);
        b.Radius = 10;
        b.Click += onClick;
        phoneCard.Controls.Add(b);
        return b;
    }

    // ==================== СТАРТ ====================
    void InitGame()
    {
        day = 1; isNight = false; nightHour = 0; asleep = false; sleptHours = 0;
        sleepStreak = 0; money = 1000; lastMoney = 0;
        energy = 80; satiety = 70; mood = 60; knowledge = 10;
        selIdx = 0;
        achievements.Clear();
        lastNews = "Рынок спокоен. Пока что.";

        coins = new List<Coin>();
        coins.Add(new Coin { Ticker = "BTC", Name = "Битчоин", Price = 45000, ChartColor = Color.FromArgb(255, 159, 10) });
        coins.Add(new Coin { Ticker = "ETH", Name = "Эфир", Price = 3000, ChartColor = Color.FromArgb(191, 90, 242) });
        coins.Add(new Coin { Ticker = "DOGE", Name = "ДожеЧебупель", Price = 7.5, ChartColor = Color.FromArgb(255, 214, 10) });
        coins.Add(new Coin { Ticker = "SHRK", Name = "ШиракКоин", Price = 1.5, ChartColor = Color.FromArgb(48, 209, 88) });

        foreach (Coin c in coins)
        {
            double p = c.Price;
            for (int i = 0; i < 20; i++)
            {
                p = Math.Max(0.01, p * (1 + (rnd.NextDouble() - 0.5) * 0.06));
                c.History.Add(p);
            }
            c.Price = p;
        }

        marketEvents = new List<MarketEvent>
        {
            new MarketEvent("Илон Маск выложил мем с Чебупелем", "DOGE", 30, 80),
            new MarketEvent("Китай в 37-й раз запретил крипту", null, -20, -8),
            new MarketEvent("ДрШирак анонсировал апгрейд ШиракКоина", "SHRK", 40, 120),
            new MarketEvent("В общаге нашли майнинг-ферму из 4 ноутбуков", null, -18, -5),
            new MarketEvent("Бабки у подъезда начали скупать крипту", null, 8, 25),
            new MarketEvent("Курс рубля неожиданно окреп", null, -10, -3),
            new MarketEvent("SEC подала в суд на Чебупеля", "BTC", -25, -8),
            new MarketEvent("Кто-то снова купил пиццу за 10 000 BTC", "BTC", -15, -4),
            new MarketEvent("Эфир перешёл на доказательство пельменями", "ETH", 15, 45),
            new MarketEvent("Ночь тихая, рынок спит", null, -2, 3),
            new MarketEvent("Ширак твитнул 'TO THE MOON'", "SHRK", 20, 60),
            new MarketEvent("Биржу Pelnex взломали (опять)", null, -25, -10),
            new MarketEvent("Госдума хочет запретить сон — крипта в плюсе", null, 3, 12),
            new MarketEvent("Студенты массово слили депозиты на столовку", null, -12, -4),
            new MarketEvent("DOGE поставили в автоматы со снеками", "DOGE", 25, 70)
        };

        logBox.Items.Clear();
        Log("📖 Ты — студент ДрШирак Чебупель. Цель: спать, жрать пельмени, торговать криптой и сдавать сессию (каждые 7 дней).");
        Log("📖 Ночью рынок решает, кому завтра плакать. Не лягешь спать — не узнаешь.");
        Log("💵 Просыпаюсь в общаге. В кармане 1000₽ и большие планы.");
        UpdateUI();
    }

    // ==================== ДЕЙСТВИЯ ====================
    void AddAction(string text, Action onClick, bool enabled, Color accent)
    {
        AppleButton b = new AppleButton();
        b.Text = text;
        b.Size = new Size(424, 36);
        b.BaseC = accent;
        b.ForeColor = Color.White;
        b.AlignLeft = true;
        b.Radius = 10;
        b.Font = new Font("Segoe UI Semibold", 9F);
        b.Enabled = enabled;
        b.Margin = new Padding(3);
        b.Click += delegate { onClick(); };
        flow.Controls.Add(b);
    }

    void BuildActions()
    {
        flow.Controls.Clear();
        if (!isNight)
        {
            AddAction("🏫  Пойти на пары   (−15⚡ −10🍖 +12📚)", Act_Lectures, energy >= 15, Color.FromArgb(10, 132, 255));
            AddAction("🍜  Столовка: пельмени 150₽   (+40🍖)", Act_Eat, money >= 150, Color.FromArgb(255, 149, 0));
            AddAction("📱  Смотреть мемы   (+10😊 −5⚡)", Act_Memes, true, Color.FromArgb(175, 82, 222));
            AddAction("🛴  Подработка курьером   (+400..700₽ −20⚡)", Act_Work, energy >= 20, Color.FromArgb(52, 199, 89));
            AddAction("🏋️  Спортзал 200₽   (+10😊 −12⚡)", Act_Gym, money >= 200, Color.FromArgb(255, 45, 85));
            AddAction("😴  Лечь спать", GoToNight, true, Color.FromArgb(88, 86, 214));
        }
        else
        {
            AddAction("📱  Залипнуть в телефон (1 час)", NightPhone, true, Color.FromArgb(10, 132, 255));
            AddAction("😴  Закрыть глаза и уснуть (1 час)", NightTrySleep, true, Color.FromArgb(88, 86, 214));
            AddAction("⏰  Проснуться", WakeUp, asleep || nightHour >= 8, Color.FromArgb(255, 149, 0));
        }
    }

    void Act_Lectures()
    {
        energy -= 15; satiety -= 10; knowledge += 12; mood -= 5;
        string[] s = {
            "🏫 Отсидел пары. Препод что-то говорил про интегралы.",
            "🏫 Успел продать DOGE прямо на лекции. Профессор сделал вид, что не заметил.",
            "🏫 Пары стояли. Знания +12, вера в себя −1.",
            "🏫 Сосед списывал у тебя. Теперь вы оба на 12 умнее." };
        Log(s[rnd.Next(s.Length)]);
        AfterDayAction();
    }

    void Act_Eat()
    {
        money -= 150; satiety += 40; mood += 5; energy += 5;
        string[] s = { "🍜 Пельмени в столовке. Жизнь налаживается.", "🥟 Взял добавку. Повар подмигнул.", "🍽 Компот, пельмени, добро." };
        Log(s[rnd.Next(s.Length)]);
        AfterDayAction();
    }

    void Act_Memes()
    {
        energy -= 5; mood += 10;
        Log("📱 Листаю мемы. Дофамин получен.");
        if (rnd.NextDouble() < 0.25)
        {
            energy -= 12; satiety -= 10; mood += 5;
            Log("⚠️ ЗАЛИП НА 3 ЧАСА. Телефон прирос к руке. Время исчезло.");
        }
        AfterDayAction();
    }

    void Act_Work()
    {
        int pay = rnd.Next(400, 701) / 50 * 50;
        money += pay; energy -= 20; satiety -= 10; mood -= 10;
        string[] s = {
            "🛴 Катал заказы. Один клиент дал чай: 20₽ и совет 'Не покупай SHRK'.",
            "🛴 Пельменный развоз. Запах пельменей теперь с вами навсегда.",
            "📦 Курьерский день. Ноги болят, кошелёк улыбается." };
        Log(s[rnd.Next(s.Length)] + " +" + pay + "₽");
        AfterDayAction();
    }

    void Act_Gym()
    {
        money -= 200; mood += 10; energy -= 12; satiety -= 5;
        Log("🏋️ Спортзал. Даже мышцы слышали про крипту.");
        AfterDayAction();
    }

    void AfterDayAction()
    {
        energy = ClampD(energy); satiety = ClampD(satiety);
        mood = ClampD(mood); knowledge = ClampD(knowledge);
        if (energy <= 6)
        {
            Log("😵 Вырубился прямо на ходу. Кто-то донёс вас до кровати...");
            ForcedSleep(8);
            return;
        }
        if (satiety <= 4)
        {
            Log("🥴 Голодный обморок. Слава пельменям — рядом была столовка.");
            satiety = 15; mood -= 10; energy -= 15;
        }
        CheckAchievements();
        UpdateUI();
    }

    // ==================== НОЧЬ ====================
    void GoToNight()
    {
        isNight = true; nightHour = 0; asleep = false; sleptHours = 0;
        Log("🌙 23:00. Лёг в кровать. Телефон маняет...");
        UpdateUI();
    }

    string NightTime()
    {
        return ((23 + nightHour) % 24).ToString("00") + ":00";
    }

    string RandomDream()
    {
        string[] d = {
            "🌙 Сон: вы сдали сессию на 5... проснулись — это был кошмар.",
            "🌙 Снились пельмени, летающие над общагой.",
            "🌙 Кошмар: препод спрашивает, зачем вы перевели стипендию в SHRK.",
            "🌙 Снилось, что DOGE стоит 100₽. Красивый сон.",
            "🌙 Мама во сне: 'Ты жрал?'",
            "🌙 Снился Чебупель, летящий в ночи. Ничего не предвещало.",
            "🌙 Бесконечная очередь в столовку. Подошёл — закрылась.",
            "🌙 Во сне майнили биткоины. Проснулись — руки в проводах." };
        return d[rnd.Next(d.Length)];
    }

    string NightRumor()
    {
        Coin c = coins[rnd.Next(coins.Count)];
        bool up = rnd.Next(2) == 0;
        string[] r = {
            "🗣 слух с 4chan: " + c.Ticker + " завтра " + (up ? "ракетой 🚀" : "в пол 🕳"),
            "💬 анонимный кит пишет: " + c.Ticker + " — новый DOGE, верьте",
            "🤖 бот в чате общаги: кто не купил " + c.Ticker + ", тот не студент",
            "📢 слили скрин: ДрШирак якобы закупил " + c.Ticker };
        return r[rnd.Next(r.Length)];
    }

    void NightPhone()
    {
        if (nightHour >= 8) { Log("⏰ Уже 07:00! Время вставать."); UpdateUI(); return; }
        nightHour++;
        energy = ClampD(energy - 4);

        Coin c = coins[rnd.Next(coins.Count)];
        c.Price = Math.Max(0.01, c.Price * (1 + (rnd.NextDouble() - 0.5) * 0.04));
        c.History.Add(c.Price);
        if (c.History.Count > 500) c.History.RemoveAt(0);

        Log("📱 " + NightTime() + " — залипаю в телефон, график SHA-256 перед глазами.");
        if (rnd.NextDouble() < 0.10) Log(NightRumor());

        if (energy <= 4 && nightHour < 8)
        {
            Log("🔋 Телефон выпал из рук себе на лицо. Вырубился...");
            ForcedSleep(8 - nightHour);
        }
        CheckAchievements();
        UpdateUI();
    }

    void NightTrySleep()
    {
        if (nightHour >= 8) { Log("⏰ Уже 07:00! Время вставать."); UpdateUI(); return; }
        nightHour++;
        energy = ClampD(energy + 2);
        double chance = 0.25 + (100 - energy) / 160.0 + nightHour * 0.07 + (mood > 50 ? 0.05 : 0);
        if (rnd.NextDouble() < chance)
        {
            asleep = true;
            sleptHours = 8 - nightHour;
            Log("😴 " + NightTime() + " — уснул. Будильник проклят. Осталось спать " + sleptHours + " ч.");
        }
        else
        {
            string[] s = {
                "😿 Не спится. Мозг сам листает график BTC.",
                "😿 Сосед сверху затеял ремонт в 2 часа ночи.",
                "😿 Думал про сессию. Стало страшно.",
                "🛌 Ворочаюсь. Подушка как из бетона." };
            Log("😣 " + NightTime() + " — не уснул: " + s[rnd.Next(s.Length)]);
        }
        UpdateUI();
    }

    void ForcedSleep(int hours)
    {
        if (hours < 1) hours = 1;
        asleep = true;
        sleptHours = hours;
        nightHour = 8 - hours;
        if (nightHour < 0) nightHour = 0;
        Log("😴 Уснул принудительно на " + hours + " ч.");
        UpdateUI();
    }

    void WakeUp()
    {
        if (!isNight) return;
        if (!asleep && nightHour < 8) return;

        bool zombie = !asleep;
        int slept = asleep ? sleptHours : 0;
        isNight = false; asleep = false;

        energy = ClampD(energy + slept * 13);
        satiety = ClampD(satiety - 20);

        if (zombie)
        {
            mood = ClampD(mood - 15);
            Log("🧟 ЗОМБИ-УТРО: не спал вовсе. Глаза красные, мозг в оффлайне.");
            Unlock("Сова-стайл: утро без сна");
        }
        if (slept >= 6)
        {
            sleepStreak++;
            mood = ClampD(mood + 5);
            Log("✅ Здоровый сон (" + slept + " ч). Стрик: " + sleepStreak);
        }
        else
        {
            if (slept > 0) Log("😪 Спал всего " + slept + " ч. Стрик сна сброшен.");
            sleepStreak = 0;
        }
        if (slept >= 3 && !zombie) Log(RandomDream());

        if (rnd.NextDouble() < 0.25)
        {
            int tr = rnd.Next(3, 11) * 100;
            money += tr;
            string[] m = {
                "Мама перевела и спросила, ты вообще живой?",
                "Мама прислала перевод с пометкой 'НА ЕДУ, А НЕ НА КОИНЫ'",
                "Мама: 'Пельмени купил? Не отвечай, я знаю.'" };
            Log("📞 МАМА: +" + tr + "₽. " + m[rnd.Next(m.Length)]);
        }
        else if (rnd.NextDouble() < 0.25)
        {
            MorningEvent();
        }

        OvernightMarket();
        day++;
        Log("☀️ УТРО дня " + day + ". 💼 Портфель: " + PortfolioValue().ToString("0") +
            "₽ (P/L " + PortfolioProfit().ToString("+#;-#;0") + "₽)");
        Log("📰 " + lastNews);
        CheckAchievements();
        UpdateUI();

        if (day % 7 == 0) Exam();
    }

    void MorningEvent()
    {
        int r = rnd.Next(5);
        if (r == 0) { int f = rnd.Next(2) == 0 ? 50 : 100; money += f; Log("🔍 Нашёл в кармане " + f + "₽! Шанс 1 к 100, но он сработал."); }
        else if (r == 1) { money = Math.Max(0, money - 100); Log("🤝 Сосед занял 100₽ 'до стипухи'. Все знают, чем это кончается."); }
        else if (r == 2) { mood = ClampD(mood - 10); Log("👮 Комендантша устроила рейд по комнатам. Настроение −10."); }
        else if (r == 3) { energy = ClampD(energy + 10); Log("☀️ Выспался по-настоящему: солнце в окно, +10 энергии."); }
        else { Log("🚿 В душе не было горячей воды. Утро начинается не с кофе."); }
    }

    // ==================== РЫНОК ====================
    double RandPct(double min, double max)
    {
        return rnd.Next((int)min, (int)max + 1);
    }

    void OvernightMarket()
    {
        MarketEvent ev = marketEvents[rnd.Next(marketEvents.Count)];
        foreach (Coin c in coins)
        {
            double chg = (rnd.NextDouble() - 0.5) * 0.10;
            if (ev.Ticker == null) chg += RandPct(ev.MinPct, ev.MaxPct) / 100.0;
            else if (ev.Ticker == c.Ticker) chg += RandPct(ev.MinPct, ev.MaxPct) / 100.0;
            c.Price = Math.Max(0.01, c.Price * (1 + chg));
            c.History.Add(c.Price);
            if (c.History.Count > 500) c.History.RemoveAt(0);
        }
        string range;
        if (ev.MinPct > 0) range = "+" + ev.MinPct + "..+" + ev.MaxPct + "%";
        else if (ev.MaxPct < 0) range = ev.MinPct + ".." + ev.MaxPct + "%";
        else range = ev.MinPct + "..+" + ev.MaxPct + "%";
        lastNews = ev.Text + " (" + (ev.Ticker == null ? "весь рынок" : ev.Ticker) + " " + range + ")";
    }

    Coin SelectedCoin()
    {
        int i = selIdx;
        if (i < 0) i = 0;
        if (i >= coins.Count) i = coins.Count - 1;
        return coins[i];
    }

    void Buy(double rub)
    {
        Coin c = SelectedCoin();
        if (money < rub) rub = money;
        if (rub < 1) { Log("💸 Даже на рубль не хватает. Бедность студента."); return; }
        double qty = rub / c.Price;
        money -= rub;
        c.Amount += qty;
        c.Invested += rub;
        Log("🟢 Купил " + qty.ToString("0.####") + " " + c.Ticker + " за " + rub.ToString("0") +
            "₽ (курс " + c.Price.ToString("0.##") + "₽)");
        TradeSound();
        CheckAchievements();
        UpdateUI();
    }

    void SellAll()
    {
        Coin c = SelectedCoin();
        if (c.Amount <= 0) { Log("😐 Продавать нечего. Сначала купи."); return; }
        double proceeds = c.Value;
        double pl = c.Profit;
        double plPct = c.Invested > 0 ? pl / c.Invested * 100.0 : 0;
        money += proceeds;
        Log((pl >= 0 ? "🟢" : "🔴") + " Продал " + c.Amount.ToString("0.####") + " " + c.Ticker +
            " за " + proceeds.ToString("0") + "₽. P/L: " + pl.ToString("+#;-#;0") + "₽ (" +
            plPct.ToString("+#;-#;0") + "%)");
        if (plPct >= 100) Unlock("Лунный человек: +" + (int)plPct + "% на " + c.Ticker);
        if (plPct <= -50) Unlock("Дно рынка: продал " + c.Ticker + " в минус " + (int)(-plPct) + "%");
        c.Amount = 0; c.Invested = 0;
        TradeSound();
        CheckAchievements();
        UpdateUI();
    }

    void DeliverPelmeni()
    {
        if (money < 300) { Log("💸 Доставки не будет. Ложись спать голодным, философ."); return; }
        money -= 300; satiety = ClampD(satiety + 60); mood += 5;
        Log("🥟 Ночная доставка пельменей. Курьер уважил. +60 сытости.");
        UpdateUI();
    }

    double PortfolioValue() { return coins.Sum(x => x.Value); }
    double PortfolioProfit() { return coins.Sum(x => x.Profit); }

    // ==================== СЕССИЯ / КОНЕЦ ====================
    void Exam()
    {
        if (knowledge >= 50)
        {
            mood = ClampD(mood + 20);
            money += 500;
            knowledge = Math.Max(10, knowledge - 30);
            Log("🎓 ЭКЗАМЕН СДАН! Препод почти улыбнулся. Мама гордится (+500₽).");
        }
        else
        {
            Log("📉 ЭКЗАМЕН ПРОВАЛЕН. Знаний: " + knowledge + "/50. Деканат уже пишет приказ...");
            GameOver();
        }
    }

    void GameOver()
    {
        lblGO.Text = "💀  ВАС ОТЧИСЛИЛИ  💀\n\n" +
            "Дней выжито: " + day + "\n" +
            "Наличка: " + money.ToString("0") + "₽\n" +
            "Портфель: " + PortfolioValue().ToString("0") + "₽\n\n" +
            "Знания не спасли. Но крипта — может быть.\n(или нет)";
        gameOver.Visible = true;
        gameOver.BringToFront();
        btnRestart.BringToFront();
    }

    // ==================== ДОСТИЖЕНИЯ ====================
    void Unlock(string name)
    {
        if (achievements.Contains(name)) return;
        achievements.Add(name);
        Log("🏆 ДОСТИЖЕНИЕ: " + name);
    }

    void CheckAchievements()
    {
        if (coins.Any(x => x.Amount > 0)) Unlock("Первый шиткоин в портфеле");
        if (PortfolioValue() >= 10000) Unlock("Кит общежития: портфель 10 000₽");
        if (money + PortfolioValue() >= 1000000) Unlock("Крипто-миллионер: можно выходить в люди");
        if (money >= 50000) Unlock("Богатый студент: 50 000₽ налички");
        if (sleepStreak >= 3) Unlock("Организм в шоке: стрик сна 3 ночи");
    }

    // ==================== ЗВУК ====================
    void TradeSound()
    {
        Task.Run(delegate
        {
            try { Console.Beep(700, 80); Console.Beep(1100, 80); } catch { }
        });
    }

    // ==================== АНИМАЦИИ / ТЕМА ====================
    void AnimTick(object sender, EventArgs e)
    {
        phase += 0.09;
        cWinBg = Ui.Mix(cWinBg, tWinBg, 0.2);
        cCard = Ui.Mix(cCard, tCard, 0.2);
        cLine = Ui.Mix(cLine, tLine, 0.2);
        cTxt = Ui.Mix(cTxt, tTxt, 0.2);
        cSub = Ui.Mix(cSub, tSub, 0.2);
        cTrack = Ui.Mix(cTrack, tTrack, 0.2);
        cLogBg = Ui.Mix(cLogBg, tLogBg, 0.2);
        cLogFg = Ui.Mix(cLogFg, tLogFg, 0.2);
        cNews = Ui.Mix(cNews, tNews, 0.2);
        cMoney = Ui.Mix(cMoney, tMoney, 0.2);
        ApplyTheme();

        chart.Phase = phase;
        chart.Invalidate();

        if (moneyFlash > 0)
        {
            moneyFlash -= 0.06;
            if (moneyFlash < 0) moneyFlash = 0;
            lblMoney.ForeColor = Ui.Mix(cMoney, Color.White, moneyFlash * 0.85);
        }

        tipCnt++;
        if (tipCnt >= 280) { tipCnt = 0; tipIdx = (tipIdx + 1) % tips.Length; lblTip.Text = tips[tipIdx]; }

        bgCoins.Step(ClientSize.Width, ClientSize.Height);
        Invalidate();
    }

    void ApplyTheme()
    {
        BackColor = cWinBg;
        headerCard.BackColor = cCard; headerCard.BorderC = cLine; headerCard.Invalidate();
        statsCard.BackColor = cCard; statsCard.BorderC = cLine; statsCard.Invalidate();
        actionsCard.BackColor = cCard; actionsCard.BorderC = cLine; actionsCard.Invalidate();
        phoneCard.BackColor = cCard; phoneCard.BorderC = cLine; phoneCard.Invalidate();
        newsCard.BackColor = cCard; newsCard.BorderC = cLine; newsCard.Invalidate();
        logCard.BackColor = cCard; logCard.BorderC = cLine; logCard.Invalidate();

        capStatus.ForeColor = cSub; capStats.ForeColor = cSub; capActions.ForeColor = cSub;
        capPhone.ForeColor = cSub; capLog.ForeColor = cSub;
        lblDay.ForeColor = cTxt;
        lblStreak.ForeColor = cSub;
        lblMoney.ForeColor = Ui.Mix(cMoney, Color.White, moneyFlash * 0.85);
        lblPrice.ForeColor = cTxt; lblOwned.ForeColor = cTxt; lblAvg.ForeColor = cTxt;
        lblTip.ForeColor = cSub;
        lblNews.ForeColor = cNews;
        logBox.BackColor = cLogBg; logBox.ForeColor = cLogFg;

        bEnergy.TrackC = cTrack; bEnergy.ForeColor = cTxt; bEnergy.Invalidate();
        bSatiety.TrackC = cTrack; bSatiety.ForeColor = cTxt; bSatiety.Invalidate();
        bMood.TrackC = cTrack; bMood.ForeColor = cTxt; bMood.Invalidate();
        bKnowledge.TrackC = cTrack; bKnowledge.ForeColor = cTxt; bKnowledge.Invalidate();

        chart.TextC = cSub;
        UpdatePhone();
    }

    // ==================== ОБНОВЛЕНИЕ UI ====================
    double ClampD(double v) { if (v < 0) return 0; if (v > 100) return 100; return v; }

    void Log(string msg)
    {
        logBox.Items.Insert(0, "Д" + day + (isNight ? "🌙 " : "☀️ ") + msg);
        while (logBox.Items.Count > 150) logBox.Items.RemoveAt(logBox.Items.Count - 1);
    }

    void UpdatePhone()
    {
        if (coins.Count == 0) return;
        Coin c = SelectedCoin();
        lblPrice.Text = "Курс " + c.Ticker + ":  " + c.Price.ToString("0.####") + " ₽";
        lblOwned.Text = "В портфеле:  " + c.Amount.ToString("0.####") + " шт  (" + c.Value.ToString("0") + " ₽)";
        lblAvg.Text = "Средняя покупка:  " + (c.Amount > 0 ? c.AvgBuy.ToString("0.##") + " ₽" : "—");

        for (int i = 0; i < coins.Count; i++)
        {
            Coin k = coins[i];
            chips[i].BaseC = (i == selIdx) ? k.ChartColor : cTrack;
            chips[i].ForeColor = (i == selIdx) ? Color.White : cTxt;
            chips[i].Invalidate();

            string s = k.Ticker + "   " + k.Amount.ToString("0.####") + " шт  ≈  " + k.Value.ToString("0") + " ₽";
            if (k.Invested > 0)
            {
                double pct = k.Profit / k.Invested * 100.0;
                s += "    " + k.Profit.ToString("+#;-#;0") + " ₽ (" + pct.ToString("+#;-#;0") + "%)";
                pf[i].ForeColor = k.Profit >= 0 ? Color.FromArgb(52, 199, 89) : Color.FromArgb(255, 59, 48);
            }
            else { s += "    —"; pf[i].ForeColor = cSub; }
            pf[i].Text = s;
        }
        pfTotal.Text = "💼 Портфель: " + PortfolioValue().ToString("0") + " ₽      •      💰 Наличные: " + money.ToString("0") + " ₽";
        pfTotal.ForeColor = cTxt;
        btnPelmeni.Enabled = isNight;
    }

    void UpdateUI()
    {
        SetTheme(isNight);

        lblDay.Text = isNight
            ? "🌙 Ночь " + NightTime() + "   •   день " + day + (asleep ? "  •  спим 😴" : "  •  не спим 👀")
            : "☀️ День " + day + "   •   неделя " + ((day - 1) / 7 + 1);
        lblMoney.Text = "💰 " + money.ToString("0") + " ₽";
        if (Math.Abs(money - lastMoney) > 0.001) { moneyFlash = 1; lastMoney = money; }
        lblStreak.Text = "🔥 Стрик сна: " + sleepStreak + "   •   🏆 достижений: " + achievements.Count;

        bEnergy.Set(energy);
        bSatiety.Set(satiety);
        bMood.Set(mood);
        bKnowledge.Set(knowledge);

        lblNews.Text = "📰  " + lastNews;
        BuildActions();
        UpdatePhone();
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        e.Graphics.Clear(cWinBg);
        if (bgCoins != null) bgCoins.Draw(e.Graphics);
    }

    // ==================== ТОЧКА ВХОДА ====================
    public class Program
    {
        [STAThread]
        public static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            using (SplashForm sp = new SplashForm()) sp.ShowDialog();
            Application.Run(new MenuForm());
        }
    }
}
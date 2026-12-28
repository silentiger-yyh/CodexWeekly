using System;
using System.Windows;
using System.Windows.Input;
using Rectangle=System.Drawing.Rectangle;
namespace CodexWeekly
{
    internal sealed class PanelWindow : Window, IDesktopView
    {
        readonly Widget app;
        readonly Card card;
        readonly EdgePanel panel;
        bool pinned,dragging,finishing;
        public PanelWindow(Widget owner)
        {
            app=owner;
            System.Windows.Media.RenderOptions.ProcessRenderMode=System.Windows.Interop.RenderMode.SoftwareOnly;
            card=new Card();
            panel=new EdgePanel(card.Root);
            Title="Codex 周额度";
            WindowStyle=WindowStyle.None;
            ResizeMode=ResizeMode.NoResize;
            WindowStartupLocation=WindowStartupLocation.Manual;
            ShowActivated=false;
            ShowInTaskbar=false;
            AllowsTransparency=true;
            Background=System.Windows.Media.Brushes.Transparent;
            SizeToContent=SizeToContent.WidthAndHeight;
            Content=panel.Surface;
            card.SwitchMode.Click+=delegate {app.NextMode();};
            card.Refresh.Click+=delegate {app.Sync();};
            card.Exit.Click+=delegate {app.Quit();};
            panel.Handle.MouseEnter+=delegate {app.ExpandEdge(true,400);};
            panel.Handle.MouseLeftButtonDown+=delegate(object sender,MouseButtonEventArgs e) {
                e.Handled=true;app.ExpandEdge(true,900);
            };
            card.Root.MouseLeftButtonDown+=HandleClick;
            card.Root.MouseRightButtonUp+=delegate(object sender,MouseButtonEventArgs e) {
                e.Handled=true;Activate();app.ContextMenu();
            };
            KeyDown+=delegate(object sender,KeyEventArgs e) {
                if(e.Key==Key.F5)app.Sync();
                if(e.Key==Key.Escape)app.HideToTray();
            };
            Closed+=delegate {if(!finishing){finishing=true;app.Quit();}};
        }
        void HandleClick(object sender,MouseButtonEventArgs e)
        {
            if(e.ChangedButton!=MouseButton.Left)return;
            e.Handled=true;
            if(e.ClickCount==2){app.NextMode();return;}
            if(e.LeftButton!=MouseButtonState.Pressed)return;
            var before=Box;
            dragging=true;
            try{DragMove();}finally{dragging=false;}
            if(!finishing && IsVisible && before.Location!=Box.Location)app.FinishedMoving();
        }
        public bool ShownNow {get{return IsVisible;}}
        public bool Tucked {get{return panel.Tucked;}}
        public bool Interacting {get{return dragging || Mouse.Captured!=null;}}
        public Rectangle Box {get{return WindowFrame.Bounds(this);}}
        public double Scale {get{return WindowFrame.Scale(this);}}
        public void MoveTo(Rectangle r){WindowFrame.Position(this,r);}
        public void Prepare(WidgetMode layout,double x,double y,bool pin,bool motion)
        {
            card.SetBallAnimation(motion);
            card.SetMode(layout);
            Pin(pin);
            if(!IsVisible){Left=x;Top=y;Show();}
            UpdateLayout();
        }
        public void Pin(bool value){pinned=value;Topmost=pinned||Tucked;}
        public void Animate(bool value){card.SetBallAnimation(value);}
        public void SetTheme(OrbTheme value){card.SetTheme(value);}
        public void SetOrbSize(int percent)
        {
            double factor = OrbSize.Clamp(percent) / 100.0;
            card.Root.LayoutTransform = factor == 1 ? System.Windows.Media.Transform.Identity
                                                   : new System.Windows.Media.ScaleTransform(factor, factor);
            if (IsVisible) UpdateLayout();
        }
        public void Tuck(DockSide edge)
        {
            if(edge==DockSide.None)return;
            card.Suspend(true);
            Topmost=true;
            panel.Tuck(edge,true);
        }
        public void Expand(bool animate){panel.Expand(animate);card.Suspend(false);Topmost=pinned;}
        public void Reveal(){if(!IsVisible)Show();Activate();}
        public void Finish(){if(!finishing){finishing=true;Close();}}
        public string Draw(Quota q,DateTimeOffset now,bool busy,string warning,bool expired)
        {
            card.Draw(q,now,busy,warning,expired);
            if(Title!=card.Description)Title=card.Description;
            UpdateLayout();
            return card.Description;
        }
    }
}

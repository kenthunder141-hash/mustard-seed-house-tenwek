import { useState } from "react";
import { Activity, BedDouble, Bell, ChevronDown, ClipboardList, DoorOpen, HeartPulse, LayoutDashboard, Menu, Package, Search, Settings, ShieldCheck, Users, Wallet, ArrowUpRight, CircleHelp } from "lucide-react";

const modules = [
  { name: "Dashboard", icon: LayoutDashboard, group: "Workspace" },
  { name: "Gate Register", icon: DoorOpen, group: "Operations" },
  { name: "Reception Register", icon: ClipboardList, group: "Operations" },
  { name: "Bed Allocation", icon: BedDouble, group: "Operations" },
  { name: "Live Bed Tracker", icon: Activity, group: "Operations" },
  { name: "Welfare Monitoring", icon: HeartPulse, group: "Care" },
  { name: "Donations Register", icon: Wallet, group: "Care" },
  { name: "Departures & Handovers", icon: Package, group: "Care" },
  { name: "Staff & Access", icon: Users, group: "Administration" },
  { name: "Reports & Analytics", icon: ClipboardList, group: "Administration" },
  { name: "Audit Trail", icon: ShieldCheck, group: "Administration" },
  { name: "Settings", icon: Settings, group: "Administration" }
];

export default function App() {
  const [active, setActive] = useState("Dashboard");
  const [mobileOpen, setMobileOpen] = useState(false);
  const [search, setSearch] = useState("");
  const groups = ["Workspace", "Operations", "Care", "Administration"];
  return <div className="shell">
    <aside className={mobileOpen ? "sidebar open" : "sidebar"}>
      <div className="brand"><div className="brand-mark">M<span>✳</span></div><div><strong>Mustard Seed House</strong><small>TENWEK · OPERATIONS</small></div></div>
      <div className="workspace-label">HOUSE WORKSPACE <ChevronDown size={14}/></div>
      <nav>{groups.map(group => <div className="nav-group" key={group}><p>{group}</p>{modules.filter(m => m.group === group).map(m => <button key={m.name} onClick={() => {setActive(m.name);setMobileOpen(false)}} className={active === m.name ? "nav-link selected" : "nav-link"}><m.icon size={17}/><span>{m.name}</span></button>)}</div>)}</nav>
      <div className="sidebar-bottom"><div className="secure"><ShieldCheck size={17}/><span><b>Secure workspace</b><small>Access controls pending setup</small></span></div><button className="help"><CircleHelp size={17}/> Help & guidance</button><div className="profile"><div className="avatar">MS</div><span><b>House workspace</b><small>Staff access not configured</small></span><ChevronDown size={16}/></div></div>
    </aside>
    <main className="main">
      <header className="topbar"><button className="mobile-menu" onClick={() => setMobileOpen(!mobileOpen)}><Menu/></button><div className="crumb">Mustard Seed House <span>/</span> <b>{active}</b></div><div className="top-actions"><div className="search"><Search size={16}/><input value={search} onChange={e=>setSearch(e.target.value)} placeholder="Search workspace"/></div><button className="icon-button" aria-label="Notifications"><Bell size={18}/><i/></button><div className="top-avatar">MS</div></div></header>
      <section className="content">
        <div className="page-heading"><div><div className="eyebrow">MUSTARD SEED HOUSE · TENWEK</div><h1>{active === "Dashboard" ? "Good day. Welcome back." : active}</h1><p>Local Guest Management <span className="dot"/> Operational workspace</p></div><div className="date-chip">● &nbsp; System setup in progress</div></div>
        {active === "Dashboard" ? <>
          <div className="notice"><div className="notice-icon"><ShieldCheck size={20}/></div><div><b>Your workspace foundation is ready for configuration</b><p>This is a new system. Live registers, occupancy figures and notifications will appear after the secure database and staff access are connected.</p></div></div>
          <div className="section-title"><div><h2>House overview</h2><p>Live operational figures will be calculated from saved records.</p></div><span className="live-label">LIVE DATA · NOT CONNECTED</span></div>
          <div className="metrics">{[{label:"Guests in house",value:"—",hint:"Awaiting live records",icon:Users},{label:"Occupied spaces",value:"—",hint:"Bed register not connected",icon:BedDouble},{label:"Available spaces",value:"—",hint:"Bed register not connected",icon:DoorOpen},{label:"Pending handovers",value:"—",hint:"No register connected",icon:ClipboardList}].map(x=><article className="metric" key={x.label}><div className="metric-top"><span>{x.label}</span><x.icon size={18}/></div><strong>{x.value}</strong><small>{x.hint}</small></article>)}</div>
          <div className="lower-grid"><article className="panel"><div className="panel-head"><div><h3>Operational activity</h3><p>Recent events across the House</p></div><button className="text-button">View register <ArrowUpRight size={15}/></button></div><div className="empty"><div className="empty-icon"><Activity size={22}/></div><b>No activity recorded yet</b><span>Once registers are connected, authorised activity will appear here.</span></div></article><article className="panel"><div className="panel-head"><div><h3>Quick access</h3><p>Core operational areas</p></div></div><div className="quick-list">{modules.filter(m=>["Gate Register","Reception Register","Bed Allocation","Welfare Monitoring"].includes(m.name)).map(m=><button key={m.name} onClick={()=>setActive(m.name)}><m.icon size={18}/><span>{m.name}</span><ArrowUpRight size={15}/></button>)}</div></article></div>
        </> : <div className="module-placeholder"><div className="placeholder-icon"><Settings size={25}/></div><h2>{active} setup</h2><p>This module is awaiting its database tables, staff permissions and validated workflows. No sample records are displayed.</p><span>FOUNDATION STAGE</span></div>}
        <footer>Mustard Seed House Tenwek <span>·</span> Local Guest Management <span>·</span> Secure operations platform</footer>
      </section>
    </main>
  </div>;
}
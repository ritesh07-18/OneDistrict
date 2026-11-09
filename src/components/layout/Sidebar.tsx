import React from 'react';
import {
  LayoutDashboard,
  CalendarCheck,
  UserCheck,
  Users,
  UserSquare2,
  Tag,
  Wallet,
  Headphones,
  BarChart3,
  Map,
  Settings,
  LogOut,
  ChevronLeft,
  ChevronRight,
  Shield,
  X
} from 'lucide-react';
import { AdminRole } from '../../types';

interface SidebarProps {
  currentTab: string;
  onSelectTab: (tab: string) => void;
  onSignOut: () => void;
  collapsed: boolean;
  onToggleCollapse: () => void;
  isOpenMobile: boolean;
  onCloseMobile: () => void;
  currentRole: AdminRole;
  onChangeRole: (role: AdminRole) => void;
}

export const Sidebar: React.FC<SidebarProps> = ({
  currentTab,
  onSelectTab,
  onSignOut,
  collapsed,
  onToggleCollapse,
  isOpenMobile,
  onCloseMobile,
  currentRole,
  onChangeRole
}) => {
  const groups = [
    {
      group: 'OVERVIEW',
      items: [
        { id: 'overview', label: 'Overview', icon: LayoutDashboard },
      ]
    },
    {
      group: 'OPERATIONS',
      items: [
        { id: 'bookings', label: 'Bookings', icon: CalendarCheck },
        { id: 'verification', label: 'Partner Verification', icon: UserCheck },
        { id: 'partners', label: 'Partner Management', icon: Users },
        { id: 'customers', label: 'Customers', icon: UserSquare2 },
      ]
    },
    {
      group: 'BUSINESS',
      items: [
        { id: 'pricing', label: 'Service & Pricing', icon: Tag },
        { id: 'payments', label: 'Payments & Earnings', icon: Wallet },
        { id: 'support', label: 'Support & Complaints', icon: Headphones },
      ]
    },
    {
      group: 'INSIGHTS',
      items: [
        { id: 'analytics', label: 'Analytics', icon: BarChart3 },
        { id: 'heatmap', label: 'Heatmap', icon: Map },
      ]
    },
    {
      group: 'SYSTEM',
      items: [
        { id: 'settings', label: 'Settings', icon: Settings },
      ]
    }
  ];

  return (
    <>
      {/* Mobile Backdrop */}
      {isOpenMobile && (
        <div
          onClick={onCloseMobile}
          className="fixed inset-0 bg-slate-950/80 backdrop-blur-sm z-40 lg:hidden"
        />
      )}

      {/* Sidebar Container */}
      <aside className={`
        fixed lg:static inset-y-0 left-0 z-50 bg-[#0B1730] border-r border-[#26354B] text-white flex flex-col justify-between transition-all duration-300
        ${collapsed ? 'lg:w-20' : 'lg:w-64'}
        ${isOpenMobile ? 'w-64 translate-x-0' : '-translate-x-full lg:translate-x-0'}
      `}>
        {/* Top Branding */}
        <div>
          <div className="p-4 border-b border-[#26354B] flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="w-10 h-10 rounded-xl bg-[#245BDB] flex items-center justify-center font-black text-lg text-white shadow-lg shadow-blue-600/30 shrink-0">
                1D
              </div>
              {!collapsed && (
                <div className="overflow-hidden">
                  <h1 className="font-black text-base leading-none tracking-tight text-white">OneDistrict</h1>
                  <span className="text-[9px] font-extrabold text-[#FF7900] uppercase tracking-wider block mt-1">
                    CENTRAL OPERATIONS
                  </span>
                </div>
              )}
            </div>

            <button
              onClick={onCloseMobile}
              className="lg:hidden text-slate-400 hover:text-white p-1"
            >
              <X className="w-5 h-5" />
            </button>

            <button
              onClick={onToggleCollapse}
              className="hidden lg:flex text-slate-400 hover:text-white p-1.5 rounded-lg hover:bg-[#17243A] transition-colors"
              title={collapsed ? "Expand Sidebar" : "Collapse Sidebar"}
            >
              {collapsed ? <ChevronRight className="w-4 h-4" /> : <ChevronLeft className="w-4 h-4" />}
            </button>
          </div>

          {/* Navigation Links Grouped */}
          <nav className="p-3 space-y-4 overflow-y-auto max-h-[calc(100vh-210px)]">
            {groups.map((grp, gIdx) => (
              <div key={gIdx} className="space-y-1">
                {!collapsed && (
                  <p className="px-3 text-[10px] font-black text-slate-500 uppercase tracking-widest mb-1.5">
                    {grp.group}
                  </p>
                )}
                {grp.items.map((item) => {
                  const Icon = item.icon;
                  const active = currentTab === item.id;

                  return (
                    <button
                      key={item.id}
                      onClick={() => {
                        onSelectTab(item.id);
                        onCloseMobile();
                      }}
                      title={collapsed ? item.label : undefined}
                      className={`
                        w-full flex items-center gap-3 px-3 py-2.5 rounded-xl text-xs font-bold transition-all text-left group relative
                        ${active
                          ? 'bg-[#245BDB] text-white shadow-md shadow-blue-600/30'
                          : 'text-slate-400 hover:bg-[#17243A] hover:text-slate-200'}
                      `}
                    >
                      <Icon className={`w-4 h-4 shrink-0 ${active ? 'text-white' : 'text-slate-400 group-hover:text-white'}`} />
                      {!collapsed && <span className="truncate">{item.label}</span>}
                    </button>
                  );
                })}
              </div>
            ))}
          </nav>
        </div>

        {/* Bottom Section: Role Switcher & Logout */}
        <div className="p-3 border-t border-[#26354B] space-y-2 bg-[#080E1B]/50">
          {!collapsed && (
            <div className="px-2">
              <label className="block text-[9px] font-bold text-slate-500 uppercase mb-1">
                Active Admin Role
              </label>
              <select
                value={currentRole}
                onChange={(e) => onChangeRole(e.target.value as AdminRole)}
                className="w-full p-2 rounded-lg bg-[#17243A] border border-[#26354B] text-[11px] font-bold text-slate-200 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
              >
                <option value="super_admin">Super Admin (All Access)</option>
                <option value="ops_admin">Operations Admin</option>
                <option value="finance_admin">Finance Admin</option>
                <option value="support_admin">Support Admin</option>
              </select>
            </div>
          )}

          <button
            onClick={onSignOut}
            className={`
              w-full flex items-center gap-3 px-3 py-2 rounded-xl text-xs font-bold text-rose-400 hover:bg-rose-500/10 transition-colors
              ${collapsed ? 'justify-center' : ''}
            `}
            title={collapsed ? "Sign Out" : undefined}
          >
            <LogOut className="w-4 h-4 shrink-0" />
            {!collapsed && <span>Sign Out</span>}
          </button>
        </div>
      </aside>
    </>
  );
};

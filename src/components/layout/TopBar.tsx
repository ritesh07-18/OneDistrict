import React, { useState } from 'react';
import { Menu, Search, Bell, Calendar, User, ChevronDown, Check, X, Shield } from 'lucide-react';
import { useDataStore, LocalStore } from '../../data/store';
import { DateFilterRange, SearchResultItem } from '../../types';

interface TopBarProps {
  onOpenMobileSidebar: () => void;
  pageTitle: string;
  onNavigateTab: (tab: string) => void;
}

export const TopBar: React.FC<TopBarProps> = ({
  onOpenMobileSidebar,
  pageTitle,
  onNavigateTab
}) => {
  const store = useDataStore();
  const [searchQuery, setSearchQuery] = useState('');
  const [showSearchDropdown, setShowSearchDropdown] = useState(false);
  const [showNotifDropdown, setShowNotifDropdown] = useState(false);

  const searchResults: SearchResultItem[] = searchQuery.trim()
    ? LocalStore.searchGlobal(searchQuery)
    : [];

  const unreadCount = store.notifications.filter(n => !n.isRead).length;

  const handleResultClick = (item: SearchResultItem) => {
    onNavigateTab(item.linkTab);
    setShowSearchDropdown(false);
    setSearchQuery('');
  };

  return (
    <header className="bg-[#0B1730] border-b border-[#26354B] px-4 sm:px-6 py-3 flex items-center justify-between sticky top-0 z-30">
      {/* Left: Mobile Menu & Breadcrumbs */}
      <div className="flex items-center gap-3">
        <button
          onClick={onOpenMobileSidebar}
          className="lg:hidden p-2 rounded-lg hover:bg-[#17243A] text-slate-300"
        >
          <Menu className="w-5 h-5" />
        </button>

        <div>
          <div className="flex items-center gap-2 text-[10px] font-bold text-slate-500 uppercase">
            <span>Admin Operations</span>
            <span>/</span>
            <span className="text-[#3478F6]">{pageTitle}</span>
          </div>
          <h1 className="font-extrabold text-white text-sm sm:text-base leading-snug">
            {pageTitle}
          </h1>
        </div>
      </div>

      {/* Center & Right Actions */}
      <div className="flex items-center gap-3">
        {/* Universal Global Search */}
        <div className="relative hidden md:block w-64 lg:w-80">
          <div className="relative">
            <Search className="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              placeholder="Search bookings, partners, customers..."
              value={searchQuery}
              onChange={(e) => {
                setSearchQuery(e.target.value);
                setShowSearchDropdown(true);
              }}
              onFocus={() => setShowSearchDropdown(true)}
              className="w-full pl-9 pr-8 py-1.5 rounded-xl bg-[#111C30] border border-[#26354B] text-xs font-semibold text-white placeholder-slate-500 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
            />
            {searchQuery && (
              <button
                onClick={() => setSearchQuery('')}
                className="absolute right-2.5 top-1/2 -translate-y-1/2 text-slate-400 hover:text-white"
              >
                <X className="w-3.5 h-3.5" />
              </button>
            )}
          </div>

          {/* Universal Search Live Results Dropdown */}
          {showSearchDropdown && searchResults.length > 0 && (
            <div className="absolute top-full left-0 right-0 mt-2 bg-[#111C30] border border-[#26354B] rounded-2xl shadow-2xl p-2 z-50 space-y-1 max-h-80 overflow-y-auto">
              {searchResults.map((item) => (
                <button
                  key={item.id}
                  onClick={() => handleResultClick(item)}
                  className="w-full text-left p-2.5 rounded-xl hover:bg-[#17243A] transition-colors flex items-center justify-between text-xs"
                >
                  <div>
                    <p className="font-bold text-white">{item.title}</p>
                    <p className="text-[11px] text-slate-400">{item.subtitle}</p>
                  </div>
                  {item.badge && (
                    <span className="text-[9px] font-black px-2 py-0.5 rounded bg-blue-500/20 text-blue-400 uppercase">
                      {item.badge}
                    </span>
                  )}
                </button>
              ))}
            </div>
          )}
        </div>

        {/* Global Shared Date Filter */}
        <div className="relative">
          <select
            value={store.dateFilter}
            onChange={(e) => LocalStore.setDateFilter(e.target.value as DateFilterRange)}
            className="px-3 py-1.5 rounded-xl bg-[#111C30] border border-[#26354B] text-xs font-bold text-slate-200 focus:outline-none focus:ring-1 focus:ring-[#3478F6] cursor-pointer"
          >
            <option value="today">Today</option>
            <option value="yesterday">Yesterday</option>
            <option value="7d">Last 7 Days</option>
            <option value="30d">Last 30 Days</option>
            <option value="custom">Custom Range</option>
          </select>
        </div>

        {/* Notification Centre */}
        <div className="relative">
          <button
            onClick={() => setShowNotifDropdown(!showNotifDropdown)}
            className="p-2 rounded-xl bg-[#111C30] border border-[#26354B] text-slate-300 hover:text-white relative"
            title="Notifications"
          >
            <Bell className="w-4 h-4" />
            {unreadCount > 0 && (
              <span className="absolute -top-1 -right-1 w-4 h-4 rounded-full bg-[#FF7900] text-white text-[9px] font-black flex items-center justify-center">
                {unreadCount}
              </span>
            )}
          </button>

          {showNotifDropdown && (
            <div className="absolute right-0 top-full mt-2 w-80 bg-[#111C30] border border-[#26354B] rounded-2xl shadow-2xl p-4 z-50 space-y-3">
              <div className="flex items-center justify-between border-b border-[#26354B] pb-2">
                <span className="font-extrabold text-xs text-white uppercase">In-App Notifications</span>
                <button
                  onClick={() => LocalStore.clearNotifications()}
                  className="text-[10px] text-slate-400 hover:text-white font-bold"
                >
                  Clear All
                </button>
              </div>

              <div className="space-y-2 max-h-64 overflow-y-auto">
                {store.notifications.length === 0 ? (
                  <p className="text-xs text-slate-500 text-center py-4 font-semibold">No notifications</p>
                ) : (
                  store.notifications.map((n) => (
                    <div
                      key={n.id}
                      onClick={() => {
                        LocalStore.markNotificationRead(n.id);
                        onNavigateTab(n.linkTab);
                        setShowNotifDropdown(false);
                      }}
                      className={`p-2.5 rounded-xl border text-xs cursor-pointer transition-colors ${
                        n.isRead ? 'bg-[#0B1730] border-[#26354B] text-slate-400' : 'bg-[#17243A] border-[#3478F6]/40 text-white'
                      }`}
                    >
                      <p className="font-bold text-white mb-0.5">{n.title}</p>
                      <p className="text-[11px] text-slate-300">{n.message}</p>
                      <span className="text-[9px] text-slate-500 font-semibold block mt-1">{n.timestamp}</span>
                    </div>
                  ))
                )}
              </div>
            </div>
          )}
        </div>

        {/* Current Role Badge */}
        <div className="hidden sm:flex items-center gap-2 px-3 py-1.5 rounded-xl bg-[#111C30] border border-[#26354B]">
          <Shield className="w-3.5 h-3.5 text-[#3478F6]" />
          <span className="text-[11px] font-extrabold text-slate-300 uppercase tracking-wider">
            {store.currentRole.replace('_', ' ')}
          </span>
        </div>
      </div>
    </header>
  );
};

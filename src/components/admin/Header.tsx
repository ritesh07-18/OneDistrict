import React from 'react';
import { Menu, Search, Bell, User } from 'lucide-react';

interface HeaderProps {
  onOpenMobileSidebar: () => void;
  userEmail: string;
}

export const Header: React.FC<HeaderProps> = ({ onOpenMobileSidebar, userEmail }) => {
  return (
    <header className="bg-white border-b border-slate-200 px-4 sm:px-8 py-3.5 flex items-center justify-between sticky top-0 z-30">
      <div className="flex items-center gap-3">
        <button
          onClick={onOpenMobileSidebar}
          className="lg:hidden p-2 rounded-lg hover:bg-slate-100 text-slate-600"
        >
          <Menu className="w-5 h-5" />
        </button>

        <h1 className="font-extrabold text-slate-900 text-sm sm:text-base hidden sm:block">
          OneDistrict Central Operations Portal
        </h1>
      </div>

      <div className="flex items-center gap-4">
        {/* User Profile Badge */}
        <div className="flex items-center gap-2.5 px-3 py-1.5 rounded-xl bg-slate-50 border border-slate-200">
          <div className="w-7 h-7 rounded-lg bg-blue-600 text-white font-black text-xs flex items-center justify-center">
            {userEmail ? userEmail[0].toUpperCase() : 'A'}
          </div>
          <span className="text-xs font-bold text-slate-800 max-w-[140px] truncate">
            {userEmail || 'admin'}
          </span>
        </div>
      </div>
    </header>
  );
};

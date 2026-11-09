import React, { useState } from 'react';
import { Settings, Shield, Server, User, Bell, Lock } from 'lucide-react';

export const SettingsView: React.FC = () => {
  const [activeTab, setActiveTab] = useState<'profile' | 'general' | 'notifications' | 'security'>('profile');

  return (
    <div className="space-y-6 max-w-4xl">
      <div>
        <h1 className="text-2xl font-black text-slate-900 tracking-tight">Central Operations Settings</h1>
        <p className="text-xs font-medium text-slate-500">
          Admin account profile, notification parameters, and platform operational settings
        </p>
      </div>

      {/* Tabs */}
      <div className="bg-white p-2 rounded-2xl border border-slate-200/80 shadow-sm flex flex-wrap gap-2 text-xs font-bold">
        <button
          onClick={() => setActiveTab('profile')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'profile' ? 'bg-[#0B2463] text-white' : 'text-slate-600 hover:bg-slate-100'}`}
        >
          Admin Profile
        </button>
        <button
          onClick={() => setActiveTab('general')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'general' ? 'bg-[#0B2463] text-white' : 'text-slate-600 hover:bg-slate-100'}`}
        >
          General Settings
        </button>
        <button
          onClick={() => setActiveTab('notifications')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'notifications' ? 'bg-[#0B2463] text-white' : 'text-slate-600 hover:bg-slate-100'}`}
        >
          Notifications
        </button>
        <button
          onClick={() => setActiveTab('security')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'security' ? 'bg-[#0B2463] text-white' : 'text-slate-600 hover:bg-slate-100'}`}
        >
          Security
        </button>
      </div>

      {/* Settings Card Content */}
      <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-6">
        {activeTab === 'profile' && (
          <div className="space-y-4 text-xs">
            <h3 className="font-extrabold text-slate-900 text-sm">Super Admin Account Profile</h3>
            <div>
              <label className="font-bold text-slate-500 uppercase block mb-1">Admin Email</label>
              <input type="text" readOnly value="ritesh@onedistrict.in" className="w-full p-3 rounded-xl bg-slate-50 border font-mono font-bold" />
            </div>
            <div>
              <label className="font-bold text-slate-500 uppercase block mb-1">District Role</label>
              <input type="text" readOnly value="Central Operations Manager" className="w-full p-3 rounded-xl bg-slate-50 border font-bold" />
            </div>
          </div>
        )}

        {activeTab === 'general' && (
          <div className="space-y-4 text-xs">
            <h3 className="font-extrabold text-slate-900 text-sm">Operational Regional Parameters</h3>
            <div>
              <label className="font-bold text-slate-500 uppercase block mb-1">Primary District</label>
              <input type="text" readOnly value="Balrampur District, Uttar Pradesh" className="w-full p-3 rounded-xl bg-slate-50 border font-bold" />
            </div>
            <div>
              <label className="font-bold text-slate-500 uppercase block mb-1">Platform Commission Fee</label>
              <input type="text" readOnly value="15% Standard Partner Commission" className="w-full p-3 rounded-xl bg-slate-50 border font-bold" />
            </div>
          </div>
        )}

        {activeTab === 'notifications' && (
          <div className="space-y-4 text-xs">
            <h3 className="font-extrabold text-slate-900 text-sm">Push Notification Triggers</h3>
            <div className="space-y-2">
              <label className="flex items-center gap-2 font-bold text-slate-800">
                <input type="checkbox" defaultChecked className="rounded text-blue-600" />
                <span>Notify admin on new partner onboarding application</span>
              </label>
              <label className="flex items-center gap-2 font-bold text-slate-800">
                <input type="checkbox" defaultChecked className="rounded text-blue-600" />
                <span>Notify admin when a booking remains unassigned for 15+ minutes</span>
              </label>
            </div>
          </div>
        )}

        {activeTab === 'security' && (
          <div className="space-y-4 text-xs">
            <h3 className="font-extrabold text-slate-900 text-sm">Security & Access Control</h3>
            <p className="text-slate-500 font-medium leading-relaxed">
              Admin sessions are protected by Supabase Row Level Security (RLS) policies and authenticated via backend password validation.
            </p>
          </div>
        )}
      </div>
    </div>
  );
};

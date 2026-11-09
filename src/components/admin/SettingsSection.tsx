import React from 'react';
import { Settings, Shield, Server, Database, Key } from 'lucide-react';

export const SettingsSection: React.FC = () => {
  return (
    <div className="space-y-6 max-w-3xl">
      <div>
        <h2 className="text-xl font-black text-slate-900">Central Operations Settings</h2>
        <p className="text-xs font-medium text-slate-500">System parameters and Supabase backend integration configuration</p>
      </div>

      <div className="bg-white p-6 rounded-2xl border border-slate-200/80 shadow-sm space-y-6">
        <div>
          <h3 className="font-extrabold text-slate-900 text-sm mb-4 flex items-center gap-2">
            <Server className="w-4 h-4 text-blue-600" />
            <span>Backend Integration Credentials</span>
          </h3>

          <div className="space-y-3 text-xs">
            <div>
              <label className="font-bold text-slate-500 block mb-1 uppercase">Supabase Project Endpoint</label>
              <input
                type="text"
                readOnly
                value="https://ickujephaolrspezvpoi.supabase.co"
                className="w-full p-3 rounded-xl bg-slate-50 border border-slate-200 font-mono font-bold text-slate-700"
              />
            </div>

            <div>
              <label className="font-bold text-slate-500 block mb-1 uppercase">Auth Domain Domain</label>
              <input
                type="text"
                readOnly
                value="onedistrict.in"
                className="w-full p-3 rounded-xl bg-slate-50 border border-slate-200 font-mono font-bold text-slate-700"
              />
            </div>

            <div>
              <label className="font-bold text-slate-500 block mb-1 uppercase">Super Admin Account</label>
              <input
                type="text"
                readOnly
                value="ritesh@onedistrict.in"
                className="w-full p-3 rounded-xl bg-slate-50 border border-slate-200 font-mono font-bold text-slate-700"
              />
            </div>
          </div>
        </div>

        <div className="border-t pt-4">
          <p className="text-xs text-slate-500">
            Note: All three OneDistrict clients (Customer Mobile App, Partner App, and Admin Dashboard) connect securely to this shared Supabase project.
          </p>
        </div>
      </div>
    </div>
  );
};

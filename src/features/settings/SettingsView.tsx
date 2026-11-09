import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { AdminRole, AdminUser } from '../../types';
import { Settings, Shield, Server, User, Bell, Lock, Users, Key, Plus, ToggleLeft, ToggleRight } from 'lucide-react';

export const SettingsView: React.FC = () => {
  const store = useDataStore();
  const [activeTab, setActiveTab] = useState<'profile' | 'business' | 'rules' | 'roles' | 'notifications'>('profile');

  // New Admin Account Modal State
  const [showAddAdmin, setShowAddAdmin] = useState(false);
  const [newAdminName, setNewAdminName] = useState('');
  const [newAdminEmail, setNewAdminEmail] = useState('');
  const [newAdminRole, setNewAdminRole] = useState<AdminRole>('ops_admin');

  const handleAddAdmin = () => {
    if (!newAdminName.trim() || !newAdminEmail.trim()) return;
    store.adminUsers.push({
      id: `adm-${Date.now()}`,
      name: newAdminName,
      email: newAdminEmail,
      phone: '9800000000',
      role: newAdminRole,
      isActive: true,
    });
    alert(`New admin account created for ${newAdminName}`);
    setShowAddAdmin(false);
    setNewAdminName('');
    setNewAdminEmail('');
  };

  return (
    <div className="space-y-6 text-white max-w-5xl">
      <div>
        <h1 className="text-2xl font-black text-white tracking-tight">System Settings & Role Permissions</h1>
        <p className="text-xs font-medium text-slate-400">
          Admin account profile, business rules, commission settings, and role-based permissions
        </p>
      </div>

      {/* Tabs */}
      <div className="bg-[#111C30] p-2 rounded-2xl border border-[#26354B] flex flex-wrap gap-2 text-xs font-bold">
        <button
          onClick={() => setActiveTab('profile')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'profile' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'}`}
        >
          Admin Profile
        </button>
        <button
          onClick={() => setActiveTab('business')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'business' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'}`}
        >
          Business & Commission
        </button>
        <button
          onClick={() => setActiveTab('rules')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'rules' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'}`}
        >
          Booking Rules
        </button>
        <button
          onClick={() => setActiveTab('roles')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'roles' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'}`}
        >
          Roles & Permissions ({store.adminUsers.length})
        </button>
        <button
          onClick={() => setActiveTab('notifications')}
          className={`px-4 py-2 rounded-xl transition-all ${activeTab === 'notifications' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'}`}
        >
          Notifications
        </button>
      </div>

      {/* Tab Contents */}
      <div className="bg-[#111C30] p-6 rounded-2xl border border-[#26354B] shadow-xl space-y-6">
        {activeTab === 'profile' && (
          <div className="space-y-4 text-xs">
            <h3 className="font-extrabold text-white text-sm uppercase">Super Admin Account Profile</h3>
            <div>
              <label className="font-bold text-slate-400 uppercase block mb-1">Admin Email</label>
              <input type="text" readOnly value="ritesh@onedistrict.in" className="w-full p-3.5 rounded-xl bg-[#080E1B] border border-[#26354B] font-mono font-bold text-white" />
            </div>
            <div>
              <label className="font-bold text-slate-400 uppercase block mb-1">District Role</label>
              <input type="text" readOnly value="Super Admin (Full Operations Access)" className="w-full p-3.5 rounded-xl bg-[#080E1B] border border-[#26354B] font-bold text-white" />
            </div>
          </div>
        )}

        {activeTab === 'business' && (
          <div className="space-y-4 text-xs">
            <h3 className="font-extrabold text-white text-sm uppercase">Business & Platform Commission Parameters</h3>
            <div>
              <label className="font-bold text-slate-400 uppercase block mb-1">Operating District</label>
              <input type="text" readOnly value="Balrampur District, Uttar Pradesh" className="w-full p-3.5 rounded-xl bg-[#080E1B] border border-[#26354B] font-bold text-white" />
            </div>
            <div>
              <label className="font-bold text-slate-400 uppercase block mb-1">Standard Platform Commission</label>
              <input type="text" readOnly value="15% Platform Split on Gross Bookings" className="w-full p-3.5 rounded-xl bg-[#080E1B] border border-[#26354B] font-bold text-emerald-400" />
            </div>
          </div>
        )}

        {activeTab === 'rules' && (
          <div className="space-y-4 text-xs">
            <h3 className="font-extrabold text-white text-sm uppercase">Booking Lifecycle & Assignment Rules</h3>
            <div className="space-y-2 text-slate-300">
              <label className="flex items-center gap-2 font-bold">
                <input type="checkbox" defaultChecked className="rounded bg-[#080E1B] border-[#26354B] text-[#3478F6]" />
                <span>Require manual admin assignment for new customer bookings</span>
              </label>
              <label className="flex items-center gap-2 font-bold">
                <input type="checkbox" defaultChecked className="rounded bg-[#080E1B] border-[#26354B] text-[#3478F6]" />
                <span>Allow free cancellation up to 2 hours before scheduled slot</span>
              </label>
            </div>
          </div>
        )}

        {activeTab === 'roles' && (
          <div className="space-y-4 text-xs">
            <div className="flex items-center justify-between">
              <h3 className="font-extrabold text-white text-sm uppercase">Admin Accounts & Role Permissions</h3>
              <button
                onClick={() => setShowAddAdmin(true)}
                className="px-3.5 py-1.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold rounded-xl text-xs flex items-center gap-1.5"
              >
                <Plus className="w-3.5 h-3.5" />
                <span>Add Admin Account</span>
              </button>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase">
                  <tr>
                    <th className="p-3">Name</th>
                    <th className="p-3">Email</th>
                    <th className="p-3">Role</th>
                    <th className="p-3">Status</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#26354B] text-slate-200">
                  {store.adminUsers.map((u) => (
                    <tr key={u.id}>
                      <td className="p-3 font-bold text-white">{u.name}</td>
                      <td className="p-3 font-mono text-slate-400">{u.email}</td>
                      <td className="p-3 uppercase font-extrabold text-[#3478F6]">{u.role.replace('_', ' ')}</td>
                      <td className="p-3 uppercase font-bold text-emerald-400">Active</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {activeTab === 'notifications' && (
          <div className="space-y-4 text-xs">
            <h3 className="font-extrabold text-white text-sm uppercase">Admin In-App & Email Notification Triggers</h3>
            <div className="space-y-2 text-slate-300 font-bold">
              <label className="flex items-center gap-2">
                <input type="checkbox" defaultChecked className="rounded bg-[#080E1B]" />
                <span>New partner onboarding registration request</span>
              </label>
              <label className="flex items-center gap-2">
                <input type="checkbox" defaultChecked className="rounded bg-[#080E1B]" />
                <span>Unassigned booking alert after 15 minutes</span>
              </label>
              <label className="flex items-center gap-2">
                <input type="checkbox" defaultChecked className="rounded bg-[#080E1B]" />
                <span>New customer grievance or support ticket</span>
              </label>
            </div>
          </div>
        )}
      </div>

      {/* Add Admin Modal */}
      {showAddAdmin && (
        <div className="fixed inset-0 bg-slate-950/80 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-[#111C30] border border-[#26354B] rounded-2xl max-w-md w-full p-6 space-y-5 shadow-2xl text-white">
            <h3 className="text-lg font-black text-white">Add New Admin Account</h3>

            <div className="space-y-3 text-xs">
              <div>
                <label className="block font-bold text-slate-400 uppercase mb-1">Full Name</label>
                <input
                  type="text"
                  value={newAdminName}
                  onChange={(e) => setNewAdminName(e.target.value)}
                  placeholder="e.g. Vikram Sharma"
                  className="w-full p-3 rounded-xl bg-[#080E1B] border border-[#26354B] font-semibold text-white"
                />
              </div>

              <div>
                <label className="block font-bold text-slate-400 uppercase mb-1">Admin Email</label>
                <input
                  type="email"
                  value={newAdminEmail}
                  onChange={(e) => setNewAdminEmail(e.target.value)}
                  placeholder="e.g. vikram@onedistrict.in"
                  className="w-full p-3 rounded-xl bg-[#080E1B] border border-[#26354B] font-semibold text-white"
                />
              </div>

              <div>
                <label className="block font-bold text-slate-400 uppercase mb-1">Assigned Role</label>
                <select
                  value={newAdminRole}
                  onChange={(e) => setNewAdminRole(e.target.value as AdminRole)}
                  className="w-full p-3 rounded-xl bg-[#080E1B] border border-[#26354B] font-bold text-white"
                >
                  <option value="ops_admin">Operations Admin</option>
                  <option value="finance_admin">Finance Admin</option>
                  <option value="support_admin">Support Admin</option>
                  <option value="super_admin">Super Admin</option>
                </select>
              </div>
            </div>

            <div className="flex items-center justify-end gap-3 pt-2 border-t border-[#26354B]">
              <button onClick={() => setShowAddAdmin(false)} className="px-4 py-2 text-xs font-bold text-slate-400 hover:text-white">
                Cancel
              </button>
              <button onClick={handleAddAdmin} className="px-5 py-2 text-xs font-bold bg-[#245BDB] hover:bg-blue-600 text-white rounded-xl shadow-lg">
                Create Account
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

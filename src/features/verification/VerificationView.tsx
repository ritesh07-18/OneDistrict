import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { PartnerApplication, VerificationStatus } from '../../types';
import { ConfirmationDialog } from '../../components/layout/ConfirmationDialog';
import { Search, ShieldCheck, CheckCircle2, XCircle, AlertTriangle, FileText, User, Phone, MapPin, Eye, ArrowLeft, Loader2 } from 'lucide-react';

export const VerificationView: React.FC = () => {
  const store = useDataStore();
  const [tab, setTab] = useState<string>('pending_review');
  const [search, setSearch] = useState<string>('');
  const [activeApp, setActiveApp] = useState<PartnerApplication | null>(null);
  const [reason, setReason] = useState<string>('');

  // Confirmation dialog
  const [pendingAction, setPendingAction] = useState<'approve' | 'reject' | 'request_changes' | null>(null);

  const pendingCount = store.applications.filter(a => a.verificationStatus === 'pending_review').length;
  const changesCount = store.applications.filter(a => a.verificationStatus === 'changes_requested').length;
  const approvedCount = store.applications.filter(a => a.verificationStatus === 'approved').length;
  const rejectedCount = store.applications.filter(a => a.verificationStatus === 'rejected').length;

  const filteredApps = store.applications.filter(a => {
    if (tab !== 'all' && a.verificationStatus !== tab) return false;

    const q = search.toLowerCase();
    return (
      a.fullName.toLowerCase().includes(q) ||
      a.phone.includes(q) ||
      a.category.toLowerCase().includes(q)
    );
  });

  const handleExecuteAction = () => {
    if (!activeApp || !pendingAction) return;

    LocalStore.reviewPartnerApplication(activeApp.id, pendingAction, reason);
    alert(`Partner application updated: ${pendingAction.toUpperCase()}`);
    setPendingAction(null);
    setActiveApp(null);
    setReason('');
  };

  // FULL PAGE REVIEW VIEW
  if (activeApp) {
    return (
      <div className="space-y-6 text-white max-w-5xl mx-auto">
        {/* Top Back Navigation Bar */}
        <div className="flex items-center justify-between bg-[#111C30] border border-[#26354B] p-4 rounded-2xl">
          <button
            onClick={() => setActiveApp(null)}
            className="inline-flex items-center gap-2 px-3 py-1.5 rounded-xl bg-[#17243A] text-slate-300 hover:text-white font-bold text-xs transition-colors"
          >
            <ArrowLeft className="w-4 h-4" />
            <span>Back to Applications List</span>
          </button>

          <span className={`capitalize font-extrabold text-xs px-3 py-1 rounded-full ${
            activeApp.verificationStatus === 'approved' ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30' :
            activeApp.verificationStatus === 'rejected' ? 'bg-rose-500/20 text-rose-400 border border-rose-500/30' :
            activeApp.verificationStatus === 'changes_requested' ? 'bg-blue-500/20 text-blue-400 border border-blue-500/30' :
            'bg-amber-500/20 text-amber-400 border border-amber-500/30'
          }`}>
            Status: {activeApp.verificationStatus.replace('_', ' ')}
          </span>
        </div>

        {/* Application Header Card */}
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl flex flex-col sm:flex-row items-start sm:items-center justify-between gap-6 shadow-xl">
          <div className="flex items-center gap-4">
            <img src={activeApp.photoUrl} alt={activeApp.fullName} className="w-20 h-20 rounded-2xl object-cover border-2 border-[#3478F6]" />
            <div>
              <span className="text-[10px] font-black text-[#3478F6] uppercase tracking-wider">{activeApp.applicationNo}</span>
              <h1 className="text-2xl font-black text-white">{activeApp.fullName}</h1>
              <p className="text-xs font-semibold text-slate-400 mt-0.5">{activeApp.category} • Experience: {activeApp.experienceYears} Years</p>
            </div>
          </div>
        </div>

        {/* Personal & Professional Info Grid */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
          <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl space-y-3">
            <h3 className="text-xs font-extrabold text-white uppercase tracking-wider border-b border-[#26354B] pb-2">Personal Information</h3>
            <div className="space-y-2 text-xs text-slate-300">
              <p><strong className="text-white">Phone:</strong> {activeApp.phone}</p>
              <p><strong className="text-white">Email:</strong> {activeApp.email}</p>
              <p><strong className="text-white">Complete Address:</strong> {activeApp.address}</p>
              <p><strong className="text-white">District / City:</strong> {activeApp.city}, {activeApp.district} ({activeApp.pincode})</p>
            </div>
          </div>

          <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl space-y-3">
            <h3 className="text-xs font-extrabold text-white uppercase tracking-wider border-b border-[#26354B] pb-2">Professional & Bank Info</h3>
            <div className="space-y-2 text-xs text-slate-300">
              <p><strong className="text-white">Primary Category:</strong> {activeApp.category}</p>
              <p><strong className="text-white">Additional Skills:</strong> {activeApp.additionalCategories?.join(', ') || 'General'}</p>
              <p><strong className="text-white">Bank Name:</strong> {activeApp.bankAccount.bankName}</p>
              <p><strong className="text-white">A/C Number:</strong> {activeApp.bankAccount.accountNo} (IFSC: {activeApp.bankAccount.ifsc})</p>
              <p><strong className="text-white">UPI ID:</strong> {activeApp.bankAccount.upiId}</p>
            </div>
          </div>
        </div>

        {/* Document Verification Section */}
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl space-y-4">
          <h3 className="text-xs font-extrabold text-white uppercase tracking-wider">Submitted Document Previews</h3>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            {activeApp.documents.map((doc) => (
              <div key={doc.id} className="p-4 bg-[#17243A] rounded-2xl border border-[#26354B] space-y-3">
                <div className="flex items-center justify-between">
                  <span className="font-bold text-xs text-white">{doc.title}</span>
                  <span className="text-[10px] font-extrabold px-2 py-0.5 rounded bg-amber-500/20 text-amber-400 uppercase">
                    Sample Doc
                  </span>
                </div>
                <img src={doc.url} alt={doc.title} className="w-full h-40 object-cover rounded-xl border border-[#26354B]" />
              </div>
            ))}
          </div>
        </div>

        {/* Admin Review Action Controls */}
        <div className="bg-[#111C30] border border-[#26354B] p-6 rounded-2xl space-y-4">
          <h3 className="text-xs font-extrabold text-white uppercase tracking-wider">Admin Decision & Feedback</h3>
          <textarea
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            placeholder="Enter feedback notes or rejection reasons..."
            rows={2}
            className="w-full p-3.5 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
          />

          <div className="flex flex-wrap items-center justify-end gap-3 pt-2">
            <button
              onClick={() => setPendingAction('reject')}
              className="px-5 py-2.5 bg-rose-600 hover:bg-rose-700 text-white font-bold text-xs rounded-xl shadow-lg shadow-rose-600/20"
            >
              Reject Application
            </button>
            <button
              onClick={() => setPendingAction('request_changes')}
              className="px-5 py-2.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold text-xs rounded-xl shadow-lg shadow-blue-600/20"
            >
              Request Changes
            </button>
            <button
              onClick={() => setPendingAction('approve')}
              className="px-6 py-2.5 bg-emerald-600 hover:bg-emerald-700 text-white font-bold text-xs rounded-xl shadow-lg shadow-emerald-600/20"
            >
              Approve & Verify Partner
            </button>
          </div>
        </div>

        {/* Confirmation Dialog */}
        <ConfirmationDialog
          isOpen={pendingAction !== null}
          title={`Confirm Partner Review: ${pendingAction?.toUpperCase()}`}
          message={`Are you sure you want to perform '${pendingAction}' on this application? This action will update the partner's status across all modules.`}
          confirmLabel={`Proceed ${pendingAction?.toUpperCase()}`}
          isDangerous={pendingAction === 'reject'}
          onConfirm={handleExecuteAction}
          onCancel={() => setPendingAction(null)}
        />
      </div>
    );
  }

  // LISTING VIEW
  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-white tracking-tight">Partner Verification Workspace</h1>
        <p className="text-xs font-medium text-slate-400">
          Review onboarding partner verification requests and documents
        </p>
      </div>

      {/* Tabs */}
      <div className="bg-[#111C30] p-2 rounded-2xl border border-[#26354B] flex flex-wrap gap-2 text-xs font-bold">
        <button
          onClick={() => setTab('pending_review')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'pending_review' ? 'bg-amber-500 text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          Pending Review ({pendingCount})
        </button>
        <button
          onClick={() => setTab('approved')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'approved' ? 'bg-emerald-600 text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          Approved ({approvedCount})
        </button>
        <button
          onClick={() => setTab('changes_requested')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'changes_requested' ? 'bg-[#245BDB] text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          Changes Requested ({changesCount})
        </button>
        <button
          onClick={() => setTab('rejected')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'rejected' ? 'bg-rose-600 text-white shadow-md' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          Rejected ({rejectedCount})
        </button>
        <button
          onClick={() => setTab('all')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'all' ? 'bg-slate-800 text-white' : 'text-slate-400 hover:bg-[#17243A]'
          }`}
        >
          All Applications ({store.applications.length})
        </button>
      </div>

      {/* Search Bar */}
      <div className="bg-[#111C30] p-4 rounded-2xl border border-[#26354B] shadow-sm">
        <div className="relative">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search applications by name, phone, or category..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white placeholder-slate-500 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
          />
        </div>
      </div>

      {/* Table */}
      <div className="bg-[#111C30] rounded-2xl border border-[#26354B] overflow-hidden shadow-xl">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-3.5">App No</th>
                <th className="p-3.5">Applicant</th>
                <th className="p-3.5">Category</th>
                <th className="p-3.5">City / Area</th>
                <th className="p-3.5">Status</th>
                <th className="p-3.5">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#26354B] font-medium text-slate-200">
              {filteredApps.length === 0 ? (
                <tr>
                  <td colSpan={6} className="p-12 text-center text-slate-500 font-bold">
                    No partner applications in this queue.
                  </td>
                </tr>
              ) : (
                filteredApps.map((a) => (
                  <tr key={a.id} className="hover:bg-[#17243A]/60 transition-colors">
                    <td className="p-3.5 font-black text-[#3478F6]">{a.applicationNo}</td>
                    <td className="p-3.5">
                      <div className="flex items-center gap-3">
                        <img src={a.photoUrl} alt={a.fullName} className="w-8 h-8 rounded-lg object-cover border border-[#26354B]" />
                        <div>
                          <p className="font-bold text-white">{a.fullName}</p>
                          <p className="text-[10px] text-slate-400">{a.phone}</p>
                        </div>
                      </div>
                    </td>
                    <td className="p-3.5">
                      <span className="uppercase font-extrabold text-[10px] bg-blue-500/10 border border-blue-500/20 text-[#3478F6] px-2.5 py-1 rounded-md">
                        {a.category}
                      </span>
                    </td>
                    <td className="p-3.5 text-slate-300">{a.city}, {a.district}</td>
                    <td className="p-3.5">
                      <span className={`capitalize font-extrabold text-[10px] px-2.5 py-1 rounded-full ${
                        a.verificationStatus === 'approved' ? 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30' :
                        a.verificationStatus === 'rejected' ? 'bg-rose-500/20 text-rose-400 border border-rose-500/30' :
                        a.verificationStatus === 'changes_requested' ? 'bg-blue-500/20 text-blue-400 border border-blue-500/30' :
                        'bg-amber-500/20 text-amber-400 border border-amber-500/30'
                      }`}>
                        {a.verificationStatus.replace('_', ' ')}
                      </span>
                    </td>
                    <td className="p-3.5">
                      <button
                        onClick={() => setActiveApp(a)}
                        className="px-3.5 py-1.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold rounded-lg transition-all text-xs flex items-center gap-1.5"
                      >
                        <Eye className="w-3.5 h-3.5" />
                        <span>Full Application Review</span>
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
};

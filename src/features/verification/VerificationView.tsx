import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { PartnerApplication, VerificationStatus } from '../../types';
import { Search, ShieldCheck, CheckCircle2, XCircle, AlertTriangle, FileText, User, Phone, MapPin, Eye, X, Loader2 } from 'lucide-react';

export const VerificationView: React.FC = () => {
  const store = useDataStore();
  const [tab, setTab] = useState<string>('pending_review');
  const [search, setSearch] = useState<string>('');
  const [selectedApp, setSelectedApp] = useState<PartnerApplication | null>(null);
  const [reason, setReason] = useState<string>('');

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

  const handleReview = (action: 'approve' | 'reject' | 'request_changes') => {
    if (!selectedApp) return;
    if ((action === 'reject' || action === 'request_changes') && !reason.trim()) {
      alert(`Please enter a feedback reason before selecting ${action.toUpperCase()}`);
      return;
    }

    LocalStore.reviewPartnerApplication(selectedApp.id, action, reason);
    alert(`Application successfully updated: ${action.toUpperCase()}`);
    setSelectedApp(null);
    setReason('');
  };

  return (
    <div className="space-y-6">
      {/* Header */}
      <div>
        <h1 className="text-2xl font-black text-slate-900 tracking-tight">Partner Verification Workspace</h1>
        <p className="text-xs font-medium text-slate-500">
          Review onboarding partner applications and document verifications
        </p>
      </div>

      {/* Top Metric Stats Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-5 gap-3">
        <div className="p-4 bg-white rounded-2xl border border-slate-200/80 shadow-sm">
          <p className="text-[10px] font-extrabold text-slate-500 uppercase">Total Applications</p>
          <p className="text-xl font-black text-slate-900 mt-1">{store.applications.length}</p>
        </div>

        <div className="p-4 bg-amber-50 rounded-2xl border border-amber-200/60 shadow-sm">
          <p className="text-[10px] font-extrabold text-amber-700 uppercase">Pending Review</p>
          <p className="text-xl font-black text-amber-700 mt-1">{pendingCount}</p>
        </div>

        <div className="p-4 bg-blue-50 rounded-2xl border border-blue-200/60 shadow-sm">
          <p className="text-[10px] font-extrabold text-blue-700 uppercase">Changes Requested</p>
          <p className="text-xl font-black text-blue-700 mt-1">{changesCount}</p>
        </div>

        <div className="p-4 bg-emerald-50 rounded-2xl border border-emerald-200/60 shadow-sm">
          <p className="text-[10px] font-extrabold text-emerald-700 uppercase">Approved</p>
          <p className="text-xl font-black text-emerald-700 mt-1">{approvedCount}</p>
        </div>

        <div className="p-4 bg-rose-50 rounded-2xl border border-rose-200/60 shadow-sm">
          <p className="text-[10px] font-extrabold text-rose-700 uppercase">Rejected</p>
          <p className="text-xl font-black text-rose-700 mt-1">{rejectedCount}</p>
        </div>
      </div>

      {/* Status Filter Tabs */}
      <div className="bg-white p-2 rounded-2xl border border-slate-200/80 shadow-sm flex flex-wrap gap-2 text-xs font-bold">
        <button
          onClick={() => setTab('pending_review')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'pending_review' ? 'bg-amber-500 text-white shadow-md shadow-amber-500/20' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Pending Review ({pendingCount})
        </button>
        <button
          onClick={() => setTab('approved')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'approved' ? 'bg-emerald-600 text-white shadow-md shadow-emerald-600/20' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Approved ({approvedCount})
        </button>
        <button
          onClick={() => setTab('changes_requested')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'changes_requested' ? 'bg-blue-600 text-white shadow-md shadow-blue-600/20' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Changes Requested ({changesCount})
        </button>
        <button
          onClick={() => setTab('rejected')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'rejected' ? 'bg-rose-600 text-white shadow-md shadow-rose-600/20' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Rejected ({rejectedCount})
        </button>
        <button
          onClick={() => setTab('all')}
          className={`px-4 py-2 rounded-xl transition-all ${
            tab === 'all' ? 'bg-slate-900 text-white' : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          All Applications ({store.applications.length})
        </button>
      </div>

      {/* Search Input */}
      <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
        <div className="relative">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search applications by name, phone, or category..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
          />
        </div>
      </div>

      {/* Verification Applications Table */}
      <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-4">App No</th>
                <th className="p-4">Partner Name</th>
                <th className="p-4">Phone</th>
                <th className="p-4">Category</th>
                <th className="p-4">District / City</th>
                <th className="p-4">Status</th>
                <th className="p-4">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
              {filteredApps.length === 0 ? (
                <tr>
                  <td colSpan={7} className="p-12 text-center text-slate-400 font-bold">
                    No verification applications in this filter.
                  </td>
                </tr>
              ) : (
                filteredApps.map((a) => (
                  <tr key={a.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="p-4 font-black text-blue-600">{a.applicationNo}</td>
                    <td className="p-4 font-bold text-slate-900">{a.fullName}</td>
                    <td className="p-4">{a.phone}</td>
                    <td className="p-4">
                      <span className="uppercase font-extrabold text-[10px] bg-blue-50 text-blue-700 px-2.5 py-1 rounded-md">
                        {a.category}
                      </span>
                    </td>
                    <td className="p-4">{a.city}, {a.district}</td>
                    <td className="p-4">
                      <span className={`capitalize font-extrabold text-[10px] px-2.5 py-1 rounded-full ${
                        a.verificationStatus === 'approved' ? 'bg-emerald-100 text-emerald-800' :
                        a.verificationStatus === 'rejected' ? 'bg-rose-100 text-rose-800' :
                        a.verificationStatus === 'changes_requested' ? 'bg-blue-100 text-blue-800' :
                        'bg-amber-100 text-amber-800'
                      }`}>
                        {a.verificationStatus.replace('_', ' ')}
                      </span>
                    </td>
                    <td className="p-4">
                      <button
                        onClick={() => setSelectedApp(a)}
                        className="px-3.5 py-1.5 bg-[#2563EB] hover:bg-blue-700 text-white rounded-lg font-bold transition-all text-xs flex items-center gap-1.5"
                      >
                        <Eye className="w-3.5 h-3.5" />
                        <span>Review</span>
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Review Side Drawer */}
      {selectedApp && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-white w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6">
            <div className="flex items-center justify-between border-b pb-4">
              <div>
                <span className="text-[10px] font-extrabold text-blue-600 uppercase">Partner Review</span>
                <h2 className="text-xl font-black text-slate-900">{selectedApp.fullName}</h2>
              </div>
              <button onClick={() => setSelectedApp(null)} className="p-2 rounded-xl text-slate-400 hover:text-slate-600 hover:bg-slate-100">
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* Personal & Professional Info */}
            <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200 space-y-2 text-xs">
              <p><strong className="text-slate-900">Application No:</strong> {selectedApp.applicationNo}</p>
              <p><strong className="text-slate-900">Phone:</strong> {selectedApp.phone}</p>
              <p><strong className="text-slate-900">Email:</strong> {selectedApp.email}</p>
              <p><strong className="text-slate-900">Category:</strong> {selectedApp.category}</p>
              <p><strong className="text-slate-900">Experience:</strong> {selectedApp.experienceYears} Years</p>
              <p><strong className="text-slate-900">Address:</strong> {selectedApp.address}, {selectedApp.city}, {selectedApp.district}</p>
            </div>

            {/* Document Preview Gallery */}
            <div className="space-y-3">
              <h3 className="font-extrabold text-xs text-slate-900 uppercase">Uploaded Verification Documents</h3>
              <div className="grid grid-cols-2 gap-3">
                {selectedApp.documents.map((doc) => (
                  <div key={doc.id} className="p-3 bg-slate-50 rounded-xl border border-slate-200 text-xs space-y-2">
                    <p className="font-bold text-slate-900 truncate">{doc.title}</p>
                    <img src={doc.url} alt={doc.title} className="w-full h-24 object-cover rounded-lg border" />
                  </div>
                ))}
              </div>
            </div>

            {/* Admin Feedback Reason */}
            <div className="space-y-2">
              <label className="block text-xs font-bold text-slate-700 uppercase">Admin Feedback / Rejection Reason</label>
              <textarea
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                placeholder="Required for Rejection or Request Changes..."
                rows={2}
                className="w-full p-3 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
              />
            </div>

            {/* Review Action Buttons */}
            <div className="flex items-center gap-2 pt-2">
              <button
                onClick={() => handleReview('reject')}
                className="flex-1 py-3 bg-rose-600 hover:bg-rose-700 text-white font-bold text-xs rounded-xl"
              >
                Reject
              </button>
              <button
                onClick={() => handleReview('request_changes')}
                className="flex-1 py-3 bg-blue-600 hover:bg-blue-700 text-white font-bold text-xs rounded-xl"
              >
                Request Corrections
              </button>
              <button
                onClick={() => handleReview('approve')}
                className="flex-1 py-3 bg-emerald-600 hover:bg-emerald-700 text-white font-bold text-xs rounded-xl shadow-lg shadow-emerald-600/20"
              >
                Approve & Verify
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

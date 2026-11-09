import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { Booking, BookingStatus } from '../../types';
import { ConfirmationDialog } from '../../components/layout/ConfirmationDialog';
import { Search, Filter, Calendar, User, Phone, MapPin, CheckCircle, Clock, X, AlertTriangle } from 'lucide-react';

export const BookingsView: React.FC = () => {
  const store = useDataStore();
  const [search, setSearch] = useState('');
  const [tab, setTab] = useState<string>('all');
  const [selectedCategory, setSelectedCategory] = useState<string>('all');
  const [selectedBooking, setSelectedBooking] = useState<Booking | null>(null);
  const [assignPartnerId, setAssignPartnerId] = useState<string>('');
  const [adminNote, setAdminNote] = useState<string>('');

  // Confirmation modal state for cancellation
  const [confirmCancelOpen, setConfirmCancelOpen] = useState(false);

  const filteredBookings = store.bookings.filter(b => {
    if (tab !== 'all' && b.status !== tab) return false;
    if (selectedCategory !== 'all' && b.categoryName !== selectedCategory) return false;

    const q = search.toLowerCase();
    return (
      b.bookingNo.toLowerCase().includes(q) ||
      b.customerName.toLowerCase().includes(q) ||
      b.customerPhone.includes(q) ||
      b.serviceTitle.toLowerCase().includes(q)
    );
  });

  const handleAssign = () => {
    if (!selectedBooking || !assignPartnerId) return;
    LocalStore.assignPartnerToBooking(selectedBooking.id, assignPartnerId);
    alert('Partner assigned successfully!');
    setSelectedBooking(null);
  };

  const handleStatusUpdate = (newStatus: BookingStatus) => {
    if (!selectedBooking) return;
    if (newStatus === 'cancelled') {
      setConfirmCancelOpen(true);
      return;
    }
    LocalStore.updateBookingStatus(selectedBooking.id, newStatus, adminNote);
    alert(`Booking status updated to ${newStatus.toUpperCase()}`);
    setSelectedBooking(null);
    setAdminNote('');
  };

  const handleConfirmCancel = () => {
    if (!selectedBooking) return;
    LocalStore.updateBookingStatus(selectedBooking.id, 'cancelled', adminNote || 'Cancelled by admin');
    setConfirmCancelOpen(false);
    setSelectedBooking(null);
    setAdminNote('');
  };

  return (
    <div className="space-y-6">
      {/* Header */}
      <div>
        <h1 className="text-2xl font-black text-white tracking-tight">Booking Management Workspace</h1>
        <p className="text-xs font-medium text-slate-400">
          Compact table operations for {store.bookings.length} customer bookings in Balrampur
        </p>
      </div>

      {/* Status Filter Tabs */}
      <div className="bg-[#111C30] p-2 rounded-2xl border border-[#26354B] flex flex-wrap gap-1.5 text-xs font-bold">
        {['all', 'new', 'pending', 'assigned', 'in_progress', 'completed', 'cancelled'].map((t) => (
          <button
            key={t}
            onClick={() => setTab(t)}
            className={`px-3.5 py-2 rounded-xl transition-all capitalize ${
              tab === t
                ? 'bg-[#245BDB] text-white shadow-md shadow-blue-600/30'
                : 'text-slate-400 hover:bg-[#17243A] hover:text-white'
            }`}
          >
            {t.replace('_', ' ')} ({t === 'all' ? store.bookings.length : store.bookings.filter(b => b.status === t).length})
          </button>
        ))}
      </div>

      {/* Toolbar Filters */}
      <div className="bg-[#111C30] p-4 rounded-2xl border border-[#26354B] flex flex-wrap gap-3">
        <div className="relative flex-1 min-w-[240px]">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search by Booking ID, customer name, phone, or service..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white placeholder-slate-500 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
          />
        </div>

        <select
          value={selectedCategory}
          onChange={(e) => setSelectedCategory(e.target.value)}
          className="px-3.5 py-2 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-bold text-slate-200 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
        >
          <option value="all">All Service Categories</option>
          {store.categories.map(c => (
            <option key={c.id} value={c.name}>{c.name}</option>
          ))}
        </select>
      </div>

      {/* Compact Bookings Table */}
      <div className="bg-[#111C30] rounded-2xl border border-[#26354B] overflow-hidden shadow-xl">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-3.5">Booking ID</th>
                <th className="p-3.5">Customer</th>
                <th className="p-3.5">Service Details</th>
                <th className="p-3.5">Assigned Partner</th>
                <th className="p-3.5">Scheduled Slot</th>
                <th className="p-3.5">Amount</th>
                <th className="p-3.5">Payment</th>
                <th className="p-3.5">Status</th>
                <th className="p-3.5">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#26354B] font-medium text-slate-200">
              {filteredBookings.length === 0 ? (
                <tr>
                  <td colSpan={9} className="p-12 text-center text-slate-500 font-bold">
                    No bookings found matching current filters.
                  </td>
                </tr>
              ) : (
                filteredBookings.map((b) => (
                  <tr key={b.id} className="hover:bg-[#17243A]/60 transition-colors">
                    <td className="p-3.5 font-black text-[#3478F6]">{b.bookingNo}</td>
                    <td className="p-3.5">
                      <p className="font-bold text-white">{b.customerName}</p>
                      <p className="text-[10px] text-slate-400">{b.customerPhone}</p>
                    </td>
                    <td className="p-3.5 font-semibold text-slate-200">
                      <p>{b.serviceTitle}</p>
                      <p className="text-[10px] text-slate-400">{b.categoryName}</p>
                    </td>
                    <td className="p-3.5">
                      {b.assignedPartnerName ? (
                        <span className="font-bold text-emerald-400 bg-emerald-500/10 border border-emerald-500/20 px-2 py-0.5 rounded text-[11px]">
                          {b.assignedPartnerName}
                        </span>
                      ) : (
                        <span className="font-bold text-[#FF7900] bg-orange-500/10 border border-orange-500/20 px-2 py-0.5 rounded text-[11px]">
                          Unassigned
                        </span>
                      )}
                    </td>
                    <td className="p-3.5 text-slate-400">{b.scheduledDate} ({b.scheduledTime})</td>
                    <td className="p-3.5 font-black text-white">₹{b.amount}</td>
                    <td className="p-3.5 font-bold uppercase text-emerald-400">{b.paymentStatus}</td>
                    <td className="p-3.5">
                      <span className="capitalize font-bold text-[10px] px-2.5 py-1 rounded-full bg-[#17243A] text-slate-300 border border-[#26354B]">
                        {b.status}
                      </span>
                    </td>
                    <td className="p-3.5">
                      <button
                        onClick={() => {
                          setSelectedBooking(b);
                          setAssignPartnerId(b.assignedPartnerId || '');
                        }}
                        className="px-3 py-1.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold rounded-lg transition-all text-xs"
                      >
                        Manage
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Booking Side Drawer Details Modal */}
      {selectedBooking && (
        <div className="fixed inset-0 bg-slate-950/80 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-[#111C30] border-l border-[#26354B] w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6 text-white">
            <div className="flex items-center justify-between border-b border-[#26354B] pb-4">
              <div>
                <span className="text-[10px] font-extrabold text-[#3478F6] uppercase">Booking Management</span>
                <h2 className="text-xl font-black text-white">{selectedBooking.bookingNo}</h2>
              </div>
              <button onClick={() => setSelectedBooking(null)} className="p-2 rounded-xl text-slate-400 hover:text-white hover:bg-[#17243A]">
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* Customer & Service Info */}
            <div className="p-4 rounded-2xl bg-[#17243A] border border-[#26354B] space-y-2.5 text-xs">
              <p><strong className="text-slate-300">Service:</strong> {selectedBooking.serviceTitle}</p>
              <p><strong className="text-slate-300">Category:</strong> {selectedBooking.categoryName}</p>
              <p><strong className="text-slate-300">Customer Name:</strong> {selectedBooking.customerName}</p>
              <p><strong className="text-slate-300">Phone:</strong> {selectedBooking.customerPhone}</p>
              <p><strong className="text-slate-300">Address:</strong> {selectedBooking.address}</p>
              <p><strong className="text-slate-300">Amount & Payment:</strong> ₹{selectedBooking.amount} ({selectedBooking.paymentMethod} - {selectedBooking.paymentStatus.toUpperCase()})</p>
            </div>

            {/* Partner Assignment Select */}
            <div className="p-4 rounded-2xl bg-[#17243A]/80 border border-[#26354B] space-y-3">
              <h3 className="font-extrabold text-xs text-[#3478F6] uppercase">Assign Service Partner</h3>
              <select
                value={assignPartnerId}
                onChange={(e) => setAssignPartnerId(e.target.value)}
                className="w-full p-3 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-bold text-white focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
              >
                <option value="">-- Select Verified Partner --</option>
                {store.partners.filter(p => p.isActive).map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.fullName} ({p.phone}) - {p.category}
                  </option>
                ))}
              </select>
              <button
                onClick={handleAssign}
                className="w-full py-2.5 bg-[#245BDB] hover:bg-blue-600 text-white font-bold text-xs rounded-xl shadow-lg shadow-blue-600/20"
              >
                Assign / Reassign Partner
              </button>
            </div>

            {/* Admin Actions */}
            <div className="space-y-3">
              <label className="block text-xs font-bold text-slate-400 uppercase">Update Status Action</label>
              <div className="grid grid-cols-2 gap-2">
                <button onClick={() => handleStatusUpdate('in_progress')} className="py-2.5 bg-indigo-600 text-white font-bold text-xs rounded-xl">Set In Progress</button>
                <button onClick={() => handleStatusUpdate('completed')} className="py-2.5 bg-emerald-600 text-white font-bold text-xs rounded-xl">Set Completed</button>
                <button onClick={() => handleStatusUpdate('cancelled')} className="col-span-2 py-2.5 bg-rose-600 text-white font-bold text-xs rounded-xl">Cancel Booking</button>
              </div>
            </div>

            {/* Timeline */}
            <div className="space-y-3 border-t border-[#26354B] pt-4">
              <h3 className="font-extrabold text-xs text-white uppercase">Booking Lifecycle Timeline</h3>
              <div className="space-y-2">
                {selectedBooking.timeline.map((item, idx) => (
                  <div key={idx} className="p-3 bg-[#17243A] rounded-xl border border-[#26354B] text-xs">
                    <p className="font-bold text-white">{item.status} - <span className="text-slate-400 font-medium">{item.timestamp}</span></p>
                    <p className="text-slate-300 text-[11px] mt-0.5">{item.note}</p>
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Confirmation Dialog */}
      <ConfirmationDialog
        isOpen={confirmCancelOpen}
        title="Cancel Booking Order"
        message="Are you sure you want to cancel this booking? This will update status across all customer and partner views."
        confirmLabel="Confirm Cancel"
        isDangerous={true}
        onConfirm={handleConfirmCancel}
        onCancel={() => setConfirmCancelOpen(false)}
      />
    </div>
  );
};

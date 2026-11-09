import React, { useState } from 'react';
import { useDataStore, LocalStore } from '../../data/store';
import { Booking, BookingStatus } from '../../types';
import { Search, Filter, Calendar, User, Phone, MapPin, CheckCircle, Clock, X, Loader2, ArrowRight } from 'lucide-react';

export const BookingsView: React.FC = () => {
  const store = useDataStore();
  const [search, setSearch] = useState('');
  const [tab, setTab] = useState<string>('all');
  const [selectedCategory, setSelectedCategory] = useState<string>('all');
  const [selectedBooking, setSelectedBooking] = useState<Booking | null>(null);
  const [assignPartnerId, setAssignPartnerId] = useState<string>('');
  const [adminNote, setAdminNote] = useState<string>('');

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
    LocalStore.updateBookingStatus(selectedBooking.id, newStatus, adminNote);
    alert(`Booking status updated to ${newStatus.toUpperCase()}`);
    setSelectedBooking(null);
    setAdminNote('');
  };

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-black text-slate-900 tracking-tight">Booking Management Workspace</h1>
          <p className="text-xs font-medium text-slate-500">
            Total {store.bookings.length} customer bookings across Balrampur District
          </p>
        </div>
      </div>

      {/* Status Filter Tabs */}
      <div className="bg-white p-2 rounded-2xl border border-slate-200/80 shadow-sm flex flex-wrap gap-1.5 text-xs font-bold">
        {['all', 'pending', 'assigned', 'in_progress', 'completed', 'cancelled'].map((t) => (
          <button
            key={t}
            onClick={() => setTab(t)}
            className={`px-4 py-2 rounded-xl transition-all capitalize ${
              tab === t
                ? 'bg-[#2563EB] text-white shadow-md shadow-blue-600/20'
                : 'text-slate-600 hover:bg-slate-100'
            }`}
          >
            {t.replace('_', ' ')} ({t === 'all' ? store.bookings.length : store.bookings.filter(b => b.status === t).length})
          </button>
        ))}
      </div>

      {/* Toolbar Filters */}
      <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm flex flex-wrap gap-3">
        <div className="relative flex-1 min-w-[240px]">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search by Booking ID, customer name, phone, or service..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
          />
        </div>

        <select
          value={selectedCategory}
          onChange={(e) => setSelectedCategory(e.target.value)}
          className="px-3.5 py-2 rounded-xl border border-slate-200 text-xs font-bold text-slate-700 bg-white focus:outline-none focus:ring-2 focus:ring-blue-600"
        >
          <option value="all">All Service Categories</option>
          {store.categories.map(c => (
            <option key={c.id} value={c.name}>{c.name}</option>
          ))}
        </select>
      </div>

      {/* Bookings Table */}
      <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-4">Booking No</th>
                <th className="p-4">Service</th>
                <th className="p-4">Customer Details</th>
                <th className="p-4">Assigned Partner</th>
                <th className="p-4">Scheduled Date</th>
                <th className="p-4">Amount</th>
                <th className="p-4">Status</th>
                <th className="p-4">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
              {filteredBookings.length === 0 ? (
                <tr>
                  <td colSpan={8} className="p-12 text-center text-slate-400 font-bold">
                    No bookings found matching current filters.
                  </td>
                </tr>
              ) : (
                filteredBookings.map((b) => (
                  <tr key={b.id} className="hover:bg-slate-50/80 transition-colors">
                    <td className="p-4 font-black text-blue-600">{b.bookingNo}</td>
                    <td className="p-4">
                      <div>
                        <p className="font-bold text-slate-900">{b.serviceTitle}</p>
                        <p className="text-[10px] text-slate-500 font-semibold">{b.categoryName}</p>
                      </div>
                    </td>
                    <td className="p-4">
                      <div>
                        <p className="font-bold text-slate-900">{b.customerName}</p>
                        <p className="text-[11px] text-slate-500">{b.customerPhone}</p>
                      </div>
                    </td>
                    <td className="p-4">
                      {b.assignedPartnerName ? (
                        <span className="font-bold text-emerald-700 bg-emerald-50 px-2.5 py-1 rounded-md">
                          {b.assignedPartnerName}
                        </span>
                      ) : (
                        <span className="font-bold text-amber-600 bg-amber-50 px-2.5 py-1 rounded-md">
                          Unassigned
                        </span>
                      )}
                    </td>
                    <td className="p-4 text-slate-600 font-semibold">
                      {b.scheduledDate} ({b.scheduledTime})
                    </td>
                    <td className="p-4 font-black text-slate-900">₹{b.amount}</td>
                    <td className="p-4">
                      <span className="capitalize font-bold text-[10px] px-2.5 py-1 rounded-full bg-slate-100 text-slate-800">
                        {b.status}
                      </span>
                    </td>
                    <td className="p-4">
                      <button
                        onClick={() => {
                          setSelectedBooking(b);
                          setAssignPartnerId(b.assignedPartnerId || '');
                        }}
                        className="px-3.5 py-1.5 bg-[#2563EB] hover:bg-blue-700 text-white font-bold rounded-lg transition-all text-xs"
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
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-white w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6">
            <div className="flex items-center justify-between border-b pb-4">
              <div>
                <span className="text-[10px] font-extrabold text-blue-600 uppercase">Booking Details</span>
                <h2 className="text-xl font-black text-slate-900">{selectedBooking.bookingNo}</h2>
              </div>
              <button onClick={() => setSelectedBooking(null)} className="p-2 rounded-xl text-slate-400 hover:text-slate-600 hover:bg-slate-100">
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* Service & Customer Details */}
            <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200/80 space-y-3 text-xs">
              <p><strong className="text-slate-900">Service Title:</strong> {selectedBooking.serviceTitle}</p>
              <p><strong className="text-slate-900">Category:</strong> {selectedBooking.categoryName}</p>
              <p><strong className="text-slate-900">Customer Name:</strong> {selectedBooking.customerName}</p>
              <p><strong className="text-slate-900">Phone:</strong> {selectedBooking.customerPhone}</p>
              <p><strong className="text-slate-900">Address:</strong> {selectedBooking.address}</p>
              <p><strong className="text-slate-900">Amount & Payment:</strong> ₹{selectedBooking.amount} ({selectedBooking.paymentMethod} - {selectedBooking.paymentStatus.toUpperCase()})</p>
            </div>

            {/* Partner Assignment Section */}
            <div className="p-4 rounded-2xl bg-blue-50/50 border border-blue-200/60 space-y-3">
              <h3 className="font-extrabold text-xs text-blue-900 uppercase">Partner Assignment</h3>
              <select
                value={assignPartnerId}
                onChange={(e) => setAssignPartnerId(e.target.value)}
                className="w-full p-3 rounded-xl border border-slate-200 text-xs font-bold text-slate-800 bg-white"
              >
                <option value="">-- Select Approved Partner --</option>
                {store.partners.filter(p => p.isActive).map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.fullName} ({p.phone}) - {p.category}
                  </option>
                ))}
              </select>
              <button
                onClick={handleAssign}
                className="w-full py-2.5 bg-blue-600 hover:bg-blue-700 text-white font-bold text-xs rounded-xl shadow-md"
              >
                Assign / Reassign Partner
              </button>
            </div>

            {/* Status Update & Notes */}
            <div className="space-y-3">
              <label className="block text-xs font-bold text-slate-700 uppercase">Update Status Action</label>
              <div className="grid grid-cols-2 gap-2">
                <button onClick={() => handleStatusUpdate('in_progress')} className="py-2.5 bg-indigo-600 text-white font-bold text-xs rounded-xl">Set In Progress</button>
                <button onClick={() => handleStatusUpdate('completed')} className="py-2.5 bg-emerald-600 text-white font-bold text-xs rounded-xl">Set Completed</button>
                <button onClick={() => handleStatusUpdate('cancelled')} className="col-span-2 py-2.5 bg-rose-600 text-white font-bold text-xs rounded-xl">Cancel Booking</button>
              </div>
            </div>

            {/* Timeline */}
            <div className="space-y-3 border-t pt-4">
              <h3 className="font-extrabold text-xs text-slate-900 uppercase">Booking Timeline History</h3>
              <div className="space-y-2">
                {selectedBooking.timeline.map((item, idx) => (
                  <div key={idx} className="p-3 bg-slate-50 rounded-xl border border-slate-200 text-xs">
                    <p className="font-bold text-slate-900">{item.status} - <span className="text-slate-500 font-medium">{item.timestamp}</span></p>
                    <p className="text-slate-600 text-[11px] mt-0.5">{item.note}</p>
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

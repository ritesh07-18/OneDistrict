import React, { useState } from 'react';
import { useDataStore } from '../../data/store';
import { Customer } from '../../types';
import { Search, User, Phone, MapPin, Calendar, X } from 'lucide-react';

export const CustomersView: React.FC = () => {
  const store = useDataStore();
  const [search, setSearch] = useState('');
  const [selectedCustomer, setSelectedCustomer] = useState<Customer | null>(null);

  const filteredCustomers = store.customers.filter(c => {
    const q = search.toLowerCase();
    return (
      c.name.toLowerCase().includes(q) ||
      c.phone.includes(q) ||
      c.email.toLowerCase().includes(q)
    );
  });

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-black text-slate-900 tracking-tight">Customer Management Directory</h1>
        <p className="text-xs font-medium text-slate-500">
          Registered customer accounts and service booking history in Balrampur
        </p>
      </div>

      <div className="bg-white p-4 rounded-2xl border border-slate-200/80 shadow-sm">
        <div className="relative">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search customers by name, phone, or email..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-200 text-xs font-semibold focus:outline-none focus:ring-2 focus:ring-blue-600"
          />
        </div>
      </div>

      <div className="bg-white rounded-2xl border border-slate-200/80 overflow-hidden shadow-sm">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-slate-50 border-b border-slate-200 text-slate-600 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-4">Customer Name</th>
                <th className="p-4">Phone Number</th>
                <th className="p-4">Registration Date</th>
                <th className="p-4">Total Bookings</th>
                <th className="p-4">Total Spent</th>
                <th className="p-4">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 font-medium text-slate-800">
              {filteredCustomers.map((c) => (
                <tr key={c.id} className="hover:bg-slate-50/80 transition-colors">
                  <td className="p-4 font-bold text-slate-900">{c.name}</td>
                  <td className="p-4 font-semibold text-slate-700">{c.phone}</td>
                  <td className="p-4 text-slate-500">{c.registrationDate}</td>
                  <td className="p-4 font-bold text-blue-600">{c.totalBookings} Orders</td>
                  <td className="p-4 font-black text-slate-900">₹{c.totalSpent}</td>
                  <td className="p-4">
                    <button
                      onClick={() => setSelectedCustomer(c)}
                      className="px-3 py-1.5 bg-[#2563EB] hover:bg-blue-700 text-white rounded-lg font-bold text-xs"
                    >
                      View Profile
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {/* Customer Side Drawer */}
      {selectedCustomer && (
        <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-white w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6">
            <div className="flex items-center justify-between border-b pb-4">
              <div>
                <span className="text-[10px] font-extrabold text-blue-600 uppercase">Customer Profile</span>
                <h2 className="text-xl font-black text-slate-900">{selectedCustomer.name}</h2>
              </div>
              <button onClick={() => setSelectedCustomer(null)} className="p-2 rounded-xl text-slate-400 hover:text-slate-600">
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="p-4 rounded-2xl bg-slate-50 border border-slate-200 space-y-2 text-xs">
              <p><strong className="text-slate-900">Phone:</strong> {selectedCustomer.phone}</p>
              <p><strong className="text-slate-900">Email:</strong> {selectedCustomer.email}</p>
              <p><strong className="text-slate-900">Registered:</strong> {selectedCustomer.registrationDate}</p>
              <p><strong className="text-slate-900">Total Spent:</strong> ₹{selectedCustomer.totalSpent} ({selectedCustomer.totalBookings} orders)</p>
            </div>

            <div className="space-y-3">
              <h3 className="font-extrabold text-xs text-slate-900 uppercase">Saved Delivery Addresses</h3>
              {selectedCustomer.addresses.map((a) => (
                <div key={a.id} className="p-3 bg-slate-50 rounded-xl border border-slate-200 text-xs">
                  <p className="font-bold text-slate-900">{a.label}</p>
                  <p className="text-slate-600 mt-0.5">{a.addressLine}, {a.city}, {a.district} ({a.pincode})</p>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

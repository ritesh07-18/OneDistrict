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
        <h1 className="text-2xl font-black text-white tracking-tight">Customer Directory</h1>
        <p className="text-xs font-medium text-slate-400">
          Compact customer profiles and service booking history in Balrampur
        </p>
      </div>

      <div className="bg-[#111C30] p-4 rounded-2xl border border-[#26354B] shadow-sm">
        <div className="relative">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search customers by name, phone, or email..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 rounded-xl bg-[#080E1B] border border-[#26354B] text-xs font-semibold text-white placeholder-slate-500 focus:outline-none focus:ring-1 focus:ring-[#3478F6]"
          />
        </div>
      </div>

      <div className="bg-[#111C30] rounded-2xl border border-[#26354B] overflow-hidden shadow-xl">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-[#17243A] border-b border-[#26354B] text-slate-400 font-extrabold uppercase tracking-wider">
              <tr>
                <th className="p-3.5">Customer Name</th>
                <th className="p-3.5">Phone Number</th>
                <th className="p-3.5">Registration Date</th>
                <th className="p-3.5">Total Orders</th>
                <th className="p-3.5">Total Spent</th>
                <th className="p-3.5">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#26354B] font-medium text-slate-200">
              {filteredCustomers.map((c) => (
                <tr key={c.id} className="hover:bg-[#17243A]/60 transition-colors">
                  <td className="p-3.5 font-bold text-white">{c.name}</td>
                  <td className="p-3.5 font-semibold text-slate-300">{c.phone}</td>
                  <td className="p-3.5 text-slate-400">{c.registrationDate}</td>
                  <td className="p-3.5 font-bold text-[#3478F6]">{c.totalBookings} Orders</td>
                  <td className="p-3.5 font-black text-white">₹{c.totalSpent}</td>
                  <td className="p-3.5">
                    <button
                      onClick={() => setSelectedCustomer(c)}
                      className="px-3.5 py-1.5 bg-[#245BDB] hover:bg-blue-600 text-white rounded-lg font-bold text-xs"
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
        <div className="fixed inset-0 bg-slate-950/80 backdrop-blur-sm z-50 flex justify-end">
          <div className="bg-[#111C30] border-l border-[#26354B] w-full max-w-xl h-full p-6 shadow-2xl overflow-y-auto space-y-6 text-white">
            <div className="flex items-center justify-between border-b border-[#26354B] pb-4">
              <div>
                <span className="text-[10px] font-extrabold text-[#3478F6] uppercase">Customer Profile</span>
                <h2 className="text-xl font-black text-white">{selectedCustomer.name}</h2>
              </div>
              <button onClick={() => setSelectedCustomer(null)} className="p-2 rounded-xl text-slate-400 hover:text-white">
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="p-4 rounded-2xl bg-[#17243A] border border-[#26354B] space-y-2 text-xs">
              <p><strong className="text-white">Phone:</strong> {selectedCustomer.phone}</p>
              <p><strong className="text-white">Email:</strong> {selectedCustomer.email}</p>
              <p><strong className="text-white">Registered:</strong> {selectedCustomer.registrationDate}</p>
              <p><strong className="text-white">Total Spent:</strong> ₹{selectedCustomer.totalSpent} ({selectedCustomer.totalBookings} orders)</p>
            </div>

            <div className="space-y-3">
              <h3 className="font-extrabold text-xs text-white uppercase">Saved Delivery Addresses</h3>
              {selectedCustomer.addresses.map((a) => (
                <div key={a.id} className="p-3 bg-[#17243A] rounded-xl border border-[#26354B] text-xs">
                  <p className="font-bold text-white">{a.label}</p>
                  <p className="text-slate-300 mt-0.5">{a.addressLine}, {a.city}, {a.district} ({a.pincode})</p>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

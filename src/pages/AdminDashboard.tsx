import React, { useEffect, useState } from 'react';
import { supabase } from '../lib/supabaseClient';
import { AdminLogin } from '../components/admin/AdminLogin';
import { Sidebar } from '../components/admin/Sidebar';
import { Header } from '../components/admin/Header';

import { OverviewSection } from '../components/admin/OverviewSection';
import { BookingsSection } from '../components/admin/BookingsSection';
import { PartnerVerificationSection } from '../components/admin/PartnerVerificationSection';
import { PartnerManagementSection } from '../components/admin/PartnerManagementSection';
import { CustomersSection } from '../components/admin/CustomersSection';
import { ServicesPricingSection } from '../components/admin/ServicesPricingSection';
import { PaymentsEarningsSection } from '../components/admin/PaymentsEarningsSection';
import { SupportComplaintsSection } from '../components/admin/SupportComplaintsSection';
import { AnalyticsSection } from '../components/admin/AnalyticsSection';
import { HeatmapSection } from '../components/admin/HeatmapSection';
import { SettingsSection } from '../components/admin/SettingsSection';

import { Loader2 } from 'lucide-react';

export const AdminDashboard: React.FC = () => {
  const [sessionUser, setSessionUser] = useState<any | null>(null);
  const [loading, setLoading] = useState(true);
  const [currentTab, setCurrentTab] = useState('overview');
  const [mobileSidebarOpen, setMobileSidebarOpen] = useState(false);

  useEffect(() => {
    checkAuth();

    const { data: authListener } = supabase.auth.onAuthStateChange((_event, session) => {
      setSessionUser(session?.user || null);
      setLoading(false);
    });

    return () => {
      authListener.subscription.unsubscribe();
    };
  }, []);

  const checkAuth = async () => {
    try {
      const { data } = await supabase.auth.getUser();
      setSessionUser(data.user);
    } catch (e) {
      setSessionUser(null);
    } finally {
      setLoading(false);
    }
  };

  const handleSignOut = async () => {
    await supabase.auth.signOut();
    setSessionUser(null);
  };

  if (loading) {
    return (
      <div className="min-h-screen bg-slate-900 flex items-center justify-center p-4 text-white gap-3">
        <Loader2 className="w-6 h-6 animate-spin text-blue-500" />
        <span className="font-bold text-sm">Authenticating Central Operations...</span>
      </div>
    );
  }

  if (!sessionUser) {
    return <AdminLogin onSignedIn={checkAuth} />;
  }

  return (
    <div className="min-h-screen bg-slate-50 flex selection:bg-blue-100 selection:text-blue-900">
      {/* Sidebar Navigation */}
      <Sidebar
        currentTab={currentTab}
        onSelectTab={setCurrentTab}
        onSignOut={handleSignOut}
        isOpen={mobileSidebarOpen}
        onCloseMobile={() => setMobileSidebarOpen(false)}
      />

      {/* Main Content Area */}
      <div className="flex-1 flex flex-col min-w-0">
        <Header
          onOpenMobileSidebar={() => setMobileSidebarOpen(true)}
          userEmail={sessionUser.email || ''}
        />

        <main className="flex-1 p-4 sm:p-8 max-w-7xl w-full mx-auto">
          {currentTab === 'overview' && <OverviewSection />}
          {currentTab === 'bookings' && <BookingsSection />}
          {currentTab === 'verification' && <PartnerVerificationSection />}
          {currentTab === 'partners' && <PartnerManagementSection />}
          {currentTab === 'customers' && <CustomersSection />}
          {currentTab === 'pricing' && <ServicesPricingSection />}
          {currentTab === 'payments' && <PaymentsEarningsSection />}
          {currentTab === 'support' && <SupportComplaintsSection />}
          {currentTab === 'analytics' && <AnalyticsSection />}
          {currentTab === 'heatmap' && <HeatmapSection />}
          {currentTab === 'settings' && <SettingsSection />}
        </main>
      </div>
    </div>
  );
};

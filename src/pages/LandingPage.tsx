import React from 'react';
import { Smartphone, CheckCircle, ShieldCheck, Star, MapPin, Clock, ArrowRight } from 'lucide-react';

export const LandingPage: React.FC = () => {
  const PLAY_STORE_URL = "https://play.google.com/store/apps/details?id=com.onedistrict.india";

  return (
    <div className="min-h-screen bg-slate-50 flex flex-col justify-between selection:bg-blue-100 selection:text-blue-900">
      {/* Navigation Header */}
      <header className="bg-white border-b border-slate-200/80 sticky top-0 z-50 backdrop-blur-md bg-white/90">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 py-4 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-gradient-to-tr from-blue-700 to-blue-600 flex items-center justify-center text-white shadow-md shadow-blue-500/20">
              <span className="font-black text-xl tracking-wider">1D</span>
            </div>
            <div>
              <span className="font-black text-2xl tracking-tight text-slate-900 block leading-none">
                OneDistrict
              </span>
              <span className="text-[10px] font-bold text-blue-600 tracking-wider uppercase block mt-0.5">
                Balrampur District
              </span>
            </div>
          </div>

          <a
            href={PLAY_STORE_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="inline-flex items-center gap-2 px-4 py-2 rounded-lg bg-blue-50 text-blue-600 text-xs font-bold hover:bg-blue-100 transition-colors"
          >
            <Smartphone className="w-4 h-4" />
            <span className="hidden sm:inline">Get Mobile App</span>
          </a>
        </div>
      </header>

      {/* Main Hero Section */}
      <main className="flex-1 flex flex-col justify-center max-w-4xl mx-auto px-4 sm:px-6 py-12 sm:py-20 text-center">
        <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-orange-50 border border-orange-200/60 text-orange-700 text-xs font-bold mx-auto mb-6">
          <Star className="w-3.5 h-3.5 fill-orange-500 text-orange-500" />
          <span>#1 Local District Super App</span>
        </div>

        <h1 className="text-4xl sm:text-6xl font-black text-slate-900 tracking-tight leading-[1.1] mb-4">
          OneDistrict
        </h1>

        <p className="text-2xl sm:text-3xl font-extrabold text-blue-600 tracking-tight mb-6">
          "Har Samasya Ka Ek Samadhan"
        </p>

        <p className="text-base sm:text-xl text-slate-600 font-medium max-w-2xl mx-auto leading-relaxed mb-10">
          Discover and book trusted local services in your district with OneDistrict. Professional plumbers, electricians, carpenters, AC servicing, and local directory at your fingertips.
        </p>

        {/* Primary Download CTA */}
        <div className="flex flex-col sm:flex-row items-center justify-center gap-4 max-w-md mx-auto w-full mb-12">
          <a
            href={PLAY_STORE_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="w-full sm:w-auto flex-1 inline-flex items-center justify-center gap-3 px-8 py-4 rounded-xl bg-blue-600 hover:bg-blue-700 active:bg-blue-800 text-white font-extrabold text-base shadow-xl shadow-blue-600/25 transition-all transform hover:-translate-y-0.5"
          >
            <Smartphone className="w-5 h-5" />
            <span>Download OneDistrict App</span>
            <ArrowRight className="w-4 h-4" />
          </a>
        </div>

        {/* Feature Highlights Grid */}
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 text-left max-w-3xl mx-auto mt-6">
          <div className="p-5 rounded-2xl bg-white border border-slate-200/80 shadow-sm">
            <div className="w-9 h-9 rounded-lg bg-blue-50 text-blue-600 flex items-center justify-center mb-3">
              <ShieldCheck className="w-5 h-5" />
            </div>
            <h3 className="font-bold text-slate-900 text-sm mb-1">Background Verified</h3>
            <p className="text-slate-500 text-xs leading-relaxed">
              Every partner is Aadhaar & document verified by our local district operations team.
            </p>
          </div>

          <div className="p-5 rounded-2xl bg-white border border-slate-200/80 shadow-sm">
            <div className="w-9 h-9 rounded-lg bg-orange-50 text-orange-600 flex items-center justify-center mb-3">
              <Clock className="w-5 h-5" />
            </div>
            <h3 className="font-bold text-slate-900 text-sm mb-1">Transparent Pricing</h3>
            <p className="text-slate-500 text-xs leading-relaxed">
              Standardized rate cards with zero hidden inspection charges before job confirmation.
            </p>
          </div>

          <div className="p-5 rounded-2xl bg-white border border-slate-200/80 shadow-sm">
            <div className="w-9 h-9 rounded-lg bg-emerald-50 text-emerald-600 flex items-center justify-center mb-3">
              <MapPin className="w-5 h-5" />
            </div>
            <h3 className="font-bold text-slate-900 text-sm mb-1">Hyperlocal Service</h3>
            <p className="text-slate-500 text-xs leading-relaxed">
              Prompt service doorsteps across Balrampur, Tulsipur, Utraula and surrounding localities.
            </p>
          </div>
        </div>
      </main>

      {/* Footer */}
      <footer className="bg-white border-t border-slate-200 py-6 text-center text-xs text-slate-500">
        <div className="max-w-6xl mx-auto px-4 flex flex-col sm:flex-row items-center justify-between gap-3">
          <p>© {new Date().getFullYear()} OneDistrict. All rights reserved.</p>
          <div className="flex items-center gap-4 text-slate-600 font-medium">
            <a href="/admin" className="hover:text-blue-600 transition-colors">Admin Portal</a>
            <span>•</span>
            <a href={PLAY_STORE_URL} target="_blank" rel="noopener noreferrer" className="hover:text-blue-600 transition-colors">Google Play</a>
          </div>
        </div>
      </footer>
    </div>
  );
};

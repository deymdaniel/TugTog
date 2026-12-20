import React from 'react';
import { Disc, ShieldCheck, Zap, PackageCheck } from 'lucide-react';

export default function WaitlistPage() {
  return (
    <main className="relative min-h-screen flex flex-col justify-between items-center px-4 py-12 overflow-hidden bg-brand-bgDark">
      {/* Background Subtle Radial Glow */}
      <div className="absolute top-0 left-1/2 -translate-x-1/2 w-[600px] h-[350px] bg-brand-primary/20 blur-[120px] rounded-full pointer-events-none" />

      {/* Header Navigation */}
      <header className="w-full max-w-5xl flex items-center justify-between z-10 py-2">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-concentric-inner bg-brand-primary/20 border border-brand-primary/40 flex items-center justify-center">
            <Disc className="w-6 h-6 text-brand-secondary animate-spin-slow" />
          </div>
          <span className="text-xl font-extrabold tracking-tight text-white">
            TugTog
          </span>
        </div>
        <div className="glass-pill px-4 py-1.5 rounded-full text-xs font-semibold text-zinc-300">
          SEA & PH Launching Soon
        </div>
      </header>

      {/* Hero Section */}
      <section className="w-full max-w-3xl flex flex-col items-center text-center mt-16 mb-12 z-10">
        <div className="inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-brand-surfaceDark border border-brand-surfaceBorder text-xs text-brand-accentLight font-medium mb-6">
          <span className="w-2 h-2 rounded-full bg-brand-primary animate-pulse" />
          Exclusive Collector Early Access
        </div>

        <h1 className="text-4xl sm:text-6xl font-extrabold text-white tracking-tight leading-tight sm:leading-none mb-6">
          Trade Vinyl & CDs with{' '}
          <span className="bg-gradient-to-r from-brand-secondary via-purple-400 to-indigo-300 bg-clip-text text-transparent">
            Airtight Escrow
          </span>
        </h1>

        <p className="text-base sm:text-lg text-zinc-400 max-w-2xl leading-relaxed mb-8">
          The ultimate localized marketplace for physical music media in the Philippines and Southeast Asia. Rapid barcode scanning, Goldmine condition grading, and video-verified escrow protection.
        </p>

        {/* Signup Form */}
        <form className="w-full max-w-md flex flex-col sm:flex-row items-center gap-3 mb-4">
          <input
            type="email"
            placeholder="Enter your email address..."
            required
            className="w-full px-4 py-3.5 rounded-concentric-inner bg-brand-surfaceDark border border-brand-surfaceBorder text-white text-sm placeholder-zinc-500 focus:outline-none focus:border-brand-primary transition-colors"
          />
          <button
            type="submit"
            className="w-full sm:w-auto px-6 py-3.5 rounded-concentric-inner bg-brand-primary hover:bg-brand-accent text-white text-sm font-semibold whitespace-nowrap transition-all shadow-lg shadow-brand-primary/25 active:scale-95"
          >
            Join Waitlist
          </button>
        </form>
        <span className="text-xs text-zinc-500">No spam. Get early access & exclusive launch rewards.</span>
      </section>

      {/* Feature Highlights Grid */}
      <section className="w-full max-w-5xl grid grid-cols-1 md:grid-cols-3 gap-6 z-10 my-8">
        <div className="glass-panel p-6 rounded-concentric-outer flex flex-col items-start text-left">
          <div className="p-3 rounded-concentric-inner bg-brand-primary/10 border border-brand-primary/20 text-brand-secondary mb-4">
            <Zap className="w-6 h-6" />
          </div>
          <h3 className="text-lg font-bold text-white mb-2">Rapid Barcode Scanning</h3>
          <p className="text-xs text-zinc-400 leading-relaxed">
            Scan album barcodes directly on your phone to instantly fetch release metadata, album details, and cover art.
          </p>
        </div>

        <div className="glass-panel p-6 rounded-concentric-outer flex flex-col items-start text-left">
          <div className="p-3 rounded-concentric-inner bg-brand-primary/10 border border-brand-primary/20 text-brand-secondary mb-4">
            <ShieldCheck className="w-6 h-6" />
          </div>
          <h3 className="text-lg font-bold text-white mb-2">Video-Verified Escrow</h3>
          <p className="text-xs text-zinc-400 leading-relaxed">
            Funds remain safely frozen until delivery is confirmed. Video unboxing rules eliminate rip-and-return scams.
          </p>
        </div>

        <div className="glass-panel p-6 rounded-concentric-outer flex flex-col items-start text-left">
          <div className="p-3 rounded-concentric-inner bg-brand-primary/10 border border-brand-primary/20 text-brand-secondary mb-4">
            <PackageCheck className="w-6 h-6" />
          </div>
          <h3 className="text-lg font-bold text-white mb-2">Automated Local Logistics</h3>
          <p className="text-xs text-zinc-400 leading-relaxed">
            Real-time Lalamove integration for intra-city dispatch and J&amp;T distance-based pricing nationwide.
          </p>
        </div>
      </section>

      {/* Footer */}
      <footer className="w-full max-w-5xl flex flex-col sm:flex-row items-center justify-between border-t border-brand-surfaceBorder/60 pt-6 mt-12 text-xs text-zinc-500 z-10">
        <p>&copy; {new Date().getFullYear()} TugTog. All rights reserved.</p>
        <p className="mt-2 sm:mt-0">Data provided by Discogs API compliance guidelines.</p>
      </footer>
    </main>
  );
}
